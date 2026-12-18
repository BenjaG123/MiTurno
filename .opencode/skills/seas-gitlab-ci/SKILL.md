---
name: seas-gitlab-ci
description: Crear, adaptar y validar pipelines GitLab CI para el stack real del proyecto.
---

# seas-gitlab-ci

## Cuándo usarla

Crear, adaptar y validar pipelines GitLab CI para el stack real del proyecto.

## Entradas

- Manifiestos, lockfiles, comandos, runner, política y workflow `.seas/workflows/gitlab-ci.md`.

## Procedimiento

1. Identifica build, test, lint, reportes y empaquetado reales; acuerda etapas requeridas.
2. Adapta templates/maven-angular.yml o templates/python.yml según módulos reales; no copies jobs incompatibles.
3. Configura workflow/rules para MR, ramas y tags; evita duplicados de push cuando existe MR abierto.
4. Usa lockfiles, caché por contenido, artefactos con retención y reportes JUnit donde realmente se generen.
5. Variables sensibles se configuran en GitLab y jobs de publicación/deploy se restringen a ramas/entornos adecuados.
6. Valida YAML localmente; luego scripts/ci_lint.py con proyecto real. CI Lint no ejecuta jobs.
   Si el proyecto usa PlantUML, adapta la plantilla opcional `../seas-plantuml/templates/gitlab-ci.yml`; confirma rutas, stage, runner y dependencias antes de incluirla.
7. Registra escenarios MR/push/tag, limitaciones de simulación y estado observado del pipeline.
8. No habilites allow_failure para gates requeridos ni ci.skip para ocultar fallos.

## Salidas y terminación

- `.gitlab-ci.yml`, documentación de variables/runners y evidencia local/CI Lint/pipeline distinguida.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
