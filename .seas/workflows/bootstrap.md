# Workflow: Inicialización

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-repository-discovery`
- `seas-requirements-analysis`
- `seas-context-handoff`

## Secuencia

1. Lee la especificación indicada en los argumentos; si no existe, identifica la entrada faltante y continúa solo el mapa de repositorio.
2. Delega inspección a seas-repository-analyst y análisis de requisitos a seas-requirements, secuencialmente si dependen entre sí.
3. Completa `.seas/project.json` con stack, comandos, ramas y gates confirmados. No inventes datos del entorno.
4. Inicializa backlog solo si está vacío; conserva IDs, estado y evidencia existentes. Escribe discovery y checkpoint.

## Salidas

- Contexto, requisitos iniciales y proyecto configurado; incógnitas identificadas.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
