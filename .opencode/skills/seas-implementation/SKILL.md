---
name: seas-implementation
description: Implementar una tarea de software delimitada con comprobación local.
---

# seas-implementation

## Cuándo usarla

Implementar una tarea de software delimitada con comprobación local.

## Entradas

- Tarea ready, criterios, diseño, rama y alcance de escritura.

## Procedimiento

1. Inspecciona código y pruebas antes de editar; anota baseline y cambios ajenos.
2. Implementa un incremento mínimo con configuración y manejo de errores coherentes.
3. Añade pruebas necesarias por comportamiento/riesgo; no snapshots triviales que reflejen la implementación.
4. Ejecuta build, lint y pruebas aplicables. No silencies fallos ni reduzcas controles para pasar.
5. Comprueba diff y devuelve evidencia al PM; no publica ni fusiona desde un subagente.
6. Si el alcance incluye preparar o crear un commit, carga `seas-conventional-commits` y redacta el mensaje completo sobre el diff revisado. Ejecuta solo si está autorizado; implementar no autoriza por sí mismo hacer commit.

## Salidas y terminación

- Cambio revisable, pruebas pertinentes y comandos/códigos de salida.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
