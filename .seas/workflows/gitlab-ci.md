# Workflow: GitLab CI

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-gitlab-ci`
- `seas-quality-gates`

## Secuencia

1. Inspecciona configuración actual, manifiestos, comandos y runner antes de editar.
2. Delega adaptación a seas-devops con restricciones de variables, stages y artefactos.
3. Valida YAML localmente y CI Lint con contexto real si hay acceso; guarda resultados.
4. Delega revisión del diff a seas-code-reviewer y vuelve a validar cambios.
5. Entrega configuración lista para revisión; ejecución/publicación del pipeline solo según alcance.

## Salidas

- Pipeline adaptado, variables/runners documentados y evidencia diferenciada.

## Fallos y recuperación

Conserva evidencia parcial, registra `blocked` y la causa si falta una entrada o gate. Nunca omitas una etapa requerida para simular terminación. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
