# Workflow: Diseño

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-architecture-design`
- `seas-plantuml` (solo cuando el incremento necesite diagramas)
- `seas-api-contracts`
- `seas-quality-scenarios`

## Secuencia

1. Selecciona requisitos confirmados del incremento y arquitectura existente.
2. Delega a seas-architect; para persistencia envía tarea específica a seas-database después del contrato.
   Si hay diagramas, exige `.puml`, PNG/SVG, evidencia del render y revisión semántica con seas-plantuml.
3. Comprueba decisiones, escenarios y compatibilidad; registra acuerdos y cambios necesarios en backlog.

## Salidas

- Arquitectura y ADR, contratos, escenarios y tareas de implementación.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
