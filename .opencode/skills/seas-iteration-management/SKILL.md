---
name: seas-iteration-management
description: Planificar, ejecutar, cerrar o retomar una iteración del proyecto.
---

# seas-iteration-management

## Cuándo usarla

Planificar, ejecutar, cerrar o retomar una iteración del proyecto.

## Entradas

- Backlog válido, presupuesto, workflow `.seas/workflows/iteration.md`.

## Procedimiento

1. Lee backlog y checkpoint actual; verifica SHA y tareas ya completadas antes de retomar.
2. Selecciona tareas ready con dependencias done hasta completar capacidad; limita WIP a 1 en el mismo checkout.
3. Registra objetivo y selección en `.seas/iterations/I-xxx.md` usando su plantilla.
4. Delega implementación, pruebas y revisión; aplica gates y máximo de ciclos de corrección.
5. Actualiza estado y evidencia solo después de inspeccionar resultados; persiste checkpoint por tarea.
6. Cierra con completadas, review, bloqueadas, deuda y siguiente incremento. No cierre equivale a no completado.

## Salidas y terminación

- Incremento comprobable, estado consistente, informe de iteración y checkpoint reanudable.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
