#!/usr/bin/env python3
"""Select eligible tasks deterministically without modifying the backlog."""
import argparse
import json
from pathlib import Path
import sys
from check_state import check


def select(tasks, capacity):
    index = {t['id']: t for t in tasks}
    eligible = [t for t in tasks if t['status']=='ready' and
                all(index[d]['status']=='done' for d in t['depends_on'])]
    def score(t):
        p=t['prioritization']
        return (p['business_value']+p['urgency']+p['risk_reduction'])/p['size']
    eligible.sort(key=lambda t:(int(t['priority'][1]),-score(t),t['id']))
    selected, excluded, total=[],[],0
    for task in eligible:
        size=task['prioritization']['size']
        if total+size <= capacity:
            selected.append({'id':task['id'],'score':round(score(task),4),'size':size}); total+=size
        else:
            excluded.append({'id':task['id'],'reason':'capacity'})
    return {'capacity':capacity,'selected_size':total,'selected':selected,'excluded':excluded}


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--root',type=Path,default=Path.cwd())
    p.add_argument('--capacity',type=int)
    args=p.parse_args()
    try:
        errors=check(args.root)
        if errors: raise ValueError('; '.join(errors))
        project=json.loads((args.root/'.seas/project.json').read_text())
        tasks=json.loads((args.root/'.seas/state/backlog.json').read_text())['tasks']
        capacity=args.capacity if args.capacity is not None else project['execution']['iteration_capacity']
        if capacity < 1: raise ValueError('Capacidad debe ser positiva')
        print(json.dumps(select(tasks,capacity),ensure_ascii=False,indent=2)); return 0
    except (OSError,ValueError,KeyError,TypeError) as exc:
        print(str(exc),file=sys.stderr); return 2


if __name__=='__main__':
    raise SystemExit(main())
