#!/usr/bin/env python3
"""GitLab CI Lint: validates/simulates configuration; never executes jobs."""
import argparse
import json
import os
from pathlib import Path
import sys
import urllib.error
import urllib.parse
import urllib.request


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--url', default='https://gitlab.com')
    p.add_argument('--project', required=True, help='ID o namespace/proyecto')
    p.add_argument('--file', default='.gitlab-ci.yml')
    p.add_argument('--ref')
    p.add_argument('--dry-run', action='store_true', help='Simula creación; no es ejecución de jobs')
    p.add_argument('--output', required=True)
    args = p.parse_args()
    try:
        endpoint = urllib.parse.urlsplit(args.url)
        if endpoint.scheme != 'https' or not endpoint.netloc or endpoint.username or endpoint.password or endpoint.query or endpoint.fragment:
            raise ValueError('Use URL HTTPS de GitLab sin credenciales, query ni fragmento')
        token = os.environ.get('GITLAB_TOKEN')
        if not token:
            raise ValueError('Falta GITLAB_TOKEN en el entorno; no incluya tokens en argumentos/archivos')
        body = {'content': Path(args.file).read_text(encoding='utf-8'), 'dry_run': args.dry_run, 'include_jobs': True}
        if args.ref:
            body['ref'] = args.ref
        url = args.url.rstrip('/') + '/api/v4/projects/' + urllib.parse.quote(args.project, safe='') + '/ci/lint'
        request = urllib.request.Request(url, data=json.dumps(body).encode(), headers={
            'PRIVATE-TOKEN': token, 'Content-Type': 'application/json'}, method='POST')
        with urllib.request.build_opener(NoRedirect()).open(request, timeout=30) as response:
            result = json.load(response)
        # Do not persist merged YAML, includes or variable values; only validation summary.
        summary = {k: result.get(k) for k in ['valid', 'errors', 'warnings']}
        summary['job_names'] = [j.get('name') for j in result.get('jobs', [])]
        summary['mode'] = 'simulation' if args.dry_run else 'static'
        summary['ref'] = args.ref
        # Server messages may echo user YAML. Redact token before writing any summary.
        rendered = json.dumps(summary, ensure_ascii=False, indent=2).replace(token, '[REDACTED]')
        output = Path(args.output)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(rendered + '\n', encoding='utf-8')
        print('CI Lint válido' if result.get('valid') is True else 'CI Lint inválido')
        return 0 if result.get('valid') is True else 1
    except urllib.error.HTTPError as exc:
        print(f'CI Lint HTTP {exc.code}; comprobar URL, permisos y proyecto', file=sys.stderr)
        return 2
    except (OSError, ValueError, urllib.error.URLError) as exc:
        print(f'CI Lint no disponible: {type(exc).__name__}', file=sys.stderr)
        return 2


if __name__ == '__main__':
    raise SystemExit(main())
