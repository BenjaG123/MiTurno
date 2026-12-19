---
name: seas-quality-gates
description: Comprobar preparación y terminación antes de revisión o integración.
---

# seas-quality-gates

## Cuándo usarla

Comprobar preparación y terminación antes de revisión o integración.

## Entradas

- Tarea, proyecto, evidencia y `.seas/rules/definition-of-done.md`.

## Procedimiento

1. Comprueba criterios trazados, build y pruebas relevantes sin fallos.
2. Verifica revisión independiente, seguridad según alcance y hallazgos critical/high resueltos.
3. Comprueba actualización de documentación y ausencia de evidencia obsoleta.
4. Si integration_required=true, exige MR observado, pipeline requerido aprobado y SHA integrado.
5. Evalúa cada gate como pass/fail/not_run/not_applicable con razón. not_run no satisface gates requeridos.

## Salidas y terminación

- Decisión justificada; únicamente todos los gates requeridos pass permiten done.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
