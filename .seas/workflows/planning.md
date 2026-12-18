# Workflow: Planificación

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-backlog-planning`
- `seas-traceability`
- `seas-risk-tracking`

## Secuencia

1. Lee requisitos, diseño y capacidad; completa lo imprescindible mediante especialistas.
2. Descompón tareas con `.seas/templates/task.json`, sin campos de ejemplo pendientes.
3. Registra razones de puntuación y prioridad; verifica dependencias y ausencia de ciclos.
4. Ejecuta `python3 .seas/scripts/check_state.py`; ejecuta `python3 .seas/scripts/select_iteration.py` para seleccionar elegibles hasta capacidad y registra la propuesta de I-xxx.

## Salidas

- Backlog válido y propuesta realizable; ningún trabajo de desarrollo se considera realizado por planificarlo.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
