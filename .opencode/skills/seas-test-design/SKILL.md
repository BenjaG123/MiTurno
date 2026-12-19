---
name: seas-test-design
description: Diseñar pruebas de requisitos, integración, aceptación y regresión.
---

# seas-test-design

## Cuándo usarla

Diseñar pruebas de requisitos, integración, aceptación y regresión.

## Entradas

- AC/RNF, alcance, comandos y entornos de prueba.

## Procedimiento

1. Mapea cada criterio a casos normales, límites y errores; prioriza riesgo.
2. Elige nivel unitario, integración, contrato o E2E según el defecto detectable.
3. Controla datos, reloj, aleatoriedad y dependencias; conserva semillas si se usan.
4. Ejecuta y registra timestamp, SHA y huella de cambios, comando, salida y criterio cubierto.
5. Si una herramienta falta, registra not_run y razón; nunca lo conviertas en passed.

## Salidas y terminación

- Plan `.seas/test/`, pruebas ejecutables y evidencia `.seas/evidence/`.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
