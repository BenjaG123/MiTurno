---
name: seas-quality-scenarios
description: Especificar atributos de calidad con escenarios medibles.
---

# seas-quality-scenarios

## Cuándo usarla

Especificar atributos de calidad con escenarios medibles.

## Entradas

- RNF, contexto, carga y entorno confirmados; plantilla quality-scenario.

## Procedimiento

1. Selecciona atributos necesarios: mantenibilidad, seguridad, rendimiento, disponibilidad, interoperabilidad u otros confirmados.
2. Registra fuente, estímulo, entorno, artefacto, respuesta y medida; no inventes umbrales.
3. Define método de comprobación y evidencia esperada para cada RNF.
4. Separa objetivos acordados de valores propuestos y tareas necesarias para medirlos.

## Salidas y terminación

- Escenarios en `.seas/design/quality.md`, cada uno con RNF y verificación.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
