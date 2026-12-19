#!/usr/bin/env python3
"""Install SEAS project files without overwriting existing files. Plan by default."""
import argparse
from pathlib import Path
import shutil
import sys


def plan(source, target):
    source, target = Path(source).resolve(), Path(target).resolve()
    if source == target or source in target.parents or target in source.parents:
        raise ValueError('Origen/destino deben estar separados; no instale dentro del paquete')
    files = []
    for base in ['.opencode', '.seas']:
        for path in sorted((source / base).rglob('*')):
            if path.is_file() and '__pycache__' not in path.parts and path.suffix != '.pyc':
                files.append((path, target / path.relative_to(source)))
    for path in ['AGENTS.md', 'opencode.json']:
        files.append((source/path, target/path))
    # Do not silently supersede another config in either supported location.
    competing = [target/'opencode.jsonc', target/'.opencode/opencode.json', target/'.opencode/opencode.jsonc']
    collisions = [str(dst.relative_to(target)) for _, dst in files if dst.exists() or dst.is_symlink()]
    collisions += [str(p.relative_to(target)) for p in competing if p.exists() or p.is_symlink()]
    for _, dst in files:
        if any(p.is_symlink() for p in [dst, *dst.parents] if p != target.parent):
            raise ValueError(f'Destino con symlink: {dst}')
    return files, sorted(set(collisions))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('target', type=Path)
    p.add_argument('--apply', action='store_true')
    args = p.parse_args()
    source = Path(__file__).resolve().parents[2]
    try:
        files, collisions = plan(source, args.target)
        print(f'{len(files)} archivos de SEAS; destino: {args.target.resolve()}')
        if collisions:
            print('Colisiones: ' + ', '.join(collisions))
            print('Sin cambios. Integre manualmente conforme a docs/INSTALLATION.md.')
            return 1
        if not args.apply:
            print('Plan sin cambios. Añada --apply para instalar.'); return 0
        target = args.target.resolve()
        target.mkdir(parents=True, exist_ok=True)
        for src, dst in files:
            dst.parent.mkdir(parents=True, exist_ok=True)
            # Exclusive creation avoids a race that could overwrite user data.
            with src.open('rb') as inp, dst.open('xb') as out:
                shutil.copyfileobj(inp, out)
        print('Instalación completada; revise project.json y ejecute la prueba de humo del README.')
        return 0
    except (OSError, ValueError) as exc:
        print(f'Instalación detenida: {exc}. Si hubo escrituras, inspeccione destino antes de reintentar.', file=sys.stderr)
        return 2


if __name__ == '__main__':
    raise SystemExit(main())
