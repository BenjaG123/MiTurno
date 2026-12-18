# Workflow: Pruebas

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-test-design`
- `seas-traceability`
- `seas-quality-gates`

## Secuencia

1. Lee tarea, criterios y comandos del proyecto.
2. Delega diseño/ejecución a seas-test-engineer.
3. Persiste resultados y matrix AC/test/evidencia; fallos originan tareas de corrección, no cambios silenciosos de criterios.

## Salidas

- Plan y evidencia de prueba; gates pass/fail/not_run.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
