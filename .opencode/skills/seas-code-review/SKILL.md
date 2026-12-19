---
name: seas-code-review
description: Revisar un incremento independientemente de su autor.
---

# seas-code-review

## Cuándo usarla

Revisar un incremento independientemente de su autor.

## Entradas

- Diff, rama destino, requisitos y evidencia; plantilla review.

## Procedimiento

1. Inspecciona contexto y contratos, no solo líneas cambiadas.
2. Busca fallos, regresiones, duplicación, acoplamiento y pruebas insuficientes.
3. Cada hallazgo lleva severidad critical/high/medium/low, archivo/línea, impacto y corrección comprobable.
4. Bloquea critical/high no resueltos; documenta aceptación de riesgo para excepciones.
5. Revisor devuelve findings sin editar; el coordinador persiste el informe.

## Salidas y terminación

- Revisión independiente con decisión pass/fail/blocked y alcance explícito.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
