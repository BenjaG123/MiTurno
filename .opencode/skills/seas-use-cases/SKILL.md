---
name: seas-use-cases
description: Documentar interacciones mediante casos de uso y criterios de aceptación.
---

# seas-use-cases

## Cuándo usarla

Documentar interacciones mediante casos de uso y criterios de aceptación.

## Entradas

- RF/F y actores; plantilla `.seas/templates/use-case.md`.

## Procedimiento

1. Especifica objetivo, actor, precondiciones, disparador, flujo principal y postcondiciones.
2. Describe alternativas y errores; indica autorización y reglas de negocio.
3. Deriva Given/When/Then de resultados observables, vinculados a CU y RF.
4. Añade UML solo si aclara relaciones o flujos; los diagramas no sustituyen criterios.
   Cuando corresponda, carga `seas-plantuml` para generar `.puml` y PNG/SVG o reconstruir una fuente visual con dudas explícitas.

## Salidas y terminación

- Casos de uso y `.feature` de aceptación donde exista infraestructura Gherkin.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
