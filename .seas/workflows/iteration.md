# Workflow: Iteración

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-iteration-management`
- `seas-backlog-planning`
- `seas-quality-gates`
- `seas-context-handoff`

## Secuencia

1. Valida estado y ejecuta `python3 .seas/scripts/select_iteration.py` para seleccionar ready; si no hay, explica si el alcance terminó o está bloqueado.
2. Crea I-xxx con objetivo, tareas y capacidad. Comprueba rama, cambios ajenos y baseline.
3. Para cada tarea, verifica DoR, marca in_progress y envía handoff al especialista apropiado.
4. Implementa con backend/frontend/database/devops/documentación según tarea; escritores secuenciales en un checkout.
5. Delega pruebas a seas-test-engineer y revisión a seas-code-reviewer; seguridad cuando el alcance lo requiera.
6. Corrige hallazgos con el especialista y vuelve a probar, hasta max_rework_cycles.
7. Evalúa gates. En GitLab, deja review mientras falta integración; prepara MR sin publicarlo salvo instrucción de publicación.
8. Persiste backlog/checkpoint por tarea; registra bloqueos y reporta resultado de la iteración.

## Salidas

- Incremento verificable, I-xxx, evidencia y estado de cada tarea.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
