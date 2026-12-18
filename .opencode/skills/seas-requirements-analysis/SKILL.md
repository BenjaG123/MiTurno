---
name: seas-requirements-analysis
description: Convertir una especificación o necesidad en requisitos claros y verificables.
---

# seas-requirements-analysis

## Cuándo usarla

Convertir una especificación o necesidad en requisitos claros y verificables.

## Entradas

- Fuente del usuario y alcance; plantilla `.seas/templates/requirement.md`.

## Procedimiento

1. Registra fuentes y necesidades N-xxx; identifica actores y límites.
2. Asigna RF-xxx/RNF-xxx únicos; una obligación por requisito, con condiciones y resultado observable.
3. Distingue CONFIRMED, ASSUMED y OPEN; no trates un supuesto como aprobación.
4. Relaciona funcionalidades F-xxx y casos de uso CU-xxx; genera criterios AC-xxx.
5. Revisa consistencia, verificabilidad, viabilidad y dudas que bloquean diseño.

## Salidas y terminación

- Catálogo en `.seas/requirements/`, glosario y criterios; cada requisito conserva su fuente.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
