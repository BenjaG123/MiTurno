#!/usr/bin/env python3
"""Prepare/register GitLab MRs via push or explicit API. Never approve or merge."""
import argparse
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
from urllib import error, parse, request


def git(*args, check=True):
    result = subprocess.run(['git', *args], text=True, capture_output=True)
    if check and result.returncode:
        raise ValueError(f'git {args[0]} falló: {safe_output(result.stderr.strip())}')
    return result


def text_value(value, field):
    if not value or any(ord(c) < 32 for c in value):
        raise ValueError(f'{field}: valor vacío o caracteres de control')
    return value


def safe_output(value):
    # Git diagnostics can echo authenticated URLs; never expose them or API tokens.
    value = re.sub(r'(?:https?|ssh)://\S+', '[URL omitida]', value)
    for name in ['GITLAB_TOKEN', 'GITLAB_ACCESS_TOKEN']:
        token = os.environ.get(name)
        if token:
            value = value.replace(token, '[secreto omitido]')
    return value


def validate_input(args):
    for field in ['remote', 'source', 'target', 'title']:
        text_value(getattr(args, field), field)
    if any(getattr(args, x).startswith('-') for x in ['remote', 'source', 'target']):
        raise ValueError('Remoto y ramas no pueden comenzar con guion')
    if args.source == args.target and not args.target_project:
        raise ValueError('Las ramas origen y destino deben ser distintas')
    description = Path(args.description_file).read_text(encoding='utf-8')
    if '\0' in description:
        raise ValueError('La descripción contiene NUL')
    if not description.strip():
        raise ValueError('La descripción está vacía')
    return description.replace('\r\n', '\n').replace('\r', '\n')


def build_command(args):
    description = validate_input(args)
    if args.source in args.protected_branch:
        raise ValueError('La rama origen está protegida para push; use --transport api para abrir un MR sin publicarla')
    description = description.replace('\r\n', '\n').replace('\r', '\n').replace('\n', '\\n')
    options = ['merge_request.create', f'merge_request.target={args.target}',
               f'merge_request.title={args.title}', f'merge_request.description={description}']
    for flag in ['target_project', 'milestone']:
        val = getattr(args, flag)
        if val:
            options.append(f'merge_request.{flag}={text_value(val, flag)}')
    for flag in ['label', 'unlabel', 'assign', 'unassign']:
        for val in getattr(args, flag):
            options.append(f'merge_request.{flag}={text_value(val, flag)}')
    for flag in ['draft', 'remove_source_branch', 'squash']:
        if getattr(args, flag):
            options.append(f'merge_request.{flag}')
    command = ['git', 'push', '-u', args.remote, f'{args.source}:refs/heads/{args.source}']
    for option in options:
        command += ['-o', option]
    return command


def parser():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--remote', default='origin')
    p.add_argument('--source', required=True)
    p.add_argument('--target', required=True)
    p.add_argument('--title', required=True)
    p.add_argument('--transport', choices=['push', 'api'], default='push',
                   help='push publica commits; api registra un MR sobre un SHA ya publicado, sin push')
    p.add_argument('--description-file', required=True)
    p.add_argument('--target-project')
    p.add_argument('--target-remote', help='Remoto configurado del upstream; requerido al ejecutar con --target-project')
    p.add_argument('--milestone')
    for flag in ['label', 'unlabel', 'assign', 'unassign']:
        p.add_argument('--' + flag, action='append', default=[])
    for flag in ['draft', 'remove-source-branch', 'squash', 'execute']:
        p.add_argument('--' + flag, action='store_true')
    p.add_argument('--protected-branch', action='append', default=['main', 'master', 'develop'])
    return p


def remote_project(remote):
    """Derive HTTPS origin/project from a configured remote, without exposing its URL."""
    url = git('remote', 'get-url', remote).stdout.strip()
    if '://' not in url:
        match = re.fullmatch(r'(?:[^/@:]+@)?([a-zA-Z0-9.-]+):(.+)', url)
        if not match:
            raise ValueError('API requiere un remoto GitLab HTTPS o SSH, no una ruta local')
        origin, path = 'https://' + match[1].lower(), match[2]
    else:
        try:
            parts = parse.urlsplit(url)
            hostname, remote_port = parts.hostname, parts.port
        except ValueError:
            raise ValueError('URL del remoto API malformada; contenido omitido') from None
        if parts.scheme not in ['https', 'ssh'] or not hostname or parts.query or parts.fragment:
            raise ValueError('Remoto API inválido: requiere GitLab HTTPS o SSH')
        host = hostname.lower()
        if not re.fullmatch(r'[a-zA-Z0-9.-]+', host):
            raise ValueError('Host del remoto API no soportado')
        # An SSH port is not an HTTPS port. HTTPS ports are retained.
        port = f':{remote_port}' if parts.scheme == 'https' and remote_port else ''
        origin, path = 'https://' + host + port, parts.path
    path = parse.unquote(path).strip('/').removesuffix('.git')
    if '/' not in path or any(not part or part in ['.', '..'] for part in path.split('/')):
        raise ValueError('Ruta de proyecto GitLab inválida')
    if not re.fullmatch(r'[a-zA-Z0-9_./-]+', path):
        raise ValueError('Ruta de proyecto GitLab no soportada')
    return origin, path


class NoRedirect(request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class GitLabAPI:
    def __init__(self, origin):
        token = os.environ.get('GITLAB_TOKEN') or os.environ.get('GITLAB_ACCESS_TOKEN')
        if not token:
            raise ValueError('API sin autenticación: configure GITLAB_TOKEN o GITLAB_ACCESS_TOKEN en el entorno; no comparta su valor')
        if any(ord(c) < 32 for c in token):
            raise ValueError('Credencial API inválida')
        self.base = origin + '/api/v4'
        self.token = token
        self.opener = request.build_opener(NoRedirect())

    def call(self, method, path, payload=None):
        data = json.dumps(payload, ensure_ascii=False).encode('utf-8') if payload is not None else None
        req = request.Request(self.base + path, data=data, method=method,
                              headers={'PRIVATE-TOKEN': self.token, 'Content-Type': 'application/json'})
        try:
            with self.opener.open(req, timeout=30) as response:
                return json.load(response)
        except error.HTTPError as exc:
            # Do not print response bodies, headers, URLs or credentials.
            code = exc.code
            exc.close()
            raise ValueError(f'API GitLab HTTP {code}; revise permisos/entrada, sin cambio de transporte') from None
        except (error.URLError, OSError):
            raise ValueError('API GitLab inaccesible o timeout; no se reintenta la creación') from None
        except (ValueError, UnicodeError):
            raise ValueError('Respuesta API GitLab no es JSON válido') from None


def project_info(api, origin, path):
    info = api.call('GET', '/projects/' + parse.quote(path, safe=''))
    if (not isinstance(info, dict) or type(info.get('id')) is not int or info['id'] < 1
            or info.get('path_with_namespace') != path or info.get('web_url') != origin + '/' + path):
        raise ValueError('Identidad del proyecto API no coincide con el remoto configurado')
    return info


def branch_sha(api, project_id, branch):
    info = api.call('GET', f'/projects/{project_id}/repository/branches/' + parse.quote(branch, safe=''))
    commit = info.get('commit') if isinstance(info, dict) else None
    sha = commit.get('id') if isinstance(commit, dict) else None
    if not isinstance(sha, str) or not re.fullmatch(r'[a-f0-9]{40,64}', sha):
        raise ValueError('SHA de rama API ausente o inválido')
    return sha


def api_payload(args, description):
    # These metadata operations remain available via push; do not silently drop them.
    for field in ['milestone', 'label', 'unlabel', 'assign', 'unassign']:
        if getattr(args, field):
            raise ValueError(f'--{field} solo está soportado por --transport push; para API use la interfaz web')
    payload = {'source_branch': args.source, 'target_branch': args.target,
               'title': ('Draft: ' if args.draft and not args.title.startswith('Draft: ') else '') + args.title,
               'description': description}
    if args.remove_source_branch:
        payload['remove_source_branch'] = True
    if args.squash:
        payload['squash'] = True
    return payload


def find_open_mr(api, source_id, target_id, args):
    matches = []
    for page in range(1, 101):
        query = parse.urlencode({'state': 'opened', 'scope': 'all', 'source_branch': args.source,
                                 'target_branch': args.target, 'per_page': 100, 'page': page})
        rows = api.call('GET', f'/projects/{target_id}/merge_requests?' + query)
        if not isinstance(rows, list) or any(not isinstance(row, dict) for row in rows):
            raise ValueError('Listado de MR API inválido')
        matches.extend(row for row in rows if row.get('source_project_id') == source_id
                       and row.get('target_project_id') == target_id and row.get('source_branch') == args.source
                       and row.get('target_branch') == args.target and row.get('state') == 'opened')
        if len(rows) < 100:
            break
    else:
        raise ValueError('Listado de MR excede el límite de paginación; no se crea para evitar duplicados')
    if len(matches) > 1:
        raise ValueError('Varios MR abiertos coinciden; requiere revisión humana, sin crear otro')
    return matches[0] if matches else None


def register_api(args, local_sha, target_remote, payload):
    origin, source_path = remote_project(args.remote)
    target_origin, target_path = remote_project(target_remote)
    if target_origin != origin or (args.target_project and args.target_project != target_path):
        raise ValueError('El remoto destino no corresponde al proyecto/instancia GitLab solicitados')
    api = GitLabAPI(origin)
    source = project_info(api, origin, source_path)
    target = project_info(api, origin, target_path) if target_path != source_path else source
    source_id, target_id = source['id'], target['id']
    if branch_sha(api, source_id, args.source) != local_sha:
        raise ValueError('API requiere el SHA fuente ya publicado e igual al local; no se hace push automático')
    target_sha = branch_sha(api, target_id, args.target)
    git('fetch', '--no-tags', '--no-recurse-submodules', target_remote, f'refs/heads/{args.target}')
    if git('rev-parse', '--verify', 'FETCH_HEAD^{commit}').stdout.strip() != target_sha:
        raise ValueError('El destino cambió durante la verificación; revise antes de crear el MR')
    comparison = inspect_changes(local_sha, target_sha)
    comparison['reference'] = 'remote_fetched_api_verified'
    print(json.dumps({'mode': 'execute', 'transport': 'api', 'source_sha': local_sha,
                      'source_project': source_path, 'target_project': target_path,
                      'comparison': comparison}, ensure_ascii=False, indent=2))
    item = find_open_mr(api, source_id, target_id, args)
    action = 'existing'
    if item is None:
        if branch_sha(api, source_id, args.source) != local_sha:
            raise ValueError('La fuente cambió antes de crear el MR; no se registra')
        payload = dict(payload, target_project_id=target_id)
        # Even if POST times out, the server may have created the MR. Never retry POST blindly.
        print('MR_PENDING_VERIFICATION: se enviará una única creación; ante un fallo consulte GitLab antes de repetir.')
        try:
            item = api.call('POST', f'/projects/{source_id}/merge_requests', payload)
            action = 'created'
        except ValueError as exc:
            item = find_open_mr(api, source_id, target_id, args)
            if item is None:
                raise ValueError(f'MR_PENDING_VERIFICATION: {exc}; creación no confirmada') from None
            action = 'reconciled'
    iid = item.get('iid') if isinstance(item, dict) else None
    if type(iid) is not int or iid < 1:
        raise ValueError('MR_PENDING_VERIFICATION: respuesta sin IID válido')
    info = api.call('GET', f'/projects/{target_id}/merge_requests/{iid}')
    expected = {'source_project_id': source_id, 'target_project_id': target_id,
                'source_branch': args.source, 'target_branch': args.target,
                'sha': local_sha, 'state': 'opened', 'iid': iid,
                'web_url': target['web_url'] + f'/-/merge_requests/{iid}'}
    if not isinstance(info, dict) or any(info.get(k) != v for k, v in expected.items()):
        raise ValueError('MR_PENDING_VERIFICATION: URL/proyectos/ramas/SHA/estado no coinciden')
    if action == 'created' and any(info.get(k) != payload[k] for k in ['title', 'description']):
        raise ValueError('MR_PENDING_VERIFICATION: título/descripción no registrados como se solicitaron')
    if branch_sha(api, source_id, args.source) != local_sha:
        raise ValueError('MR_PENDING_VERIFICATION: la fuente cambió tras registrar el MR')
    print(json.dumps({'status': 'MR_REGISTERED', 'action': action, **expected,
                      'metadata': 'applied' if action == 'created' else 'existing_unchanged',
                      'approval': 'human_required', 'integration': 'not_run', 'ci': 'not_run'},
                     ensure_ascii=False, indent=2))
    print('MR_REGISTERED: registrado en GitLab; aprobación y fusión corresponden a un humano. CI no verificado.')
    return 0


def inspect_changes(source_sha, target_sha):
    commits = int(git('rev-list', '--count', f'{target_sha}..{source_sha}').stdout.strip())
    if not commits:
        raise ValueError('No existen commits para integrar respecto de la rama destino')
    comparison = f'{target_sha}...{source_sha}'
    changes = git('diff', '--name-status', comparison).stdout.strip()
    if not changes:
        raise ValueError('No existen cambios de archivos para integrar; no cree commits vacíos')
    return {'status': 'pass', 'target_sha': target_sha, 'commit_count': commits,
            'name_status': changes, 'diff_stat': git('diff', '--stat', comparison).stdout.strip()}


def main(argv=None):
    args = parser().parse_args(argv)
    try:
        description = validate_input(args)
        command = build_command(args) if args.transport == 'push' else None
        payload = api_payload(args, description) if args.transport == 'api' else None
        version = git('--version').stdout.split()[-1].split('.')
        if tuple(map(int, version[:2])) < (2, 18):
            raise ValueError('Se requiere Git >=2.18 para la opción -o')
        git('rev-parse', '--show-toplevel')
        for branch in [args.source, args.target]:
            git('check-ref-format', '--branch', branch)
        current = git('branch', '--show-current').stdout.strip()
        if args.transport == 'push' and current != args.source:
            raise ValueError(f'La rama actual {current!r} no es la source solicitada')
        if args.transport == 'push' and git('status', '--porcelain').stdout.strip():
            raise ValueError('El checkout tiene cambios sin commit; revise antes de publicar')
        remotes = git('remote').stdout.splitlines()
        if args.remote not in remotes:
            raise ValueError('El remoto debe ser un nombre configurado, no una URL arbitraria')
        if args.target_remote and not args.target_project:
            raise ValueError('--target-remote requiere --target-project')
        target_remote = args.target_remote or args.remote
        if target_remote not in remotes:
            raise ValueError('El remoto upstream debe ser un nombre configurado')
        local_sha = git('rev-parse', f'refs/heads/{args.source}').stdout.strip()
        comparison = {'status': 'not_run', 'reason': 'No hay referencia local del destino; --execute la obtiene y verifica'}
        if args.execute:
            if args.target_project and not args.target_remote:
                raise ValueError('Para forks, indique --target-remote y confirme que corresponde a --target-project mediante GitLab web/API')
            if args.transport == 'api':
                return register_api(args, local_sha, target_remote, payload)
            # Verify remote source SHA rather than trusting possibly stale tracking refs.
            remote_source = git('ls-remote', '--heads', args.remote, f'refs/heads/{args.source}').stdout.strip()
            if remote_source and remote_source.split()[0] == local_sha:
                raise ValueError('Sin commits nuevos: use --transport api --execute o GitLab web o API autorizada; no cree commits vacíos')
            # Fetch the exact destination without pulling or modifying the working branch.
            git('fetch', '--no-tags', '--no-recurse-submodules', target_remote, f'refs/heads/{args.target}')
            target_sha = git('rev-parse', '--verify', 'FETCH_HEAD^{commit}').stdout.strip()
            comparison = inspect_changes(local_sha, target_sha)
            comparison['reference'] = 'remote_fetched'
        elif not args.target_project or args.target_remote:
            target = git('rev-parse', '--verify', f'refs/remotes/{target_remote}/{args.target}^{{commit}}', check=False)
            if not target.returncode:
                comparison = inspect_changes(local_sha, target.stdout.strip())
                comparison['reference'] = 'local_unverified'
        proposal = {'mode': 'execute' if args.execute else 'proposal', 'transport': args.transport,
                           'source_sha': local_sha, 'comparison': comparison,
                           'argv': command, 'display': shlex.join(command) if command else None}
        if payload is not None:
            proposal['api_payload'] = payload
            proposal['authentication'] = 'environment_required_on_execute'
            proposal['local_changes'] = 'excluded_from_remote_mr'
        print(json.dumps(proposal, ensure_ascii=False, indent=2))
        if not args.execute:
            print('Propuesta local: sin red ni publicación. --execute publica/registra según --transport; nunca fusiona.')
            return 0
        result = subprocess.run(command, text=True, capture_output=True)
        print(safe_output(result.stdout), end='')
        print(safe_output(result.stderr), file=sys.stderr, end='')
        if result.returncode:
            return result.returncode
        print('MR_PENDING_VERIFICATION: confirme MR, URL, ramas y SHA mediante GitLab web/API; CI no verificado.')
        return 0
    except (OSError, ValueError) as exc:
        print(safe_output(str(exc)), file=sys.stderr)
        return 2


if __name__ == '__main__':
    raise SystemExit(main())
