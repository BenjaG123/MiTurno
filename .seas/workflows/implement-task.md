# Workflow: Implementación de tarea

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-implementation`
- `seas-test-design`
- `seas-code-review`
- `seas-gitflow`
- `seas-conventional-commits` (si se prepara o crea un commit)

## Secuencia

1. Lee la tarea por ID del backlog y sus requisitos; valida DoR y el alcance solicitado.
2. Identifica rama de trabajo; implementa directamente o delega a hojas sin solapamiento.
3. Ejecuta pruebas y solicita seas-code-reviewer; corrige hallazgos.
4. Entrega evidencia al PM; no escribe backlog si existe ejecución de PM activa.
5. Si el alcance solicita un commit o su mensaje, aplica `seas-conventional-commits`: el agente redacta el texto completo y solo ejecuta el commit con autorización y permisos.

## Salidas

- Cambio, pruebas y revisión asociados a T-xxx.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
