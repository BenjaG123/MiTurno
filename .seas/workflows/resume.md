# Workflow: Reanudación

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-context-handoff`
- `seas-iteration-management`

## Secuencia

1. Lee checkpoint, backlog, iteración y evidencias citadas.
2. Comprueba rama/SHA y cambios ajenos; identifica evidencia invalidada por cambios posteriores.
3. Verifica si acciones externas ya ocurrieron antes de repetir push, MR o despliegue.
4. Continúa desde la siguiente acción del checkpoint respetando los límites de una nueva ejecución.

## Salidas

- Trabajo retomado sin duplicar mutaciones y nuevo checkpoint.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
