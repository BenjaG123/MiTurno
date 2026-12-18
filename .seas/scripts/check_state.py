#!/usr/bin/env python3
"""Validate SEAS backlog shape, dependencies and closure evidence."""
import argparse
import json
from pathlib import Path
import sys

STATES = {'draft', 'ready', 'in_progress', 'review', 'done', 'blocked'}


def check(root):
    root = Path(root)
    project = json.loads((root / '.seas/project.json').read_text())
    backlog = json.loads((root / '.seas/state/backlog.json').read_text())
    catalog = json.loads((root / '.seas/catalog.json').read_text())
    owners = {a['id'] for a in catalog['agents']}
    errors = []
    for field in ['iteration_capacity','max_iterations_per_run','max_rework_cycles','max_parallel_writers']:
        value=project.get('execution',{}).get(field)
        if type(value) is not int or value < 1:
            errors.append(f'project.execution.{field}: debe ser entero positivo')
    tasks = backlog.get('tasks')
    if not isinstance(tasks, list):
        return ['tasks debe ser una lista']
    index = {}
    for task in tasks:
        ident = task.get('id')
        if not isinstance(ident, str) or not ident.startswith('T-'):
            errors.append('ID de tarea inválido'); continue
        if ident in index:
            errors.append(f'{ident}: ID duplicado')
        index[ident] = task
        for field in ['title', 'requirements', 'acceptance', 'depends_on', 'files', 'evidence', 'gates', 'prioritization', 'owner', 'status', 'priority']:
            if field not in task:
                errors.append(f'{ident}: falta {field}')
        if task.get('status') not in STATES:
            errors.append(f'{ident}: estado inválido')
        if task.get('owner') not in owners:
            errors.append(f'{ident}: owner desconocido')
        if task.get('priority') not in {'P0', 'P1', 'P2', 'P3'}:
            errors.append(f'{ident}: priority inválida')
        if not isinstance(task.get('risk_tags',[]),list):
            errors.append(f'{ident}: risk_tags debe ser lista')
        for field in ['requirements', 'acceptance', 'depends_on', 'files', 'evidence']:
            if not isinstance(task.get(field), list):
                errors.append(f'{ident}: {field} debe ser lista')
        p = task.get('prioritization', {})
        for field in ['business_value', 'urgency', 'risk_reduction']:
            if type(p.get(field)) is not int or p[field] not in range(1, 6):
                errors.append(f'{ident}: {field} fuera de 1..5')
        if p.get('size') not in [1, 2, 3, 5, 8] or not p.get('reason'):
            errors.append(f'{ident}: tamaño/justificación inválidos')
        if task.get('status') != 'draft':
            for field in ['requirements', 'acceptance', 'files']:
                if not task.get(field):
                    errors.append(f'{ident}: {field} vacío')
            for ac in task.get('acceptance', []):
                if not isinstance(ac, dict) or not ac.get('id') or not ac.get('description'):
                    errors.append(f'{ident}: criterio inválido')
        for relative in task.get('evidence', []):
            if not isinstance(relative, str):
                errors.append(f'{ident}: ruta de evidencia inválida'); continue
            path = (root / relative).resolve()
            if not path.is_relative_to(root.resolve()) or not path.is_file():
                errors.append(f'{ident}: evidencia inexistente o fuera del proyecto: {relative}')
        if task.get('status') == 'done':
            if not task.get('evidence'):
                errors.append(f'{ident}: done sin evidencia')
            gates = task.get('gates', {})
            required_gates=list(project['quality']['required_gates'])
            if set(task.get('risk_tags',[])) & set(project['quality']['security_required_when']):
                required_gates.append('security')
            for required in required_gates:
                if required == 'integration' and not project['quality']['integration_required']:
                    continue
                gate = gates.get(required, {})
                if not isinstance(gate, dict) or gate.get('status') != 'pass' or not gate.get('evidence'):
                    errors.append(f'{ident}: gate {required} sin pass/evidencia')
                else:
                    for evidence in gate['evidence']:
                        if evidence not in task['evidence']:
                            errors.append(f'{ident}: gate {required} cita evidencia no registrada')
            if project['quality']['integration_required']:
                if not task.get('merge_request') or not task.get('integrated_sha'):
                    errors.append(f'{ident}: done sin MR/SHA integrado')
    for ident, task in index.items():
        deps = task.get('depends_on', [])
        if not isinstance(deps, list): continue
        for dep in deps:
            if dep not in index:
                errors.append(f'{ident}: dependencia desconocida {dep}')
            elif task.get('status') in {'in_progress', 'review', 'done'} and index[dep].get('status') != 'done':
                errors.append(f'{ident}: dependencia {dep} no está done')
    visited, active = set(), set()
    def visit(ident):
        if ident in active:
            errors.append(f'Ciclo de dependencias en {ident}'); return
        if ident in visited: return
        active.add(ident)
        for dep in index[ident].get('depends_on', []):
            if dep in index: visit(dep)
        active.remove(ident); visited.add(ident)
    for ident in index: visit(ident)
    return errors


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--root', type=Path, default=Path.cwd())
    args = p.parse_args()
    try:
        errors = check(args.root)
    except (OSError, ValueError, TypeError, KeyError, AttributeError) as exc:
        print(f'Estado ilegible/inválido: {exc}', file=sys.stderr); return 2
    for error in errors: print(error, file=sys.stderr)
    if not errors: print('Estado SEAS válido (estructura; no certifica veracidad de evidencia)')
    return int(bool(errors))


if __name__ == '__main__':
    raise SystemExit(main())
