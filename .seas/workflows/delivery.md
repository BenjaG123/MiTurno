# Workflow: Ejecución del alcance

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-iteration-management`
- `seas-quality-gates`
- `seas-context-handoff`

## Secuencia

1. Determina alcance solicitado y estado actual. Si no hay catálogo/backlog, ejecuta bootstrap, requirements, design y planning en ese orden según falte.
2. Repite iteration como máximo max_iterations_per_run; no reinicies el contador dentro de esta ejecución.
3. Si una tarea queda review por integración, informa y continúa solo las independientes que no requieren esa dependencia.
4. Finaliza al completar el alcance, llegar al límite o encontrar bloqueo que impida progreso.
5. Guarda checkpoint y siguiente comando. Reanudar necesita verificar estado; nunca declarar todo done por llegar al límite.

## Salidas

- Incrementos ejecutados dentro del límite, avance real y checkpoint.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
