# Workflow: Entrega

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-release-management`
- `seas-quality-gates`
- `seas-conventional-commits` (si se prepara o crea un commit de versión)

## Secuencia

1. Comprueba integración observada y gates para SHA exacto.
2. Coordina seas-devops y seas-technical-writer para artefactos, notas y recuperación.
3. Prepara por defecto; publica/tag/despliega solo si el alcance lo solicita expresamente.
4. Registra resultado observado y restricciones de entorno.
5. Si la entrega incluye un commit de versión solicitado, redacta el mensaje completo con `seas-conventional-commits`; no confundas commit con tag ni amplíes la autorización.

## Salidas

- Plan/entrega, notas, versión y recuperación verificables.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
