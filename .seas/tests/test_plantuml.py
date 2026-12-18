import importlib.util
import io
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest
from unittest import mock


ROOT = Path(__file__).resolve().parents[2]
SKILL = ROOT / '.opencode/skills/seas-plantuml'
spec = importlib.util.spec_from_file_location('plantuml_tool', SKILL / 'scripts/plantuml.py')
puml = importlib.util.module_from_spec(spec)
spec.loader.exec_module(puml)
SOURCE = '@startuml\nAlice -> Bob: Información\n@enduml\n'


class PolicyTests(unittest.TestCase):
    def test_valid_utf8_and_bom(self):
        self.assertEqual(puml.source_text(SOURCE.encode()), SOURCE)
        self.assertEqual(puml.source_text(b'\xef\xbb\xbf' + SOURCE.encode()), SOURCE)

    def test_single_block_and_no_output_name(self):
        for text in ['', '@startuml\n', SOURCE + SOURCE,
                     SOURCE.replace('@startuml', '@startuml ../../outside'),
                     SOURCE.replace('@startuml', '@startmindmap'), 'preamble\n' + SOURCE]:
            with self.subTest(text=text), self.assertRaises(puml.DiagramError):
                puml.source_text(text.encode())

    def test_external_resources_and_environment_are_rejected(self):
        for line in ['!include /etc/passwd', '!includeurl https://example.invalid/a',
                     '!include <C4/C4_Container>', '!import secret.zip', '!theme plain',
                     '!$a = %getenv("TOKEN")', '!$a = %load_json("secret.json")',
                     '!$a = %load_yaml("secret.yml")', '!$a = %file_exists("secret")',
                     'note right: <img:/etc/passwd>', 'Alice: [[https://example.invalid]]',
                     "' !include commented.puml"]:
            with self.subTest(line=line), self.assertRaises(puml.DiagramError):
                puml.source_text(SOURCE.replace('@enduml', line + '\n@enduml').encode())

    def test_source_size_and_invalid_images(self):
        with self.assertRaises(puml.DiagramError):
            puml.source_text(b'x' * (puml.MAX_SOURCE + 1))
        for fmt, data in [('png', b'not png'), ('svg', b'not svg'),
                          ('svg', b'<!DOCTYPE svg><svg/>'), ('svg', b'<html/>')]:
            with self.subTest(fmt=fmt, data=data), self.assertRaises(puml.DiagramError):
                puml.image_ok(data, fmt)

    def test_exclusive_write_and_symlinks(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root / 'existing.puml'
            puml.save(path, SOURCE.encode())
            with self.assertRaises(puml.DiagramError):
                puml.save(path, b'changed')
            self.assertEqual(path.read_text(), SOURCE)
            (root / 'link').symlink_to(root, target_is_directory=True)
            with self.assertRaises(puml.DiagramError):
                puml.save(root / 'link/new.puml', SOURCE.encode())

    def test_recursive_discovery_and_empty_is_not_pass(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            with self.assertRaises(puml.DiagramError):
                puml.sources([root])
            (root / 'nested').mkdir()
            source = root / 'nested/a.puml'
            source.write_text(SOURCE)
            self.assertEqual(puml.sources([root, source]), [source])
            with self.assertRaises(puml.DiagramError):
                puml.sources([root / 'missing'])


class EngineTests(unittest.TestCase):
    def engine(self):
        with mock.patch.object(puml.shutil, 'which', return_value='/usr/bin/plantuml'):
            return puml.Engine()

    def test_missing_engine_or_java(self):
        with mock.patch.object(puml.shutil, 'which', return_value=None):
            for jar in [None, 'missing.jar']:
                with self.subTest(jar=jar), self.assertRaises(puml.DiagramError) as error:
                    puml.Engine(jar)
                self.assertEqual(error.exception.code, 2)

    def test_old_or_unknown_version_rejected(self):
        engine = self.engine()
        for version in [b'PlantUML version 1.2020.02', b'unrecognized']:
            with mock.patch.object(engine, 'run', return_value=version):
                with self.assertRaises(puml.DiagramError) as error:
                    engine.verify()
                self.assertEqual(error.exception.code, 2)

    def test_argv_sandbox_and_sanitized_environment(self):
        engine = self.engine()

        def run(command, **kwargs):
            self.assertIsInstance(command, list)
            self.assertNotIn('shell', kwargs)
            self.assertEqual(kwargs['input'], SOURCE.encode())
            env = kwargs['env']
            self.assertEqual(env['PLANTUML_SECURITY_PROFILE'], 'SANDBOX')
            self.assertNotIn('PLANTUML_INCLUDE_PATH', env)
            self.assertNotIn('JDK_JAVA_OPTIONS', env)
            self.assertNotIn('plantuml.allowlist.url', env)
            self.assertNotIn('APPLICATION_TOKEN', env)
            self.assertIn('-DPLANTUML_SECURITY_PROFILE=SANDBOX', env['JAVA_TOOL_OPTIONS'])
            self.assertNotIn('UNSECURE', env['JAVA_TOOL_OPTIONS'])
            self.assertEqual(kwargs['timeout'], 60)
            kwargs['stdout'].write(b'output')
            return subprocess.CompletedProcess(command, 0)

        with mock.patch.dict(os.environ, {'JAVA_TOOL_OPTIONS': '-DPLANTUML_SECURITY_PROFILE=UNSECURE',
                                         'JDK_JAVA_OPTIONS': 'bad', 'PLANTUML_INCLUDE_PATH': '/secret',
                                         'APPLICATION_TOKEN': 'must-not-reach-java',
                                         'plantuml.allowlist.url': 'https://example.invalid'}):
            with mock.patch.object(puml.subprocess, 'run', side_effect=run):
                self.assertEqual(engine.run(['-tsvg', '-pipe'], SOURCE.encode()), b'output')
        self.assertEqual(engine.calls[-1]['profile'], 'SANDBOX')

    def test_timeout_and_engine_failure_do_not_leak_diagnostics(self):
        engine = self.engine()
        with mock.patch.object(puml.subprocess, 'run', side_effect=subprocess.TimeoutExpired('java', 60)):
            with self.assertRaisesRegex(puml.DiagramError, 'excedió'):
                engine.run(['-version'])

        def fail(command, **kwargs):
            kwargs['stderr'].write(b'secret from source')
            return subprocess.CompletedProcess(command, 200)

        with mock.patch.object(puml.subprocess, 'run', side_effect=fail):
            with self.assertRaises(puml.DiagramError) as error:
                engine.run(['-checkonly'])
            self.assertNotIn('secret', str(error.exception))


class WiringTests(unittest.TestCase):
    def test_consumers_catalog_command_and_workflows(self):
        catalog = json.loads((ROOT / '.seas/catalog.json').read_text())
        self.assertIn('seas-plantuml', catalog['skills'])
        for ident in ['seas-architect', 'seas-requirements', 'seas-database', 'seas-technical-writer']:
            agent = next(agent for agent in catalog['agents'] if agent['id'] == ident)
            self.assertIn('seas-plantuml', agent['skills'])
            self.assertIn('- `seas-plantuml`', (ROOT / f'.opencode/agents/{ident}.md').read_text())
        self.assertIn('diagram', catalog['workflows'])
        command = next(c for c in catalog['commands'] if c['id'] == 'seas-diagram')
        self.assertEqual(command['workflow'], 'diagram')
        body = (ROOT / '.opencode/commands/seas-diagram.md').read_text()
        self.assertIn('$ARGUMENTS', body)
        self.assertNotIn('!`', body)
        for name in ['design', 'requirements', 'diagram']:
            self.assertIn('seas-plantuml', (ROOT / f'.seas/workflows/{name}.md').read_text())

    def test_ci_pin_matches_documented_checksum_and_requires_success(self):
        import yaml
        text = (SKILL / 'templates/gitlab-ci.yml').read_text()
        job = yaml.safe_load(text)['seas:diagrams']
        self.assertNotIn('allow_failure', job)
        self.assertIn('check .seas/design .seas/requirements', job['script'][0])
        checksum = re.search(r'[a-f0-9]{64}', text).group()
        self.assertIn(checksum, (SKILL / 'references/usage.md').read_text())


class CommandTests(unittest.TestCase):
    def test_invalid_timeout_and_absent_dependencies_report_not_run(self):
        with tempfile.TemporaryDirectory() as directory:
            report = Path(directory) / 'report.json'
            with mock.patch('sys.stderr', new_callable=io.StringIO):
                code = puml.main(['doctor', '--timeout', 'nan', '--report', str(report)])
            self.assertEqual(code, 2)
            self.assertEqual(json.loads(report.read_text())['status'], 'not_run')
            report.unlink()
            with mock.patch.object(puml.shutil, 'which', return_value=None):
                with mock.patch.dict(os.environ, {'PLANTUML_JAR': ''}):
                    with mock.patch('sys.stderr', new_callable=io.StringIO):
                        code = puml.main(['doctor', '--report', str(report)])
            self.assertEqual(code, 2)
            self.assertEqual(json.loads(report.read_text())['status'], 'not_run')

    def test_no_outputs_if_second_render_fails(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / 'spaces and $(no shell).puml'
            source.write_text(SOURCE)
            png = puml.PNG + b'IEND\xaeB`\x82'
            with mock.patch.object(puml.shutil, 'which', return_value='/usr/bin/plantuml'), \
                    mock.patch.object(puml.Engine, 'verify'), mock.patch.object(puml.Engine, 'check'):
                with mock.patch.object(puml.Engine, 'run', side_effect=[png, puml.DiagramError('render failed')]):
                    with mock.patch('sys.stderr', new_callable=io.StringIO):
                        code = puml.main(['render', str(source)])
            self.assertEqual(code, 1)
            self.assertEqual(list(root.glob('*.png')), [])


# Deliberate opt-in: missing JAR is skipped/not_run, never a fake integration PASS.
@unittest.skipUnless(os.environ.get('PLANTUML_TEST_JAR'), 'PLANTUML_TEST_JAR no configurado (integración not_run)')
class RealEngineTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='plantuml-tests-',
                                                 dir='/tmp/opencode' if Path('/tmp/opencode').is_dir() else None)
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name) / 'rutas con espacios'
        self.root.mkdir()
        self.jar = os.environ['PLANTUML_TEST_JAR']
        self.source = self.root / 'secuencia $(no-shell).puml'
        self.source.write_text(SOURCE, encoding='utf-8')

    def run_tool(self, *argv):
        with mock.patch('sys.stdout', new_callable=io.StringIO), mock.patch('sys.stderr', new_callable=io.StringIO):
            return puml.main([*map(str, argv), '--jar', self.jar])

    def test_render_both_and_round_trip_png_svg(self):
        report = self.root / 'render.json'
        self.assertEqual(self.run_tool('render', self.source, '--report', report), 0)
        info = json.loads(report.read_text())
        self.assertEqual(info['status'], 'pass')
        self.assertEqual(len(info['outputs']), 2)
        self.assertNotIn('Información', report.read_text())
        for fmt in ['png', 'svg']:
            image = self.source.with_suffix('.' + fmt)
            puml.image_ok(image.read_bytes(), fmt)
            target = self.root / ('recovered-' + fmt + '.puml')
            extract_report = self.root / (fmt + '-extract.json')
            self.assertEqual(self.run_tool('extract', image, '--output', target, '--report', extract_report), 0)
            self.assertEqual(target.read_text(), SOURCE)
            calls = json.loads(extract_report.read_text())['engine_calls']
            self.assertEqual([call['profile'] for call in calls], ['SANDBOX', 'ALLOWLIST', 'SANDBOX'])
        self.assertEqual(self.run_tool('render', self.source), 1)  # no overwrite

    def test_invalid_syntax_produces_failure_report_and_no_images(self):
        self.source.write_text('@startuml\nparticipant "Broken" aass Broken\n@enduml\n')
        report = self.root / 'invalid.json'
        self.assertEqual(self.run_tool('render', self.source, '--report', report), 1)
        self.assertEqual(json.loads(report.read_text())['status'], 'fail')
        self.assertEqual(list(self.root.glob('*.png')), [])
        self.assertEqual(list(self.root.glob('*.svg')), [])

    def test_without_metadata_requires_visual_reconstruction(self):
        engine = puml.Engine(self.jar)
        engine.verify()
        image = self.root / 'without-metadata.png'
        image.write_bytes(engine.run(['-nometadata', '-tpng', '-pipe'], SOURCE.encode()))
        output = self.root / 'recovered.puml'
        self.assertEqual(self.run_tool('extract', image, '--output', output), 3)
        self.assertFalse(output.exists())

    def test_components_and_doctor(self):
        self.source.write_text('@startuml\nactor Usuario\nrectangle Sistema\nUsuario --> Sistema\n@enduml\n')
        self.assertEqual(self.run_tool('doctor'), 0)
        self.assertEqual(self.run_tool('check', self.root), 0)
        self.assertEqual(self.run_tool('render', self.source), 0)


if __name__ == '__main__':
    unittest.main()
