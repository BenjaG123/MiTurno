# Workflow: Mantenimiento

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-maintenance`
- `seas-risk-tracking`
- `seas-test-design`
- `seas-context-handoff`
- `seas-conventional-commits` (si se prepara o crea un commit)

## Secuencia

1. Lee reporte/versiones, historial y requisitos afectados.
2. Delega análisis a seas-maintenance-analyst y reproducción al especialista pertinente.
3. Devuelve propuesta al PM o registra un informe de tarea nueva sin competir con un backlog activo.
4. Coordina reparación, prueba de regresión y revisión independientes con límite de correcciones.
5. Persiste resultado y aprendizaje con fuente; prepara MR conforme a política.
6. Para commits de reparación, hotfix o revert solicitados, aplica `seas-conventional-commits` y entrega el mensaje completo; no reescribas historial ni ejecutes operaciones fuera del alcance.

## Salidas

- Diagnóstico, reparación/plan, regresión y aprendizaje validado.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
