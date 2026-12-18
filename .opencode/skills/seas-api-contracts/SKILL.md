---
name: seas-api-contracts
description: Crear o revisar contratos entre componentes y consumidores.
---

# seas-api-contracts

## Cuándo usarla

Crear o revisar contratos entre componentes y consumidores.

## Entradas

- Casos de uso, contratos existentes y consumidores afectados.

## Procedimiento

1. Define operaciones, entradas, salidas, validaciones, códigos de error, autenticación y autorización.
2. Usa OpenAPI/JSON Schema u otro formato ya adoptado; respeta versiones y compatibilidad.
3. Identifica cambios incompatibles y procedimiento de transición.
4. Añade pruebas de contrato y ejemplos sanitizados; consumidor y proveedor deben coincidir.

## Salidas y terminación

- Contrato versionado y evidencia de compatibilidad o cambio autorizado.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
