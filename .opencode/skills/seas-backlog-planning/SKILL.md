---
name: seas-backlog-planning
description: Crear, descomponer y priorizar tareas a partir de requisitos.
---

# seas-backlog-planning

## Cuándo usarla

Crear, descomponer y priorizar tareas a partir de requisitos.

## Entradas

- Requisitos confirmados, capacidad y `.seas/templates/task.json`.

## Procedimiento

1. Crea tareas verticales implementables, con requisitos, aceptación, dependencias, alcance de archivos, owner y risk_tags de seguridad.
2. Asigna business_value, urgency y risk_reduction de 1 a 5; size de 1,2,3,5,8.
3. Calcula score=(business_value+urgency+risk_reduction)/size. Registra justificación; es heurística de SEAS, no medición objetiva.
4. Resuelve dependencias primero. Prioridad P0 para bloqueos/críticos confirmados; P1/P2/P3 con razones explícitas.
5. Ordena elegibles por prioridad, score descendente e ID; respeta capacidad y evita una tarea gigante.
6. Solo pasa a ready si satisface `.seas/rules/definition-of-ready.md`; ejecuta check_state.py y select_iteration.py.

## Salidas y terminación

- `.seas/state/backlog.json` válido y explicación de prioridad, dependencias y exclusiones.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
