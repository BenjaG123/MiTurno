# Niveles de validación de CI

1. Parseo YAML: comprueba sintaxis; no resuelve `include`, reglas ni versiones de GitLab.
2. CI Lint del proyecto: comprueba configuración en contexto y puede simular creación.
3. Pipeline ejecutado: evidencia real de jobs, artefactos y runner.

No sustituya un nivel por otro. En CI Lint `--dry-run` simula creación; no es un ensayo de comandos ni prueba de todos los eventos MR/tag.
Un `include:local` usa el contenido del repositorio remoto/ref. Si está modificado solo localmente, valide con una ref publicada adecuada o contenido combinado revisado.
Pruebe los escenarios MR/push/tag en el destino. Pipeline omitido por rules no equivale a pipeline aprobado.
El script evita redirecciones con token y persiste un resumen; revise los mensajes del servidor porque podrían citar YAML con datos sensibles.

```bash
python3 .opencode/skills/seas-gitlab-ci/scripts/ci_lint.py \
  --url https://gitlab.com --project grupo/proyecto \
  --file .gitlab-ci.yml --ref develop --dry-run \
  --output .seas/evidence/ci-lint.json
```

`GITLAB_TOKEN` debe existir en el entorno y tener permisos suficientes para el proyecto/API. No escriba el token en el repositorio.
Las plantillas no son pipelines universales. `npm run lint` y `npm run test:ci` deben existir; Angular no los configura necesariamente por defecto.
Node/Java/Python e imágenes deben coincidir con las versiones efectivas del proyecto y runner. Una familia de imagen no fija un digest reproducible.
Los reportes Failsafe aparecen solo si el proyecto realmente ejecuta pruebas de integración. No declare que fueron ejecutadas si faltan.
