---
name: seas-repository-discovery
description: Inspeccionar un repositorio nuevo o existente antes de planificar cambios.
---

# seas-repository-discovery

## Cuándo usarla

Inspeccionar un repositorio nuevo o existente antes de planificar cambios.

## Entradas

- Ruta raíz y alcance; acceso de lectura a manifiestos y documentación.

## Procedimiento

1. Localiza módulos, manifiestos, lockfiles, scripts, pruebas, CI e instrucciones existentes con rg/glob/read.
2. Relaciona entradas y límites del sistema, dependencias externas y convenciones de configuración.
3. Enumera comandos declarados con archivo y línea; indica cuáles se ejecutaron y cuáles solo se identificaron.
4. Clasifica lagunas y deuda que afectan al incremento, sin cambiar el stack.

## Salidas y terminación

- Mapa en `.seas/discovery/repository.md`, comandos comprobables y lista de incertidumbres.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
