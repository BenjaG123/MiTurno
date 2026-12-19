---
name: seas-context-handoff
description: Delegar una tarea o retomar trabajo sin depender de memoria implícita.
---

# seas-context-handoff

## Cuándo usarla

Delegar una tarea o retomar trabajo sin depender de memoria implícita.

## Entradas

- Tarea, archivos de entrada, SHA y permisos; plantilla handoff.

## Procedimiento

1. Envía IDs y objetivo completo: cada subagente recibe contexto nuevo.
2. Indica alcance de lectura/escritura, restricciones, contratos y comandos de comprobación.
3. Exige resultados con estado, archivos, pruebas, hallazgos y evidencia.
4. Persiste `.seas/state/checkpoint.md` antes de parar: siguiente acción, SHA, pendientes y evidencias.
5. Al retomar verifica diferencias del repo y evidencia obsoleta; no repitas automáticamente mutaciones externas.

## Salidas y terminación

- Contrato explícito de delegación y checkpoint suficiente para continuar.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
