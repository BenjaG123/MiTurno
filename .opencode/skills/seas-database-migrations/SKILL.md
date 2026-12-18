---
name: seas-database-migrations
description: Diseñar cambios de persistencia y migraciones sin pérdida de datos.
---

# seas-database-migrations

## Cuándo usarla

Diseñar cambios de persistencia y migraciones sin pérdida de datos.

## Entradas

- Esquema actual, consultas, volumen estimado y política de migración.

## Procedimiento

1. Identifica restricciones, índices, cardinalidades y compatibilidad durante transición.
2. Crea migración versionada con la herramienta existente, sin editar migraciones aplicadas.
3. Prueba en base desechable desde esquema vacío y anterior; evita acceso a datos productivos.
4. Describe respaldo, bloqueo, rollback o reparación hacia adelante y sus límites.

## Salidas y terminación

- Migración, pruebas y guía de recuperación sin instrucciones ficticias.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
