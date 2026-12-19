---
name: seas-security-assessment
description: Evaluar seguridad de un cambio y amenazas relevantes.
---

# seas-security-assessment

## Cuándo usarla

Evaluar seguridad de un cambio y amenazas relevantes.

## Entradas

- Flujos de datos, roles, superficie modificada y política.

## Procedimiento

1. Identifica activos y límites de confianza; revisa controles por actor.
2. Comprueba autorización a nivel de objeto, entrada/salida, secretos, dependencias y configuración.
3. Propón escáneres existentes y pruebas de abuso seguras en entorno de prueba; el revisor no los ejecuta.
4. Clasifica evidencia y mitigaciones; no declares seguridad completa por una herramienta.

## Salidas y terminación

- Informe con amenazas, hallazgos confirmados/hipótesis y riesgos residuales.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
