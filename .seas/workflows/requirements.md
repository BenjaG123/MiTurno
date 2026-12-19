# Workflow: Requisitos

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-requirements-analysis`
- `seas-use-cases`
- `seas-plantuml` (cuando haya diagramas o fuentes visuales)
- `seas-traceability`

## Secuencia

1. Lee la fuente y el catálogo actual.
2. Delega extracción a seas-requirements con IDs y rutas existentes.
   Para casos de uso/actividades visuales, pide seas-plantuml con `.puml`, PNG/SVG y dudas; no reemplazan criterios de aceptación.
3. Revisa supuestos, contradicciones y verificabilidad. Actualiza matriz y tareas afectadas sin borrar historia.

## Salidas

- Catálogo RF/RNF, funcionalidades, CU, AC y dudas que impiden planificación.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
