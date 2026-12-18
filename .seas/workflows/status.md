# Workflow: Estado

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-risk-tracking`

## Secuencia

1. Lee backlog, riesgos, último I-xxx y checkpoint sin escribir archivos ni ejecutar mutaciones.
2. Comprueba estado con `python3 .seas/scripts/check_state.py` si el entorno lo permite.
3. Resume done, review, in_progress, ready y blocked; distingue tareas completadas de software desplegado.

## Salidas

- Reporte de avance con evidencia y siguiente acción.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
