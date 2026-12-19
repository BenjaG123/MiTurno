---
name: seas-release-management
description: Preparar versiones, artefactos y operaciones de entrega controladas.
---

# seas-release-management

## Cuándo usarla

Preparar versiones, artefactos y operaciones de entrega controladas.

## Entradas

- Incremento integrado, política de versión e infraestructura confirmada.

## Procedimiento

1. Verifica SHA integrado y gates; deriva changelog de cambios reales.
2. Prepara versión, artefactos, despliegue, comprobación de salud y recuperación según stack.
3. Usa jobs manuales/protegidos si el proyecto exige control de producción.
4. Tag, publicación o despliegue solo dentro de autorización explícita; registrar entorno y resultado observado.
5. Sin entorno disponible, entrega plan y configuración con estado not_run.
6. Si se propone o crea un commit de versión, carga `seas-conventional-commits` y redacta el mensaje completo según el diff real. Tag, notas de entrega y commit son artefactos distintos; no inventes commits para publicar una versión ni los ejecutes sin autorización.

## Salidas y terminación

- Notas, artefactos o plan ejecutable de entrega y recuperación con estado real.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
