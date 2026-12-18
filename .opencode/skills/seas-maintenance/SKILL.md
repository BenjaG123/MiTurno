---
name: seas-maintenance
description: Diagnosticar y reparar defectos o deuda técnica con prevención de regresiones.
---

# seas-maintenance

## Cuándo usarla

Diagnosticar y reparar defectos o deuda técnica con prevención de regresiones.

## Entradas

- Reporte, versión afectada, logs sanitizados y workflow maintenance.

## Procedimiento

1. Reproduce o documenta condiciones faltantes; separa síntomas de causa raíz.
2. Evalúa impacto en requisitos, dependencias, datos y compatibilidad.
3. Crea tarea trazable y prueba que falle ante el defecto cuando resulte viable.
4. Implementa reparación mínima, ejecuta regresión y compara evidencia antes/después.
5. Registra aprendizaje validado con fuente y límites; no conviertas hipótesis en reglas permanentes.
6. Para proponer o crear un commit de reparación, hotfix o revert, carga `seas-conventional-commits` y redacta el mensaje completo a partir del cambio real; la redacción no autoriza ejecutar ni reescribir historial.

## Salidas y terminación

- Reparación verificable, tarea/MR, prueba de regresión y aprendizaje.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
