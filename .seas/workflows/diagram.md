# Workflow: Diagramas PlantUML

## Entrada

Solicitud, texto/archivos/imágenes autorizados, `.seas/project.json` y rutas de salida.

## Skills

- `seas-plantuml`
- `seas-context-handoff`

## Secuencia

1. Lee fuentes y estado; determina tipo y alcance. No exijas backlog de aplicación
   para un diagrama aislado ni inventes requisitos para completarlo.
2. Encarga requisitos/CU a seas-requirements, datos a seas-database, arquitectura a
   seas-architect o reconstrucción/documentación general a seas-technical-writer.
   El handoff incluye fuentes, destino, criterios, SHA, permisos y necesidad de visión.
   Un escritor a la vez; no crees otro agente especializado para esta operación.
3. El consumidor carga seas-plantuml, genera/recupera `.puml`, valida y renderiza.
4. Comprueba archivos, informes y fidelidad semántica/visual cuando sea posible.
   Una extracción sin metadatos requiere visión; si falta esa capacidad, informa bloqueo.
5. Entrega rutas y evidencia. Actualiza checkpoint; backlog solo por el PM cuando
   exista una tarea asociada. No publiques, fusiones ni despliegues.

## Salidas

Fuente editable, PNG/SVG, informe con huellas, fuentes y dudas de reconstrucción.

## Fallos y recuperación

Conserva evidencia parcial; dependencia ausente es `not_run`, sintaxis inválida es
`fail` y comparación visual no realizada es `not_run`. No declares entrega completa
si faltan las imágenes pedidas. No reduzcas aislamiento ni sobrescribas artefactos ajenos.
