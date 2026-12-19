#!/usr/bin/env python3
"""Local PlantUML validation, PNG/SVG rendering and embedded-source recovery."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET


MIN_VERSION = (1, 2026, 9)
MAX_SOURCE = 1024 * 1024
MAX_IMAGE = 32 * 1024 * 1024
PNG = b'\x89PNG\r\n\x1a\n'


class DiagramError(Exception):
    def __init__(self, message, code=1):
        super().__init__(message)
        self.code = code


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read_limited(path, limit):
    with Path(path).open('rb') as stream:
        data = stream.read(limit + 1)
    if len(data) > limit:
        raise DiagramError(f'Archivo demasiado grande: {path}')
    return data


def source_text(data):
    """Conservative policy; the engine sandbox is the actual I/O boundary."""
    if len(data) > MAX_SOURCE:
        raise DiagramError('Fuente mayor de 1 MiB')
    text = data.decode('utf-8-sig')
    lines = text.strip().splitlines()
    if (not lines or lines[0].strip().lower() != '@startuml'
            or lines[-1].strip().lower() != '@enduml'
            or len(re.findall(r'(?im)^\s*@start\w+', text)) != 1
            or len(re.findall(r'(?im)^\s*@end\w+', text)) != 1):
        raise DiagramError('Use un único bloque @startuml / @enduml, sin nombre de salida')
    # Reject even commented examples: this intentionally accepts only self-contained sources.
    forbidden = r'!\s*(?:include\w*|import|theme)\b|%(?:load_\w+|getenv|file_exists)\s*\(|<\s*img\b|<\s*image\b|https?://|file:/{1,2}|ftp://|\[\['
    if re.search(forbidden, text, re.IGNORECASE):
        raise DiagramError('Fuente no autocontenida: inclusiones, recursos externos o acceso al entorno prohibidos')
    return text.strip() + '\n'


def image_ok(data, fmt):
    if not data or len(data) > MAX_IMAGE:
        raise DiagramError('Imagen vacía o mayor de 32 MiB')
    if fmt == 'png':
        valid = data.startswith(PNG) and data.endswith(b'IEND\xaeB`\x82')
    else:
        if b'<!DOCTYPE' in data.upper() or b'<!ENTITY' in data.upper():
            raise DiagramError('SVG con DTD/entidades no permitido')
        try:
            root = ET.fromstring(data)
            valid = root.tag == '{http://www.w3.org/2000/svg}svg'
        except ET.ParseError:
            valid = False
    if not valid:
        raise DiagramError(f'Salida {fmt} no válida; no se publica como imagen')


def unused(path):
    path = Path(path).absolute()
    if any(parent.is_symlink() for parent in [path, *path.parents]):
        raise DiagramError(f'Destino con symlink: {path}')
    if path.exists():
        raise DiagramError(f'No se sobrescribe el archivo existente: {path}')
    return path


def save(path, data):
    path = unused(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open('xb') as stream:
        stream.write(data)


class Engine:
    def __init__(self, jar=None, timeout=60):
        if jar:
            java = shutil.which('java')
            if not java or not Path(jar).is_file():
                raise DiagramError('Requiere Java y un JAR existente (--jar o PLANTUML_JAR)', 2)
            self.base = [java, '-jar', str(Path(jar).resolve())]
        else:
            executable = shutil.which('plantuml')
            if not executable:
                raise DiagramError('Falta PlantUML; configure --jar o PLANTUML_JAR', 2)
            self.base = [executable]
        self.timeout = timeout
        self.calls = []
        self.version = None

    def run(self, options, source=None, read_dir=None):
        # Never pass application secrets to the preprocessor, even if a source
        # manages to construct a getenv call indirectly.
        allowed = {'PATH', 'JAVA_HOME', 'LANG', 'LC_ALL', 'LC_CTYPE', 'TZ', 'SystemRoot', 'WINDIR'}
        env = {key: value for key, value in os.environ.items() if key in allowed}
        profile = 'ALLOWLIST' if read_dir else 'SANDBOX'
        properties = ['-Xmx512m', '-Djava.awt.headless=true', '-Dfile.encoding=UTF-8',
                      '-Dsun.stdout.encoding=UTF-8', '-Dstdout.encoding=UTF-8',
                      f'-DPLANTUML_SECURITY_PROFILE={profile}']
        if read_dir:
            properties.append(f'-Dplantuml.allowlist.path={read_dir}')
        env['PLANTUML_SECURITY_PROFILE'] = profile
        if len(self.base) > 1:
            command = self.base[:1] + properties + self.base[1:] + options
        else:
            env['JAVA_TOOL_OPTIONS'] = ' '.join(properties)
            command = self.base + options
        self.calls.append({'argv': command, 'profile': profile})
        # Separate working directory: no project config or source-relative resources.
        temp_root = '/tmp/opencode' if Path('/tmp/opencode').is_dir() else None
        with tempfile.TemporaryDirectory(prefix='seas-plantuml-', dir=temp_root) as directory:
            # Bound stdout/stderr via files rather than retaining unbounded output in RAM.
            with tempfile.TemporaryFile() as out, tempfile.TemporaryFile() as err:
                try:
                    result = subprocess.run(command, input=source, stdout=out, stderr=err,
                                            cwd=directory, env=env, timeout=self.timeout, check=False)
                except subprocess.TimeoutExpired as exc:
                    raise DiagramError(f'PlantUML excedió {self.timeout:g}s') from exc
                out.seek(0)
                data = out.read(MAX_IMAGE + 1)
                if len(data) > MAX_IMAGE:
                    raise DiagramError('PlantUML produjo más de 32 MiB')
                if result.returncode:
                    # Engine diagnostics can contain source/secrets. Do not echo them into reports.
                    raise DiagramError(f'PlantUML falló (código {result.returncode}); revise sintaxis y dependencias')
                return data

    def verify(self):
        info = self.run(['-version']).decode('utf-8', errors='replace')
        match = re.search(r'PlantUML version (\d+)\.(\d+)\.(\d+)', info)
        if not match or tuple(map(int, match.groups())) < MIN_VERSION:
            raise DiagramError('PlantUML no compatible: se requiere >= 1.2026.9; no se reduce el aislamiento', 2)
        self.version = '.'.join(match.groups())

    def check(self, text):
        temp_root = '/tmp/opencode' if Path('/tmp/opencode').is_dir() else None
        with tempfile.TemporaryDirectory(prefix='seas-plantuml-check-', dir=temp_root) as directory:
            path = Path(directory) / 'diagram.puml'
            path.write_text(text, encoding='utf-8')
            self.run(['-charset', 'UTF-8', '-checkonly', str(path)])


def sources(paths):
    result = set()
    for value in paths:
        path = Path(value)
        if path.is_dir():
            result.update(item.resolve() for item in path.rglob('*.puml') if item.is_file())
        elif path.is_file() and path.suffix.lower() == '.puml':
            result.add(path.resolve())
        else:
            raise DiagramError(f'Fuente .puml o directorio inexistente/no válido: {path}', 2)
    if not result:
        raise DiagramError('No se encontraron fuentes .puml; no equivale a validación aprobada', 2)
    return sorted(result)


def execute(args, report):
    if not math.isfinite(args.timeout) or args.timeout <= 0 or args.timeout > 600:
        raise DiagramError('--timeout debe estar entre 0 y 600 segundos (exclusivo en 0)', 2)
    if args.command == 'doctor' and args.paths:
        raise DiagramError('doctor no recibe archivos', 2)
    if args.command in {'render', 'extract'} and len(args.paths) != 1:
        raise DiagramError('render/extract requieren exactamente un archivo', 2)
    texts = []
    if args.command in {'check', 'render'}:
        if args.command == 'render' and not Path(args.paths[0]).is_file():
            raise DiagramError('render requiere un archivo .puml', 2)
        for path in sources(args.paths):
            data = read_limited(path, MAX_SOURCE)
            texts.append((path, source_text(data)))
            report['inputs'].append({'path': str(path), 'sha256': digest(data)})
    targets = []
    if args.command == 'render':
        formats = ['png', 'svg'] if args.format == 'both' else [args.format]
        parent = Path(args.output_dir) if args.output_dir else texts[0][0].parent
        targets = [(fmt, unused(parent / (texts[0][0].stem + '.' + fmt))) for fmt in formats]
    elif args.command == 'extract':
        if not args.output or Path(args.output).suffix.lower() != '.puml':
            raise DiagramError('extract requiere --output archivo.puml', 2)
        target = unused(args.output)
        path = Path(args.paths[0])
        fmt = path.suffix.lower().lstrip('.')
        if fmt not in {'png', 'svg'}:
            raise DiagramError('La extracción de metadatos admite PNG/SVG; otras imágenes requieren interpretación visual', 2)
        data = read_limited(path, MAX_IMAGE)
        image_ok(data, fmt)
        report['inputs'].append({'path': str(path.resolve()), 'sha256': digest(data)})
    engine = Engine(args.jar or os.environ.get('PLANTUML_JAR'), args.timeout)
    report['engine_calls'] = engine.calls
    engine.verify()
    report['plantuml_version'] = engine.version
    report['graphviz'] = shutil.which('dot')
    if args.command == 'doctor':
        # Exercise both formats, not merely version detection.
        text = '@startuml\nactor Usuario\nrectangle Sistema\nUsuario --> Sistema\n@enduml\n'
        engine.check(text)
        for fmt in ['png', 'svg']:
            image_ok(engine.run(['-charset', 'UTF-8', '-t' + fmt, '-pipe'], text.encode()), fmt)
    elif args.command == 'check':
        for _, text in texts:
            engine.check(text)
    elif args.command == 'render':
        engine.check(texts[0][1])
        images = []
        for fmt, target in targets:
            image = engine.run(['-charset', 'UTF-8', '-t' + fmt, '-pipe'], texts[0][1].encode())
            image_ok(image, fmt)
            images.append((target, image))
        for target, image in images:
            save(target, image)
            report['outputs'].append({'path': str(target), 'sha256': digest(image)})
    elif args.command == 'extract':
        temp_root = '/tmp/opencode' if Path('/tmp/opencode').is_dir() else None
        with tempfile.TemporaryDirectory(prefix='seas-plantuml-extract-', dir=temp_root) as directory:
            staged = Path(directory) / ('image.' + fmt)
            staged.write_bytes(data)
            # Metadata access needs file read. Allow only this isolated image directory,
            # never use ALLOWLIST for parsing/rendering the recovered diagram.
            metadata = engine.run(['-metadata', str(staged)], read_dir=directory).decode('utf-8')
        match = re.search(r'(?ims)^@startuml\s*\n.*?^@enduml\s*$', metadata)
        if not match:
            raise DiagramError('Sin fuente PlantUML recuperable: requiere interpretación visual con un modelo compatible', 3)
        text = source_text(match.group().encode())
        engine.check(text)
        save(target, text.encode())
        report['outputs'].append({'path': str(target), 'sha256': digest(text.encode())})


def parser():
    result = argparse.ArgumentParser(description=__doc__)
    result.add_argument('command', choices=['doctor', 'check', 'render', 'extract'])
    result.add_argument('paths', nargs='*')
    result.add_argument('--jar', help='JAR local; alternativa: PLANTUML_JAR o plantuml en PATH')
    result.add_argument('--timeout', type=float, default=60)
    result.add_argument('--format', choices=['png', 'svg', 'both'], default='both')
    result.add_argument('--output-dir', help='Directorio para PNG/SVG; por defecto junto al .puml')
    result.add_argument('--output', help='Archivo .puml recuperado desde metadatos')
    result.add_argument('--report', help='Informe JSON nuevo, sin contenido de las fuentes')
    return result


def main(argv=None):
    args = parser().parse_args(argv)
    report = {'timestamp': datetime.now(timezone.utc).isoformat(), 'command': args.command,
              'script_sha256': digest(Path(__file__).read_bytes()),
              'status': 'fail', 'inputs': [], 'outputs': []}
    code = 0
    try:
        if args.report:
            unused(args.report)
        execute(args, report)
        report['status'] = 'pass'
    except (DiagramError, OSError, UnicodeError) as exc:
        code = exc.code if isinstance(exc, DiagramError) else 1
        report['status'] = 'not_run' if code == 2 else 'fail'
        report['reason'] = str(exc)
        print(str(exc), file=sys.stderr)
    if args.report:
        try:
            save(args.report, (json.dumps(report, ensure_ascii=False, indent=2) + '\n').encode())
        except (DiagramError, OSError) as exc:
            print(str(exc), file=sys.stderr)
            return 1
    if not code:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    return code


if __name__ == '__main__':
    raise SystemExit(main())
