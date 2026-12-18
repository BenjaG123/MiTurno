---
name: seas-architecture-design
description: Diseñar componentes y tomar decisiones arquitectónicas proporcionadas
  al proyecto.
---

# seas-architecture-design

## Cuándo usarla

Diseñar componentes y tomar decisiones arquitectónicas proporcionadas al proyecto.

## Entradas

- RF/RNF, mapa del repositorio y restricciones; plantilla ADR.

## Procedimiento

1. Deriva responsabilidades, límites y atributos prioritarios de los requisitos.
2. Compara alternativas con restricciones y consecuencias; registra ADR solo para decisiones relevantes.
3. Define componentes, interfaces, datos, errores y despliegue; usa C4 cuando ayude.
   Para diagramas solicitados, carga `seas-plantuml`: conserva fuente `.puml`, PNG/SVG y validación; vistas C4 autocontenidas sin includes remotos.
4. Comprueba diseño mediante escenarios medibles y tareas realizables; actualiza contratos antes de implementación.

## Salidas y terminación

- `.seas/design/architecture.md`, ADR y contratos que permiten implementar sin ambigüedad crítica.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
