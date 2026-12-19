---
name: seas-gitlab-merge-request
description: Preparar y registrar merge requests por Git o API para aprobación
  humana, sin aprobar ni fusionar.
---

# seas-gitlab-merge-request

## Cuándo usarla

Preparar y registrar solicitudes de fusión para aprobación humana. Abrir un MR no es aprobarlo, fusionarlo ni completar una tarea de desarrollo.

## Entradas

- Origen/destino, título, descripción, remoto y mecanismo autorizado. Para forks: proyecto y remoto upstream. Para API: SHA source local ya publicado y `GITLAB_TOKEN` o `GITLAB_ACCESS_TOKEN` de entorno con permisos API de lectura y creación.

## Procedimiento

1. Lee `references/options.md` y usa `scripts/gitlab_mr.py`; sin `--execute` imprime una propuesta local sin red en ambos transportes.
2. Obtén rama y remoto del proyecto o argumentos, sin sustituir ramas solicitadas. Selecciona explícitamente `--transport push` (default) para publicar commits o `--transport api` para un SHA ya publicado, incluido `develop` → `master`. No hay fallback automático. La protección local evita push, no apertura API sobre un SHA publicado. Push exige checkout limpio/source actual; API permite cambios locales y otra rama actual porque no los incorpora al MR.
3. Inspecciona commits y diff contra el destino. El script muestra SHA, número de commits, archivos y estadísticas; al ejecutar obtiene el destino remoto con fetch sin pull ni merge y rechaza ramas sin commits o cambios integrables. Una propuesta solo usa referencias locales, que pueden estar desactualizadas, o declara comparación not_run si faltan; no consulta la red.
4. Genera título/descripción a partir del alcance, trazabilidad disponible y resultados reales. Gates de build/tests/review/seguridad/CI pendientes o fallidos no impiden por sí solos abrir el MR: se documentan para el humano. Definition of Done se mantiene para integrar/cerrar, no para enviar la solicitud. No marques tareas done por abrir el MR ni inventes resultados.
5. Soporta create, target, target_project, title, description, draft, milestone, label/unlabel, assign/unassign, remove_source_branch y squash. No soporta auto_merge ni merge_when_pipeline_succeeds: crear MR no autoriza fusionar ni programar fusión. Eliminar la rama y squash requieren petición o política explícita, no se activan por defecto.
6. Push transforma saltos de descripción en secuencias literales \n y usa argv sin shell; API conserva saltos reales en JSON. Usa `--execute` solo ante solicitud explícita de crear/enviar/registrar el MR (también en lenguaje natural), no ante preparación. API soporta título/descripción, draft, target_project, remove_source_branch y squash; milestone/label/unlabel/assign/unassign solo se implementan en push y API los rechaza, sin descartarlos silenciosamente.
7. En forks, indica --target-remote con --target-project. API comprueba identidad de proyectos y misma instancia; push exige esa confirmación mediante web/API autorizada antes de ejecutar.
8. Para un SHA ya publicado usa explícitamente `--transport api --execute` o web autorizada; no crees commits vacíos. API busca MR abiertos de todos los autores con paginación, verifica/reutiliza el coincidente sin cambiar metadatos y bloquea coincidencias múltiples. Ante error/timeout de POST reconcilia solo por lectura, nunca repite ciegamente la creación. Sin autenticación/mecanismo autorizado informa blocked.
9. No inventes reviewer push-option; revisores se asignan mediante web/API autorizada. No uses el CLI de GitLab (glab) en ninguna etapa, tampoco como fallback.
10. API usa autenticación de entorno solo contra HTTPS del remoto configurado, TLS y sin redirecciones. Verifica mediante GET IID/URL/proyectos/ramas/estado opened/SHA y vuelve a comprobar la fuente antes de emitir `MR_REGISTERED`. Persiste URL/SHA/evidencia sin secretos. Un push o POST sin verificación suficiente conserva `MR_PENDING_VERIFICATION`. CI no consultado permanece not_run; aprobación/fusión son humanas.
11. Si se prepara un mensaje de squash/merge, carga `seas-conventional-commits` y redacta su texto completo a partir del diff contra destino. El título y la descripción del MR no sustituyen ese mensaje. El script no configura mensajes de commit: entrega el texto para web/API autorizada e informa aplicación pendiente hasta verificarla. Esto no permite crear commits, activar squash sin petición ni fusionar desde esta skill.

## Salidas y terminación

- Propuesta, publicación pendiente de verificación o `MR_REGISTERED` con URL/proyectos/ramas/SHA verificados. La skill termina al registrar el MR, no al aprobarlo o fusionarlo; no altera controles de terminación.

## Restricciones

Respeta el alcance y permisos del agente. Nunca uses glab, force push, commits vacíos, commits automáticos, aprobación, merge, auto-merge, `git flow feature finish` ni bypass de CI. No solicites ni muestres credenciales; usa la autenticación ya configurada y no imprimas URLs de remoto que puedan contener secretos. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
