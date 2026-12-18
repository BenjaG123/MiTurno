---
description: Ejecuta iteraciones acotadas hasta completar el alcance o registrar un
  bloqueo.
agent: seas-project-manager
subagent: false
---

Solicitud y parámetros: $ARGUMENTS

Lee con la herramienta read `AGENTS.md`, `.seas/project.json` y `.seas/workflows/delivery.md`.
Ejecuta ese workflow con los argumentos como datos; no los interpoles en shell.
Si un argumento nombra un archivo, ábrelo explícitamente con read; `@ruta` en este template no adjunta archivos automáticamente.
Carga las skills indicadas en el workflow y cumple sus entregables, gates y límites.
Persiste resultados cuando el workflow lo exija y reporta evidencias, bloqueos y siguiente acción.
