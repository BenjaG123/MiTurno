import copy
import importlib.util
import io
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'.seas/scripts'))


def load(name,path):
    spec=importlib.util.spec_from_file_location(name,path)
    mod=importlib.util.module_from_spec(spec); spec.loader.exec_module(mod); return mod


state=load('state',ROOT/'.seas/scripts/check_state.py')
installer=load('installer',ROOT/'.seas/scripts/install.py')
selector=load('selector',ROOT/'.seas/scripts/select_iteration.py')
mr=load('mr',ROOT/'.opencode/skills/seas-gitlab-merge-request/scripts/gitlab_mr.py')


class StateTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory(); self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
        (self.root/'.seas/state').mkdir(parents=True)
        for name in ['project.json','catalog.json']:
            (self.root/'.seas'/name).write_bytes((ROOT/'.seas'/name).read_bytes())
        self.task=json.loads((ROOT/'.seas/templates/task.json').read_text())
    def write(self,tasks):
        (self.root/'.seas/state/backlog.json').write_text(json.dumps({'tasks':tasks}))
        return state.check(self.root)
    def test_empty(self):
        self.assertEqual(self.write([]),[])
    def test_cycles(self):
        a=copy.deepcopy(self.task); b=copy.deepcopy(self.task); b['id']='T-002'
        a['depends_on']=['T-002']; b['depends_on']=['T-001']
        self.assertTrue(any('Ciclo' in e for e in self.write([a,b])))
    def test_done_requires_evidence_and_integration(self):
        a=copy.deepcopy(self.task); a['status']='done'
        errors=self.write([a])
        self.assertTrue(any('done sin evidencia' in e for e in errors))
        self.assertTrue(any('MR/SHA' in e for e in errors))
    def test_unknown_dependency_and_owner(self):
        a=copy.deepcopy(self.task); a['owner']='invented'; a['depends_on']=['T-999']
        errors=self.write([a])
        self.assertTrue(any('owner desconocido' in e for e in errors))
        self.assertTrue(any('dependencia desconocida' in e for e in errors))
    def test_valid_done(self):
        a=copy.deepcopy(self.task); a['status']='done'
        (self.root/'proof.txt').write_text('External evidence fixture; not real CI')
        a['evidence']=['proof.txt']; a['merge_request']='https://gitlab.example/group/project/-/merge_requests/1'
        a['integrated_sha']='a'*40
        quality=json.loads((self.root/'.seas/project.json').read_text())['quality']
        a['gates']={g:{'status':'pass','evidence':['proof.txt']} for g in quality['required_gates']}
        self.assertEqual(self.write([a]),[])
        a['gates']['tests']['status']='not_run'
        self.assertTrue(any('gate tests' in e for e in self.write([a])))
    def test_outside_evidence_rejected(self):
        a=copy.deepcopy(self.task); a['evidence']=['../proof.txt']
        self.assertTrue(any('fuera del proyecto' in e for e in self.write([a])))
    def test_security_gate_required_for_auth(self):
        a=copy.deepcopy(self.task); a['status']='done'; a['risk_tags']=['auth']
        self.assertTrue(any('gate security' in e for e in self.write([a])))


class SelectorTests(unittest.TestCase):
    def test_order_dependencies_capacity(self):
        base=json.loads((ROOT/'.seas/templates/task.json').read_text()); tasks=[]
        for ident,priority,size,deps,status in [('T-001','P1',3,[],'ready'),('T-002','P0',5,[],'ready'),
                                                ('T-003','P1',1,['T-001'],'ready'),('T-004','P1',2,[],'ready')]:
            t=copy.deepcopy(base); t.update(id=ident,priority=priority,depends_on=deps,status=status)
            t['prioritization']['size']=size; tasks.append(t)
        result=selector.select(tasks,7)
        self.assertEqual([t['id'] for t in result['selected']],['T-002','T-004'])
        self.assertEqual(result['selected_size'],7)
        self.assertNotIn('T-003',[t['id'] for t in result['selected']])


class InstallerTests(unittest.TestCase):
    def test_collision_no_overwrite(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); (root/'AGENTS.md').write_text('existing')
            files,collisions=installer.plan(ROOT,root)
            self.assertIn('AGENTS.md',collisions)
            result=subprocess.run([sys.executable,str(ROOT/'.seas/scripts/install.py'),str(root),'--apply'],capture_output=True)
            self.assertEqual(result.returncode,1)
            self.assertEqual((root/'AGENTS.md').read_text(),'existing')
            self.assertFalse((root/'.opencode').exists())
    def test_fresh_install_and_validation(self):
        with tempfile.TemporaryDirectory() as tmp:
            target=Path(tmp)/'project'
            result=subprocess.run([sys.executable,str(ROOT/'.seas/scripts/install.py'),str(target),'--apply'],capture_output=True,text=True)
            self.assertEqual(result.returncode,0,result.stderr)
            skill='.opencode/skills/seas-conventional-commits/SKILL.md'
            self.assertEqual((target/skill).read_bytes(),(ROOT/skill).read_bytes())
            result=subprocess.run([sys.executable,str(target/'.seas/scripts/validate_package.py'),'--root',str(target)],capture_output=True,text=True)
            self.assertEqual(result.returncode,0,result.stderr)
    def test_nested_and_jsonc_config_rejected(self):
        with self.assertRaises(ValueError): installer.plan(ROOT,ROOT/'nested')
        with tempfile.TemporaryDirectory() as tmp:
            target=Path(tmp); (target/'opencode.jsonc').write_text('{}')
            _,collisions=installer.plan(ROOT,target)
            self.assertIn('opencode.jsonc',collisions)


class CommitPolicyTests(unittest.TestCase):
    """Structural wiring checks; these do not certify model-generated messages."""
    skill='seas-conventional-commits'

    def test_global_rule_requires_full_message_without_extra_permissions(self):
        rules=(ROOT/'AGENTS.md').read_text()
        self.assertIn(f'cargar `{self.skill}`',rules)
        self.assertIn('mensaje completo (cabecera, cuerpo y pies aplicables)',rules)
        self.assertIn('Redactar no autoriza ejecutar',rules)

    def test_every_agent_declares_skill_in_profile_and_catalog(self):
        catalog=json.loads((ROOT/'.seas/catalog.json').read_text())
        self.assertIn(self.skill,catalog['skills'])
        self.assertTrue((ROOT/f'.opencode/skills/{self.skill}/SKILL.md').is_file())
        for agent in catalog['agents']:
            with self.subTest(agent=agent['id']):
                body=(ROOT/f'.opencode/agents/{agent["id"]}.md').read_text()
                listed=set(re.findall(r'^- `(seas-[a-z-]+)`',body.split('## Skills\n',1)[1],re.MULTILINE))
                self.assertIn(self.skill,listed)
                self.assertEqual(listed,set(agent['skills']))

    def test_commit_related_skills_load_shared_policy(self):
        for ident in ['seas-gitflow','seas-implementation','seas-maintenance',
                      'seas-release-management','seas-gitlab-merge-request']:
            with self.subTest(skill=ident):
                body=(ROOT/f'.opencode/skills/{ident}/SKILL.md').read_text()
                self.assertIn(f'carga `{self.skill}`',body)
                self.assertIn('completo',body)

    def test_commit_workflows_reference_policy(self):
        for name in ['implement-task','maintenance','merge-request','release']:
            with self.subTest(workflow=name):
                body=(ROOT/f'.seas/workflows/{name}.md').read_text()
                skills=body.split('## Skills\n',1)[1].split('## Secuencia',1)[0]
                self.assertIn(f'`{self.skill}`',skills)
                self.assertIn(self.skill,body.split('## Secuencia',1)[1])

    def test_example_is_complete_and_project_rules_are_explicit(self):
        body=(ROOT/f'.opencode/skills/{self.skill}/SKILL.md').read_text()
        blocks=re.findall(r'```text\n(.*?)\n```',body,re.DOTALL)
        examples=[block for block in blocks if not block.startswith('<')]
        self.assertTrue(examples)
        for example in examples:
            title,details=example.split('\n\n',1)
            self.assertRegex(title,r'^[a-z]+(?:\([^)]+\))?!?: \S.+$')
            self.assertTrue(details.strip())
            self.assertNotRegex(example,r'[<>]')
        self.assertIn('SEAS exige un cuerpo explicativo',body)
        self.assertIn('BREAKING CHANGE:',body)
        self.assertIn('diff staged exacto',body)
        self.assertIn('aplicación pendiente',body)

    def test_readonly_and_mr_restrictions_are_preserved(self):
        import yaml
        catalog=json.loads((ROOT/'.seas/catalog.json').read_text())
        for agent in catalog['agents']:
            if agent['readonly']:
                with self.subTest(agent=agent['id']):
                    text=(ROOT/f'.opencode/agents/{agent["id"]}.md').read_text()
                    fm=yaml.safe_load(text.split('---',2)[1])
                    for action in ['edit','shell']:
                        self.assertEqual([rule['effect'] for rule in fm['permissions']
                                          if rule['action']==action and rule['resource']=='*'],['deny'])
                    self.assertIn('no autoriza crear commits ni usar herramientas denegadas',text)
        body=(ROOT/'.opencode/skills/seas-gitlab-merge-request/SKILL.md').read_text()
        self.assertIn('commits vacíos, commits automáticos',body)
        self.assertIn('El script no configura mensajes de commit',body)
        self.assertIn('Esto no permite crear commits',body)


class MRTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory(); self.addCleanup(self.tmp.cleanup)
        self.desc=Path(self.tmp.name)/'body.md'; self.desc.write_text('A\n\nB\n')
    def args(self,*extra):
        return mr.parser().parse_args(['--source','feature/login','--target','develop','--title','Login',
                                      '--description-file',str(self.desc),*extra])
    def test_full_options_and_no_shell_interpretation(self):
        args=self.args('--label','feature','--label','backend','--assign','integrador','--unassign','old',
                       '--unlabel','old-label','--milestone','v1','--target-project','upstream/app',
                       '--draft','--squash','--remove-source-branch')
        args.title='Literal $(touch injected); `uname`'
        cmd=mr.build_command(args)
        self.assertIn('merge_request.description=A\\n\\nB\\n',cmd)
        self.assertIn('merge_request.title='+args.title,cmd)
        self.assertEqual(sum(x.startswith('merge_request.label=') for x in cmd),2)
        for option in ['draft','squash','remove_source_branch']:
            self.assertIn('merge_request.'+option,cmd)
        self.assertNotIn('\n',''.join(cmd))
        self.assertNotIn('merge_request.auto_merge',cmd)
        self.assertEqual(cmd[0],'git')
    def test_auto_merge_option_rejected(self):
        with mock.patch('sys.stderr',new_callable=io.StringIO):
            with self.assertRaises(SystemExit) as error:
                self.args('--auto-merge')
        self.assertEqual(error.exception.code,2)
    def test_destructive_options_are_not_defaults(self):
        cmd=mr.build_command(self.args())
        for option in ['auto_merge','merge_when_pipeline_succeeds','remove_source_branch','squash']:
            self.assertNotIn('merge_request.'+option,cmd)
        self.assertNotIn('--force',cmd)
        self.assertNotIn('--force-with-lease',cmd)
    def test_blank_description_rejected(self):
        self.desc.write_text('\r\n \n\t')
        with self.assertRaisesRegex(ValueError,'descripción está vacía'):
            mr.build_command(self.args())
    def test_protected_and_control_characters_rejected(self):
        args=self.args(); args.source='main'
        with self.assertRaises(ValueError): mr.build_command(args)
        args=self.args(); args.title='title\nother'
        with self.assertRaises(ValueError): mr.build_command(args)
        args=self.args(); args.target=args.source
        with self.assertRaises(ValueError): mr.build_command(args)
        args=self.args(); args.source='-invalid'
        with self.assertRaises(ValueError): mr.build_command(args)
    def gitrun(self,*args,cwd=None):
        return subprocess.run(['git',*args],cwd=cwd or self.repo,check=True,capture_output=True,text=True)
    def prepare_repo(self,change=True):
        # Local bare Git fixtures only: no GitLab service, API, CLI or credentials.
        self.repo=Path(self.tmp.name)/'repo'; self.remote=Path(self.tmp.name)/'remote.git'
        self.gitrun('init','--bare',str(self.remote),cwd=self.tmp.name)
        self.gitrun('init',str(self.repo),cwd=self.tmp.name)
        self.gitrun('config','user.name','SEAS Test')
        self.gitrun('config','user.email','seas-test@example.invalid')
        self.gitrun('switch','-c','develop')
        (self.repo/'file.txt').write_text('base\n'); self.gitrun('add','file.txt')
        self.gitrun('commit','-m','test(fixtures): prepara la base del repositorio\n\nAñade el archivo inicial para comparar ramas en las pruebas locales de MR.'); self.gitrun('remote','add','origin',str(self.remote))
        self.gitrun('push','-u','origin','develop')
        self.gitrun('switch','-c','feature/login')
        if change:
            (self.repo/'file.txt').write_text('base\nfeature\n'); self.gitrun('add','file.txt')
            self.gitrun('commit','-m','test(fixtures): añade un cambio en la rama de prueba\n\nAmplía el archivo base para que exista un diff integrable contra develop.')
    def run_mr(self,*extra):
        return subprocess.run([sys.executable,str(ROOT/'.opencode/skills/seas-gitlab-merge-request/scripts/gitlab_mr.py'),
                '--source','feature/login','--target','develop','--title','Login',
                '--description-file',str(self.desc),*extra],cwd=self.repo,text=True,capture_output=True)
    def assert_not_published(self,result):
        self.assertNotEqual(result.returncode,0,result.stdout)
        self.assertNotIn('MR_PENDING_VERIFICATION',result.stdout)
        refs=self.gitrun('ls-remote','--heads','origin','refs/heads/feature/login')
        self.assertEqual(refs.stdout,'')
    def test_local_proposal_reports_unverified_comparison(self):
        self.prepare_repo()
        result=self.run_mr()
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertIn('"reference": "local_unverified"',result.stdout)
        self.assertIn('"commit_count": 1',result.stdout)
        self.assertIn('file.txt',result.stdout)
        self.assertEqual(self.gitrun('ls-remote','--heads','origin','refs/heads/feature/login').stdout,'')
    def test_execute_rejects_no_commits(self):
        self.prepare_repo(change=False)
        result=self.run_mr('--execute')
        self.assert_not_published(result)
        self.assertIn('No existen commits',result.stderr)
    def test_execute_rejects_empty_diff(self):
        self.prepare_repo(change=False)
        self.gitrun('commit','--allow-empty','-m','test(fixtures): simula un commit sin cambios\n\nCrea el caso negativo aislado para comprobar que la publicación rechaza un diff vacío.')
        result=self.run_mr('--execute')
        self.assert_not_published(result)
        self.assertIn('No existen cambios de archivos',result.stderr)
    def test_execute_fetches_destination_not_stale_tracking_ref(self):
        self.prepare_repo()
        # Advance only the remote destination, leaving local origin/develop stale.
        source_sha=self.gitrun('rev-parse','HEAD').stdout.strip()
        self.gitrun('fetch',str(self.repo),'refs/heads/feature/login',cwd=self.remote)
        self.gitrun('update-ref','refs/heads/develop',source_sha,cwd=self.remote)
        self.assertNotEqual(self.gitrun('rev-parse','origin/develop').stdout.strip(),source_sha)
        result=self.run_mr('--execute')
        self.assert_not_published(result)
        self.assertIn('No existen commits',result.stderr)
    def test_execute_rejects_already_published_source(self):
        self.prepare_repo(); self.gitrun('push','origin','feature/login')
        result=self.run_mr('--execute')
        self.assertEqual(result.returncode,2)
        self.assertIn('GitLab web o API autorizada',result.stderr)
        self.assertNotIn('glab',result.stderr)
        self.assertNotIn('MR_PENDING_VERIFICATION',result.stdout)
    def test_execute_missing_destination_does_not_push(self):
        self.prepare_repo(); self.gitrun('push','origin',':develop')
        result=self.run_mr('--execute')
        self.assert_not_published(result)
        self.assertIn('git fetch falló',result.stderr)
    def test_execute_success_only_reports_pending_verification(self):
        self.prepare_repo()
        self.gitrun('config','receive.advertisePushOptions','true',cwd=self.remote)
        source_sha=self.gitrun('rev-parse','HEAD').stdout.strip()
        result=self.run_mr('--execute')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertIn('"reference": "remote_fetched"',result.stdout)
        self.assertIn('MR_PENDING_VERIFICATION',result.stdout)
        self.assertIn('CI no verificado',result.stdout)
        self.assertNotIn('MR creado',result.stdout)
        self.assertEqual(self.gitrun('rev-parse','refs/heads/feature/login',cwd=self.remote).stdout.strip(),source_sha)
        self.assertEqual(self.gitrun('rev-parse','HEAD').stdout.strip(),source_sha)
        self.assertEqual(self.gitrun('status','--porcelain').stdout,'')
    def test_push_options_failure_is_not_reported_as_success(self):
        self.prepare_repo()
        result=self.run_mr('--execute')
        self.assert_not_published(result)
        self.assertIn('does not support push options',result.stderr)
    def test_execute_fork_requires_configured_target_remote(self):
        self.prepare_repo()
        result=self.run_mr('--execute','--target-project','upstream/app')
        self.assert_not_published(result)
        self.assertIn('--target-remote',result.stderr)
        result=self.run_mr('--execute','--target-project','upstream/app','--target-remote','missing')
        self.assert_not_published(result)
        self.assertIn('remoto upstream',result.stderr)
    def test_execute_fork_compares_with_upstream(self):
        self.prepare_repo()
        upstream=Path(self.tmp.name)/'upstream.git'
        self.gitrun('clone','--bare',str(self.remote),str(upstream),cwd=self.tmp.name)
        source_sha=self.gitrun('rev-parse','HEAD').stdout.strip()
        self.gitrun('fetch',str(self.repo),'refs/heads/feature/login',cwd=upstream)
        self.gitrun('update-ref','refs/heads/develop',source_sha,cwd=upstream)
        self.gitrun('remote','add','upstream',str(upstream))
        result=self.run_mr('--execute','--target-project','upstream/app','--target-remote','upstream')
        self.assert_not_published(result)
        self.assertIn('No existen commits',result.stderr)
    def test_mismatched_source_or_dirty_checkout_does_not_push(self):
        self.prepare_repo(); self.gitrun('switch','develop')
        result=self.run_mr('--execute')
        self.assert_not_published(result)
        self.assertIn('no es la source solicitada',result.stderr)
        self.gitrun('switch','feature/login'); (self.repo/'uncommitted.txt').write_text('pending')
        result=self.run_mr('--execute')
        self.assert_not_published(result)
        self.assertIn('cambios sin commit',result.stderr)
    def test_real_git_dry_run_does_not_push(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo=Path(tmp)/'repo'; remote=Path(tmp)/'remote.git'
            def gitrun(*args,cwd=None):
                return subprocess.run(['git',*args],cwd=cwd,check=True,capture_output=True,text=True)
            gitrun('init','--bare',str(remote)); gitrun('init',str(repo))
            gitrun('config','user.name','SEAS Test',cwd=repo)
            gitrun('config','user.email','seas-test@example.invalid',cwd=repo)
            gitrun('switch','-c','feature/login',cwd=repo)
            (repo/'file.txt').write_text('test'); gitrun('add','file.txt',cwd=repo)
            gitrun('commit','-m','test(fixtures): prepara una propuesta sin destino local\n\nAñade un archivo para comprobar que la propuesta no publica la rama.',cwd=repo); gitrun('remote','add','origin',str(remote),cwd=repo)
            result=subprocess.run([sys.executable,str(ROOT/'.opencode/skills/seas-gitlab-merge-request/scripts/gitlab_mr.py'),
                    '--source','feature/login','--target','develop','--title','Login','--description-file',str(self.desc)],
                    cwd=repo,text=True,capture_output=True)
            self.assertEqual(result.returncode,0,result.stderr)
            self.assertIn('proposal',result.stdout)
            self.assertIn('"status": "not_run"',result.stdout)
            refs=subprocess.run(['git','show-ref'],cwd=remote,capture_output=True,text=True)
            self.assertEqual(refs.stdout,'')


class MRAPITests(unittest.TestCase):
    """API contracts mocked in-process; real Git uses local bare fixtures only."""
    setUp = MRTests.setUp
    gitrun = MRTests.gitrun
    prepare_repo = MRTests.prepare_repo

    def prepare_api(self):
        self.prepare_repo()
        self.gitrun('branch', '-m', 'develop', 'master')
        self.gitrun('branch', '-m', 'develop')
        self.gitrun('push', 'origin', 'master', 'develop')
        self.sha = self.gitrun('rev-parse', 'HEAD').stdout.strip()
        self.base = self.gitrun('rev-parse', 'master').stdout.strip()
        self.project = {'id': 1, 'path_with_namespace': 'group/app',
                        'web_url': 'https://gitlab.example/group/app'}
        self.item = {'iid': 3, 'source_project_id': 1, 'target_project_id': 1,
                     'source_branch': 'develop', 'target_branch': 'master', 'state': 'opened',
                     'sha': self.sha, 'web_url': self.project['web_url'] + '/-/merge_requests/3',
                     'title': 'Integrar develop', 'description': self.desc.read_text()}
        self.calls = []
        self.existing = []
        self.remote_map = {'origin': ('https://gitlab.example', 'group/app')}
        self.api = mock.Mock()
        self.api.call.side_effect = self.respond

    def respond(self, method, path, payload=None):
        self.calls.append((method, path, payload))
        if path == '/projects/group%2Fapp':
            return self.project.copy()
        if path.endswith('/repository/branches/develop'):
            return {'commit': {'id': self.sha}}
        if path.endswith('/repository/branches/master'):
            return {'commit': {'id': self.base}}
        if method == 'GET' and '/merge_requests?' in path:
            return copy.deepcopy(self.existing)
        if method == 'GET' and path == '/projects/1/merge_requests/3':
            return self.item.copy()
        if method == 'POST' and path == '/projects/1/merge_requests':
            return self.item.copy()
        self.fail(f'Unexpected API operation: {method} {path}')

    def run_api(self, *extra):
        argv = ['--transport', 'api', '--source', 'develop', '--target', 'master',
                '--title', 'Integrar develop', '--description-file', str(self.desc), *extra]
        def local_git(*args, check=True):
            result = subprocess.run(['git', *args], cwd=self.repo, capture_output=True, text=True)
            if check and result.returncode:
                raise ValueError(f'git {args[0]} falló')
            return result
        with mock.patch.object(mr, 'git', side_effect=local_git), \
             mock.patch.object(mr, 'remote_project', side_effect=lambda name: self.remote_map[name]), \
             mock.patch.object(mr, 'GitLabAPI', return_value=self.api), \
             mock.patch('sys.stdout', new_callable=io.StringIO) as out, \
             mock.patch('sys.stderr', new_callable=io.StringIO) as err:
            result = mr.main(argv)
        return result, out.getvalue(), err.getvalue()

    def test_protected_source_api_proposal_is_offline_even_when_dirty(self):
        self.prepare_api()
        (self.repo/'pending.txt').write_text('not part of the MR')
        result, out, err = self.run_api()
        self.assertEqual(result, 0, err)
        self.assertIn('"transport": "api"', out)
        self.assertIn('"local_unverified"', out)
        self.assertEqual(self.calls, [])
        args = mr.parser().parse_args(['--source', 'develop', '--target', 'master', '--title', 'MR',
                                      '--description-file', str(self.desc)])
        with self.assertRaisesRegex(ValueError, 'protegida para push'):
            mr.build_command(args)

    def test_registers_published_develop_without_push_or_merge_and_preserves_work(self):
        self.prepare_api()
        self.gitrun('switch', 'master')
        pending = self.repo/'pending.txt'; pending.write_text('keep me')
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 0, err)
        self.assertIn('"status": "MR_REGISTERED"', out)
        self.assertIn('"action": "created"', out)
        self.assertIn('"approval": "human_required"', out)
        self.assertIn('"ci": "not_run"', out)
        posts = [call for call in self.calls if call[0] == 'POST']
        self.assertEqual(len(posts), 1)
        self.assertEqual(posts[0][1], '/projects/1/merge_requests')
        self.assertEqual(posts[0][2]['description'], 'A\n\nB\n')
        for field in ['auto_merge', 'merge_when_pipeline_succeeds', 'squash', 'remove_source_branch']:
            self.assertNotIn(field, posts[0][2])
        self.assertEqual(self.gitrun('rev-parse', 'HEAD').stdout.strip(), self.base)
        self.assertEqual(self.gitrun('rev-parse', 'refs/heads/master', cwd=self.remote).stdout.strip(), self.base)
        self.assertEqual(self.gitrun('rev-parse', 'refs/heads/develop', cwd=self.remote).stdout.strip(), self.sha)
        self.assertEqual(pending.read_text(), 'keep me')

    def test_reuses_existing_without_updating_metadata(self):
        self.prepare_api(); self.existing = [self.item.copy()]
        self.item['title'] = 'A human title'
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 0, err)
        self.assertIn('"action": "existing"', out)
        self.assertIn('"metadata": "existing_unchanged"', out)
        self.assertFalse(any(call[0] != 'GET' for call in self.calls))

    def test_lists_all_pages_and_avoids_duplicate(self):
        self.prepare_api()
        original = self.respond
        def respond(method, path, payload=None):
            page = mr.parse.parse_qs(mr.parse.urlsplit(path).query).get('page', [''])[0]
            if '/merge_requests?' in path and page == '1':
                self.calls.append((method, path, payload))
                return [dict(self.item, source_project_id=99) for _ in range(100)]
            if '/merge_requests?' in path and page == '2':
                self.calls.append((method, path, payload))
                return [self.item.copy()]
            return original(method, path, payload)
        self.api.call.side_effect = respond
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 0, err)
        self.assertIn('"action": "existing"', out)
        self.assertFalse(any(call[0] == 'POST' for call in self.calls))

    def test_ambiguous_matches_do_not_create(self):
        self.prepare_api(); self.existing = [self.item.copy(), dict(self.item, iid=4)]
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 2)
        self.assertIn('Varios MR', err)
        self.assertNotIn('MR_REGISTERED', out)
        self.assertFalse(any(call[0] == 'POST' for call in self.calls))

    def test_wrong_source_sha_prevents_creation(self):
        self.prepare_api(); self.sha = 'a'*40
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 2)
        self.assertIn('SHA fuente ya publicado', err)
        self.assertNotIn('MR_REGISTERED', out)
        self.assertFalse(any(call[0] == 'POST' for call in self.calls))

    def test_api_does_not_create_without_integrable_changes(self):
        self.prepare_api(); self.gitrun('update-ref', 'refs/heads/master', self.sha, cwd=self.remote)
        self.base = self.sha
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 2)
        self.assertIn('No existen commits', err)
        self.assertFalse(any(call[0] == 'POST' for call in self.calls))

    def test_bad_identity_prevents_creation(self):
        self.prepare_api(); self.project['web_url'] = 'https://evil.example/group/app'
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 2)
        self.assertIn('Identidad del proyecto', err)
        self.assertFalse(any(call[0] == 'POST' for call in self.calls))

    def test_target_project_remote_mismatch_prevents_api_calls(self):
        self.prepare_api()
        result, out, err = self.run_api('--execute', '--target-project', 'other/app', '--target-remote', 'origin')
        self.assertEqual(result, 2)
        self.assertIn('no corresponde', err)
        self.assertEqual(self.calls, [])

    def test_verification_rejects_wrong_url_project_branches_sha_and_state(self):
        for field, value in [('web_url', 'https://evil.example/mr/3'), ('sha', 'b'*40),
                             ('source_project_id', 2), ('target_project_id', 2),
                             ('source_branch', 'other'), ('target_branch', 'other'), ('state', 'merged')]:
            with self.subTest(field=field):
                # New isolated fixture for each identity error.
                self.setUp(); self.prepare_api(); self.item[field] = value
                result, out, err = self.run_api('--execute')
                self.assertEqual(result, 2)
                self.assertIn('MR_PENDING_VERIFICATION', err)
                self.assertNotIn('MR_REGISTERED', out)

    def test_source_race_after_registration_does_not_report_success(self):
        self.prepare_api(); original = self.respond
        def respond(method, path, payload=None):
            if method == 'POST':
                self.sha = 'b'*40
            return original(method, path, payload)
        self.api.call.side_effect = respond
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 2)
        self.assertIn('fuente cambió tras', err)
        self.assertNotIn('MR_REGISTERED', out)

    def test_create_conflict_or_timeout_is_reconciled_without_second_post(self):
        self.prepare_api(); original = self.respond
        def respond(method, path, payload=None):
            if method == 'POST':
                self.calls.append((method, path, payload)); self.existing = [self.item.copy()]
                raise ValueError('API GitLab HTTP 409')
            return original(method, path, payload)
        self.api.call.side_effect = respond
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 0, err)
        self.assertIn('"action": "reconciled"', out)
        self.assertEqual(sum(call[0] == 'POST' for call in self.calls), 1)

    def test_failed_creation_remains_pending_not_success(self):
        self.prepare_api(); original = self.respond
        def respond(method, path, payload=None):
            if method == 'POST':
                self.calls.append((method, path, payload))
                raise ValueError('API GitLab inaccesible o timeout')
            return original(method, path, payload)
        self.api.call.side_effect = respond
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 2)
        self.assertIn('creación no confirmada', err)
        self.assertNotIn('MR_REGISTERED', out)
        self.assertEqual(sum(call[0] == 'POST' for call in self.calls), 1)

    def test_unsupported_api_metadata_is_not_silently_ignored(self):
        self.prepare_api()
        result, out, err = self.run_api('--execute', '--label', 'backend')
        self.assertEqual(result, 2)
        self.assertIn('solo está soportado', err)
        self.assertEqual(self.calls, [])

    def test_fork_registers_in_target_without_pushing_either_project(self):
        self.prepare_api()
        upstream = Path(self.tmp.name)/'upstream.git'
        self.gitrun('clone', '--bare', str(self.remote), str(upstream), cwd=self.tmp.name)
        self.gitrun('remote', 'add', 'upstream', str(upstream))
        self.remote_map['upstream'] = ('https://gitlab.example', 'upstream/app')
        target = {'id': 2, 'path_with_namespace': 'upstream/app',
                  'web_url': 'https://gitlab.example/upstream/app'}
        self.item.update(target_project_id=2, web_url=target['web_url']+'/-/merge_requests/3')
        original = self.respond
        def respond(method, path, payload=None):
            if path == '/projects/upstream%2Fapp':
                self.calls.append((method, path, payload)); return target.copy()
            if path == '/projects/2/merge_requests/3':
                self.calls.append((method, path, payload)); return self.item.copy()
            return original(method, path, payload)
        self.api.call.side_effect = respond
        result, out, err = self.run_api('--execute', '--target-project', 'upstream/app', '--target-remote', 'upstream')
        self.assertEqual(result, 0, err)
        self.assertIn('"status": "MR_REGISTERED"', out)
        posts = [call for call in self.calls if call[0] == 'POST']
        self.assertEqual(posts[0][1], '/projects/1/merge_requests')
        self.assertEqual(posts[0][2]['target_project_id'], 2)
        self.assertIn(('GET', '/projects/2/merge_requests/3', None), self.calls)
        self.assertEqual(self.gitrun('rev-parse', 'refs/heads/master', cwd=upstream).stdout.strip(), self.base)

    def test_pending_review_and_failed_pipeline_do_not_block_registration(self):
        self.prepare_api()
        self.item.update(approved=False, head_pipeline={'status': 'failed'}, detailed_merge_status='not_approved')
        result, out, err = self.run_api('--execute')
        self.assertEqual(result, 0, err)
        self.assertIn('"status": "MR_REGISTERED"', out)
        self.assertIn('"integration": "not_run"', out)
        self.assertIn('"ci": "not_run"', out)  # No pipeline endpoint was queried.

    def test_draft_and_destructive_api_options_are_explicit(self):
        self.prepare_api(); self.item['title'] = 'Draft: Integrar develop'
        result, out, err = self.run_api('--execute', '--draft', '--squash', '--remove-source-branch')
        self.assertEqual(result, 0, err)
        payload = next(call[2] for call in self.calls if call[0] == 'POST')
        self.assertTrue(payload['squash'])
        self.assertTrue(payload['remove_source_branch'])
        self.assertEqual(payload['title'], self.item['title'])

    def test_malformed_remote_port_error_does_not_leak_url_or_secret(self):
        for url in ['https://gitlab.example:secret-not-in-env/group/app.git',
                    'ssh://git@[malformed-secret/group/app.git']:
            with mock.patch.object(mr, 'git', return_value=mock.Mock(stdout=url)):
                with self.assertRaisesRegex(ValueError, 'contenido omitido') as exc:
                    mr.remote_project('origin')
                self.assertNotIn('secret', str(exc.exception))
                self.assertNotIn(url, str(exc.exception))

    def test_auth_is_required_only_for_execution_and_not_printed(self):
        with mock.patch.dict('os.environ', {}, clear=True):
            with self.assertRaisesRegex(ValueError, 'sin autenticación'):
                mr.GitLabAPI('https://gitlab.example')
        with mock.patch.dict('os.environ', {'GITLAB_TOKEN': 'test-secret'}, clear=True):
            api = mr.GitLabAPI('https://gitlab.example')
            self.assertEqual(api.token, 'test-secret')
            self.assertNotIn('test-secret', mr.safe_output('error https://user:test-secret@host/path test-secret'))
            self.assertIn(mr.NoRedirect, [type(handler) for handler in api.opener.handlers])

    def test_http_errors_redirects_timeout_and_bad_json_are_sanitized(self):
        from urllib.error import HTTPError, URLError
        with mock.patch.dict('os.environ', {'GITLAB_TOKEN': 'test-secret'}, clear=True):
            api = mr.GitLabAPI('https://gitlab.example')
            for code in [301, 302, 401, 403, 409, 422, 500]:
                with self.subTest(code=code), mock.patch.object(api.opener, 'open', side_effect=
                        HTTPError('https://user:test-secret@host', code, 'test-secret', {}, None)):
                    with self.assertRaisesRegex(ValueError, f'HTTP {code}') as exc:
                        api.call('GET', '/projects/1')
                    self.assertNotIn('test-secret', str(exc.exception))
            with mock.patch.object(api.opener, 'open', side_effect=URLError('test-secret')):
                with self.assertRaisesRegex(ValueError, 'inaccesible') as exc:
                    api.call('POST', '/projects/1/merge_requests', {})
                self.assertNotIn('test-secret', str(exc.exception))
            response = mock.MagicMock()
            response.__enter__.return_value.read.return_value = b'not JSON test-secret'
            with mock.patch.object(api.opener, 'open', return_value=response):
                with self.assertRaisesRegex(ValueError, 'JSON válido'):
                    api.call('GET', '/projects/1')

    def test_remote_parsing_does_not_expose_credentials_or_use_http(self):
        for url in ['git@gitlab.example:group/app.git', 'ssh://git@gitlab.example:2222/group/app.git',
                    'https://user:secret@gitlab.example/group/app.git']:
            with self.subTest(url=url), mock.patch.object(mr, 'git', return_value=mock.Mock(stdout=url)):
                self.assertEqual(mr.remote_project('origin'), ('https://gitlab.example', 'group/app'))
        for url in ['/local/repo.git', 'http://gitlab.example/group/app.git', 'https://gitlab.example/group/../app.git']:
            with mock.patch.object(mr, 'git', return_value=mock.Mock(stdout=url)):
                with self.assertRaises(ValueError):
                    mr.remote_project('origin')


if __name__=='__main__': unittest.main()
