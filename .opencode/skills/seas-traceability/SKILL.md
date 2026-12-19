---
name: seas-traceability
description: Mantener enlaces entre necesidades, requisitos, tareas, pruebas e integración.
---

# seas-traceability

## Cuándo usarla

Mantener enlaces entre necesidades, requisitos, tareas, pruebas e integración.

## Entradas

- IDs existentes; plantilla `.seas/templates/traceability.csv`.

## Procedimiento

1. Mantén N → RF/RNF → F → CU → T → AC → test → evidencia → MR/SHA.
2. Incluye RNF transversales aunque no correspondan a un único CU.
3. Detecta requisitos sin tarea, tareas sin requisito, criterios sin prueba y evidencia obsoleta.
4. Usa rutas/IDs exactos, nunca enlaces supuestos; actualiza tras cambios de alcance.

## Salidas y terminación

- Matriz `.seas/requirements/traceability.csv` y lista de cobertura pendiente.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
