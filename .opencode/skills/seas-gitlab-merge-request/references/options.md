# Opciones operativas del MR

Fuente: https://docs.gitlab.com/topics/git/commit/#push-options

## Solicitud para aprobación humana

El script registra un MR, no lo aprueba ni fusiona. Build/tests/review/seguridad/CI pendientes o fallidos se documentan y no impiden por sí solos la apertura. Definition of Done permanece intacta para integrar/cerrar la tarea.

- `--transport push` (default): publica commits con push options; checkout limpio, source actual y no protegida localmente (`main`, `master`, `develop` por defecto).
- `--transport api`: abre/localiza/verifica MR para un SHA source local ya publicado, incluida `develop` → `master`, sin push. Permite cambios locales/otra rama actual, excluidos del MR. Exige identidad de proyectos/ramas y diff integrable.
- Sin `--execute`: propuesta local sin HTTP, ls-remote, fetch, push ni lectura de credenciales. Con `--execute`: envío solicitado explícitamente, nunca fusión. No hay fallback automático.

## Contrato API

Fuente: https://docs.gitlab.com/api/merge_requests/

Autenticación: `GITLAB_TOKEN` o, si no está disponible, `GITLAB_ACCESS_TOKEN`, aprovisionada en el entorno; token personal/de proyecto con permisos API adecuados (`api` para crear). No admite secretos por argumento ni solicita su valor. Autenticación SSH de Git no sustituye REST.

Deriva HTTPS/API v4 y proyecto del remoto configurado HTTPS o SSH; conserva puertos HTTPS, no puertos SSH. No admite HTTP sin TLS, redirecciones ni URLs API arbitrarias. Instancias bajo subruta e IPv6 no están soportadas. Errores sanitizados, sin cuerpos/headers/credenciales. Timeout por petición: 30 segundos.

Operaciones: GET proyectos/ramas; fetch del destino; GET MR abiertos `scope=all` paginado (100 por página, hasta 100 páginas; bloquea al exceder); POST `/projects/:source_id/merge_requests` con `target_project_id`; GET `/projects/:target_id/merge_requests/:iid` y nueva comprobación de SHA source. Forks exigen `--target-project`/`--target-remote` coincidentes en la misma instancia.

Payload: source_branch, target_branch, title, description (saltos reales), target_project_id. `--draft` prefija `Draft: `; remove_source_branch y squash solo se envían al solicitarlos. Milestone/label/unlabel/assign/unassign solo se implementan por push; API los rechaza explícitamente. No se llaman endpoints de aprobación, merge ni pipelines.

Idempotencia: busca un MR abierto coincidente antes de crear; varios coincidentes bloquean. Un MR existente se registra sin cambiar metadatos (`existing_unchanged`). Ante error/timeout de POST consulta de nuevo, nunca repite POST; si no se confirma, mantiene `MR_PENDING_VERIFICATION`, salida 2, y exige consultar GitLab antes de repetir. SHA discrepante impide declarar registro verificado aunque el MR pudiera existir.

Salida API: JSON `status=MR_REGISTERED`, `action=created|existing|reconciled`, IID/URL/proyectos/ramas/SHA, `approval=human_required`, `integration=not_run`, `ci=not_run`. POST sin verificación no demuestra registro. No observar CI no equivale a pipeline aprobado.

Ejemplo (propuesta; añadir `--execute` para registrar):

```bash
python3 .opencode/skills/seas-gitlab-merge-request/scripts/gitlab_mr.py \
  --transport api --source develop --target master \
  --title 'Integrar develop en master' \
  --description-file .seas/evidence/mr-develop-master-description.md
```

## Opciones por push

| Parámetro del script | GitLab push option | Observación |
| --- | --- | --- |
| Siempre | merge_request.create | Crear MR si hay actualización de rama |
| --target | merge_request.target | Rama destino |
| --target-project | merge_request.target_project | Proyecto upstream; validar destino en ese proyecto |
| --target-remote | No genera push option | Remoto Git configurado del upstream; obligatorio con --target-project al ejecutar |
| --title | merge_request.title | Título preciso |
| --description-file | merge_request.description | Archivo UTF-8; saltos transformados a secuencias literales \n |
| --draft | merge_request.draft | Marcar borrador |
| --milestone | merge_request.milestone | Hito existente |
| --label (repetible) | merge_request.label | Puede crear etiquetas inexistentes |
| --unlabel (repetible) | merge_request.unlabel | Retirar etiqueta |
| --assign (repetible) | merge_request.assign | Username o ID; no adivinar identidad |
| --unassign (repetible) | merge_request.unassign | Retirar asignado |
| --remove-source-branch | merge_request.remove_source_branch | Elimina rama remota tras fusionar |
| --squash | merge_request.squash | Comprobar soporte del GitLab destino |

`merge_request.auto_merge` y la opción deprecada `merge_request.merge_when_pipeline_succeeds` quedan fuera de esta skill. `--auto-merge` se rechaza: la skill solo prepara/publica, nunca fusiona ni programa fusión.
Asignar usuario y asignar revisor son acciones distintas: no hay `merge_request.reviewer` en esta tabla oficial.
Git >=2.18; el servidor/remoto debe soportar push options. El script usa argv y no evalúa el título/descripción como shell.
La documentación actual indica que GitLab convierte secuencias literales \n de descripción en saltos. Verifique soporte en versiones antiguas.
Push no consulta APIs para detectar duplicados, asignados inexistentes ni aprobaciones. API sí busca MR coincidentes, pero no comprueba ni cambia aprobaciones.
En forks, confirmar mediante GitLab web/API que target-remote corresponde a target-project antes de ejecutar. El script obtiene target desde ese remoto configurado para comparar con el upstream, no con origin.
El nombre `integrador` de los ejemplos es un username ilustrativo: reemplazar por identidad comprobada.

Ejemplo desde la raíz del repositorio:

```bash
python3 .opencode/skills/seas-gitlab-merge-request/scripts/gitlab_mr.py \
  --source feature/login --target develop \
  --title 'Feature: user login' \
  --description-file .seas/evidence/T-001-mr.md \
  --label feature --assign integrador \
  --remove-source-branch --draft
```

Añadir `--execute` realiza el push tras verificar el destino remoto, commits y diff. No llama `git flow feature finish`, no crea commits y no fusiona ni programa fusión. La eliminación de la rama fuente y squash son opt-in según petición o política explícita.
En Git Flow, `git flow feature publish login` publica la rama inicialmente; después puede usarse `git push` para actualizaciones/opciones MR.
Si publish ya envió todos los commits, use explícitamente `--transport api --execute` o GitLab web autorizada; push se detiene cuando el SHA ya está publicado. Está prohibido glab, incluso como fallback. Sin autenticación/mecanismo autorizado, informar blocked; nunca crear commits vacíos.
Conservar evidencia local antes de publicar. Push exige checkout limpio; API no incorpora esos archivos al MR remoto.

## Comprobaciones y evidencia

- La propuesta no consulta la red ni hace push. Si hay una referencia local del destino, muestra comparación `local_unverified`; si falta, declara `not_run`. Esas referencias pueden estar desactualizadas.
- `--execute` obtiene `refs/heads/<target>` con `git fetch --no-tags --no-recurse-submodules`, sin pull ni merge. Fetch actualiza objetos y FETCH_HEAD, no la rama de trabajo. Si falla, no publica.
- La comparación usa SHA concretos: commits destino..source y diff destino...source. Se rechazan cero commits, diff vacío o historial sin base común. El resumen incluye source_sha, target_sha, commit_count, name_status y diff_stat.
- El push exitoso mantiene `MR_PENDING_VERIFICATION`. Confirmar URL, proyecto, ramas y SHA fuente mediante web/API; no confundir publicación, existencia del MR y pipeline aprobado.
- Push no llama APIs ni requiere tokens REST; API necesita autorización y autenticación del entorno. No guardar ni mostrar credenciales.
