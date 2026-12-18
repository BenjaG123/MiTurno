---
name: seas-conventional-commits
description: Redactar y comprobar mensajes completos de commit con Conventional Commits para cualquier agente o flujo, sin ampliar permisos.
---

# seas-conventional-commits

## Cuándo usarla

Antes de proponer, crear o modificar un mensaje de commit desde cualquier agente o skill. Incluye commits de implementación, documentación, pruebas, mantenimiento y versión, así como squash, merge, revert y amend cuando se controle su mensaje.

## Entradas

- Alcance autorizado, operación solicitada, diff real y política del proyecto.
- Referencias de tareas/incidencias y resultados de verificación únicamente si existen y se han comprobado.

## Procedimiento

1. Comprueba permisos y alcance antes de actuar. Si solo se solicita el mensaje, no hagas staging ni ejecutes el commit. Un agente de solo lectura puede redactar con la evidencia disponible, pero no escribir archivos ni usar shell si lo tiene denegado.
2. Inspecciona estado, archivos y diff completo. Para ejecutar un commit normal, revisa el diff staged exacto, incluidos cambios ajenos ya preparados; no los incluyas sin autorización. Para una propuesta sobre cambios no preparados, identifica los archivos y declara que aún no corresponde al índice. Si falta el diff necesario, devuelve `blocked` sin inventar el mensaje.
3. Para squash o merge, inspecciona el conjunto de cambios respecto del destino y redacta un mensaje que represente el resultado completo, no solo el último commit. Para revert, amend o cherry-pick, comprueba el commit afectado y el cambio resultante. Si se conserva un mensaje existente, verifica que ya cumple esta política; cambiarlo requiere autorización para la operación. No reescribas historial por detectar mensajes antiguos no conformes.
4. Elige el tipo por la intención real: `feat` para funcionalidad, `fix` para corrección; usa `docs`, `test`, `refactor`, `perf`, `style`, `build`, `ci`, `chore` o `revert` cuando corresponda. No clasifiques toda integración como `feat` ni toda reparación como `chore`. El alcance entre paréntesis es opcional y debe nombrar un componente real. Si hay cambios independientes, propón su separación sin alterar el índice ni el alcance autorizado.
5. Redacta tú mismo el mensaje completo listo para usar. No delegues la redacción al usuario ni entregues únicamente una plantilla, un título o un comando con texto pendiente. Sigue el formato de abajo; usa el idioma confirmado del proyecto y, si no existe, el de la solicitud.
6. Comprueba que cada afirmación corresponde al diff o a evidencia observada. No inventes tareas, incidencias, autores, revisores ni pruebas aprobadas. Omite referencias inexistentes; no añadas `Closes` si no se ha verificado que procede cerrar la incidencia. No incluyas secretos.
7. Si la ejecución está autorizada por separado y el flujo la permite, utiliza exactamente el mensaje redactado, con saltos reales y sin interpolación de shell. Revalida el diff si cambió desde la redacción. Comprueba después el SHA, el mensaje completo guardado y los archivos incluidos; un código de salida fallido no es un commit creado.

## Formato y política SEAS

Base: [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/).

```text
<tipo>(<alcance opcional>)!: <descripción>

<cuerpo que explica qué cambia y por qué>

<pies únicamente cuando correspondan>
```

- Los marcadores de esta plantilla nunca se entregan como mensaje final. Elimina paréntesis y `!` si no corresponden.
- Tipo en minúsculas; descripción concreta y no vacía después de `: `.
- Conventional Commits permite omitir el cuerpo; **SEAS exige un cuerpo explicativo** para cumplir la entrega de un mensaje completo. Sepáralo de la cabecera mediante una línea en blanco.
- Los pies son opcionales y se separan mediante una línea en blanco. Usa, por ejemplo, `Refs: T-123` solo cuando esa referencia exista y corresponda al cambio.
- Para cambios incompatibles, usa `!` antes de los dos puntos o un pie `BREAKING CHANGE:` (o ambos), conforme a la especificación. Explica la incompatibilidad y la migración requerida en el cuerpo o en ese pie; no inventes rupturas de compatibilidad.
- No impongas límites de longitud, tipos adicionales ni reglas de idioma que no estén confirmados por el proyecto o por esta política.

Ejemplo ilustrativo, no mensaje para reutilizar sin revisar el diff:

```text
fix(parser): conserva los espacios dentro de valores entrecomillados

Ajusta la separación de campos para evitar que los espacios internos
se interpreten como delimitadores y alteren el valor original.
```

## Salidas y terminación

- Mensaje completo en un bloque de texto, listo para usar y sin placeholders; alcance de archivos/diff identificado fuera del mensaje.
- Estado de ejecución separado: propuesto/no ejecutado, creado con SHA y verificación, o `blocked` con causa. Redactar no equivale a ejecutar.
- Si el mecanismo de MR no permite configurar el mensaje de squash/merge, entrega el texto completo para web/API autorizada y declara su aplicación pendiente. No afirmes que se guardó ni actives squash o merge solo para aplicarlo.

## Restricciones

Esta skill no concede autorización para staging, commit, amend, revert, cherry-pick, rebase, push, merge, auto-merge ni despliegue. Conserva las prohibiciones del flujo consumidor, incluidos commits automáticos o vacíos en la skill de MR. No uses mensajes automáticos de Git, `--no-edit` o reutilización de mensajes sin comprobar el texto completo contra esta política; si hace falta cambiar un mensaje y no hay autorización, entrega la propuesta y el bloqueo. No instales hooks ni cambies configuración Git para imponer la política sin autorización específica. No declares cumplimiento de mensajes que no hayas podido observar.
