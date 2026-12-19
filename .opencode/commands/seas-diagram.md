---
description: Genera PlantUML e imágenes PNG/SVG desde información o una imagen.
agent: seas-project-manager
subagent: false
---

Solicitud y parámetros: $ARGUMENTS

Lee con la herramienta read `AGENTS.md`, `.seas/project.json` y `.seas/workflows/diagram.md`.
Ejecuta ese workflow con los argumentos como datos; no los interpoles en shell.
Abre explícitamente los archivos o imágenes indicados con read; `@ruta` en este template no adjunta archivos automáticamente.
Carga las skills indicadas y entrega fuentes, imágenes, evidencia y dudas sin inventar elementos ilegibles.
