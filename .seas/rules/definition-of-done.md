# Definition of Done

- Criterios de aceptación y RNF afectados tienen evidencia vigente y satisfactoria.
- Build y pruebas requeridas pasan; lint según política del proyecto.
- Revisión independiente completada; critical/high resueltos. Seguridad según superficie afectada.
- Documentación y trazabilidad actualizadas.
- Cambios preparados o integrados según `quality.integration_required`.
- Si se exige integración: MR observado y fusionado, pipeline requerido aprobado, SHA integrado registrado.

Cada gate tiene status pass/fail/not_run/not_applicable, razón y evidencia. Un gate requerido exige pass.
No cambies integration_required durante la iteración para cerrar tareas. Una excepción exige decisión explícita registrada.
Una tarea review con código probado y MR abierto sigue pendiente de integración.
