---
name: seas-risk-tracking
description: Registrar riesgos, supuestos y decisiones que afectan a la ejecución.
---

# seas-risk-tracking

## Cuándo usarla

Registrar riesgos, supuestos y decisiones que afectan a la ejecución.

## Entradas

- Observación, fuente, alcance y responsable.

## Procedimiento

1. Clasifica risk/assumption/decision; incluye ID, fuente, impacto, probabilidad y estado.
2. Asigna owner, mitigación y criterio de validación; no des por confirmado un supuesto.
3. Escala únicamente incertidumbres que cambian el resultado; continúa tareas independientes.
4. Revisa al cierre de iteración y registra decisiones del usuario con fecha.

## Salidas y terminación

- `.seas/state/risks.md` actualizado y bloqueos concretos.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
