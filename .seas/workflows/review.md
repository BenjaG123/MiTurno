# Workflow: Revisión

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-code-review`
- `seas-security-assessment`
- `seas-quality-gates`

## Secuencia

1. Identifica base y SHA/diff exacto, tareas y evidencia.
2. Delega a seas-code-reviewer y seas-security-reviewer cuando corresponda; lectores pueden trabajar en paralelo.
3. Persiste hallazgos del retorno; comprueba gates y reporta correcciones requeridas.

## Salidas

- Informe independiente y decisión de integración.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
