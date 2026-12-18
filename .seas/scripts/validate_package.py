#!/usr/bin/env python3
"""Validate SEAS structure/frontmatter/references. Not an OpenCode runtime test."""
import argparse
import ast
import json
from pathlib import Path
import sys


def frontmatter(path, yaml):
    content = path.read_text(encoding='utf-8')
    if not content.startswith('---\n'):
        raise ValueError(f'{path}: falta frontmatter')
    parts = content.split('---', 2)
    return yaml.safe_load(parts[1]), parts[2].strip()


def validate(root):
    try:
        import yaml
    except ImportError:
        raise ValueError('Instale dependencias: pip install -r .seas/requirements-validation.txt')
    root = Path(root)
    catalog = json.loads((root/'.seas/catalog.json').read_text())
    config = json.loads((root/'opencode.json').read_text())
    errors = []
    agents = {a['id']: a for a in catalog['agents']}
    skills = set(catalog['skills'])
    if config.get('default_agent') not in agents:
        errors.append('default_agent desconocido')
    def permissions(values, label):
        if not isinstance(values, list):
            errors.append(f'{label}: permissions debe ser lista'); return
        for value in values:
            if not isinstance(value, dict) or set(value) != {'action', 'resource', 'effect'} or value.get('effect') not in {'allow','ask','deny'}:
                errors.append(f'{label}: regla inválida')
    permissions(config.get('permissions'), 'config')
    legacy = {'permission','tools','prompt','temperature','top_p','maxSteps','disable'}
    for ident, agent in agents.items():
        fm, body = frontmatter(root/f'.opencode/agents/{ident}.md', yaml)
        if not body or fm.get('mode') != agent['mode'] or not fm.get('description'):
            errors.append(f'{ident}: cuerpo, descripción o modo incorrecto')
        if legacy & set(fm): errors.append(f'{ident}: campos heredados v1')
        permissions(fm.get('permissions'),ident)
        if type(fm.get('steps')) is not int or fm['steps'] < 1:
            errors.append(f'{ident}: steps inválido')
        for skill in agent['skills']:
            if skill not in skills: errors.append(f'{ident}: skill desconocida {skill}')
        if agent['mode']=='subagent' and {'action':'subagent','resource':'*','effect':'deny'} not in fm['permissions']:
            errors.append(f'{ident}: hoja puede delegar')
        if agent['readonly']:
            for action in ['edit','shell']:
                if {'action':action,'resource':'*','effect':'deny'} not in fm['permissions']:
                    errors.append(f'{ident}: falta restricción de lectura {action}')
    for ident in skills:
        fm, body = frontmatter(root/f'.opencode/skills/{ident}/SKILL.md', yaml)
        if fm.get('name') != ident or not fm.get('description') or not body:
            errors.append(f'{ident}: skill inválida')
    for command in catalog['commands']:
        ident=command['id']
        fm, body=frontmatter(root/f'.opencode/commands/{ident}.md',yaml)
        if fm.get('agent') != command['agent'] or command['agent'] not in agents:
            errors.append(f'{ident}: agente incorrecto')
        if '$ARGUMENTS' not in body or '!`' in body or 'template' in fm:
            errors.append(f'{ident}: plantilla incorrecta o shell inline')
        path=f'.seas/workflows/{command["workflow"]}.md'
        if path not in body or not (root/path).is_file(): errors.append(f'{ident}: workflow inexistente')
    for path in root.rglob('*.json'):
        json.loads(path.read_text())
    for path in root.rglob('*.py'):
        ast.parse(path.read_text(),filename=str(path))
    for path in root.rglob('*.yml'):
        yaml.safe_load(path.read_text())
    for kind,key in [('agents','agents'),('commands','commands')]:
        actual={p.stem for p in (root/f'.opencode/{kind}').glob('*.md')}
        expected={a['id'] for a in catalog[key]}
        if actual != expected: errors.append(f'{kind}: catálogo no coincide con archivos')
    actual={p.parent.name for p in (root/'.opencode/skills').rglob('SKILL.md')}
    if actual != skills: errors.append('skills: catálogo no coincide con archivos')
    actual={p.stem for p in (root/'.seas/workflows').glob('*.md')}
    if actual != set(catalog['workflows']): errors.append('workflows: catálogo no coincide')
    return errors


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--root',type=Path,default=Path.cwd())
    args=p.parse_args()
    try: errors=validate(args.root)
    except (OSError,ValueError,TypeError,KeyError) as exc:
        print(str(exc),file=sys.stderr); return 2
    for error in errors: print(error,file=sys.stderr)
    if not errors: print('Paquete SEAS válido: estructura/frontmatter/referencias; runtime OpenCode pendiente')
    return int(bool(errors))


if __name__=='__main__':
    raise SystemExit(main())
