# Checkpoint — skill PlantUML

Fecha: 2026-10-20 UTC. Base: `1b3f897b4ed402edc253375bccf2aed2441be20a`, rama `develop`.
Checkout inicialmente limpio. Petición: skill de información/imagen → PlantUML y
PNG/SVG, con todas las integraciones propuestas. No se solicitó publicar ni fusionar.

## Cambios

- `.opencode/skills/seas-plantuml/`: SKILL, guía, ejemplo, script local y plantilla CI.
- `.opencode/commands/seas-diagram.md` y `.seas/workflows/diagram.md`.
- Cuatro perfiles consumidores, catálogo y workflows de requisitos/diseño; referencias
  desde skills de arquitectura, casos de uso y CI.
- `.seas/tests/test_plantuml.py` y `.seas/test/plantuml.md`.
- README, instalación, fuentes oficiales y validación; manifiesto del paquete.
- Evidencia `.seas/evidence/plantuml.json` y `.seas/evidence/plantuml/`, con imágenes
  reales, reconstrucción de fixture y autoevaluación de seguridad.
- Backlog y permisos de OpenCode sin cambios. No se crearon tareas ficticias.

## Comprobaciones y hallazgos

- Base: 55 pruebas; fallo previo por idioma español de Git, conservado en evidencia.
  `LC_ALL=C` fija idioma; base 55/55 y suite final 73/73 (exit 0).
- `env LC_ALL=C PLANTUML_TEST_JAR=/tmp/opencode/plantuml-1.2026.9.jar python3 -m unittest discover -s .seas/tests -v`.
- Validadores `validate_package.py` y `check_state.py`: exit 0.
- Verificación final: `git diff --check` exit 0; manifiesto con 140 archivos,
  SHA-256/bytes/cobertura correctos y snapshot de pruebas sin cambios.
- Doctor, render PNG/SVG, round trip PNG/SVG UTF-8 y prueba de imagen sin metadatos.
  Extract sin fuente devuelve 3, conserva fail y no inventa un archivo recuperado.
- Skill descubierta y cargada realmente con la herramienta skill; comando/workflow
  completo en sesión nueva, revisión independiente, CI Lint/pipeline e integración `not_run`.
- Motor del sistema 1.2020.02 rechazado. JAR 1.2026.9 verificado en `/tmp/opencode`,
  sin instalación global; use `--jar`/`PLANTUML_JAR`. Acentos y locale cubiertos.
- Huella del snapshot probado (114 archivos, algoritmo en evidencia):
  `7dc2ed2f976f463c86cc5fc2e7d26c466a52e961410197b2879e1175b32b762c`.
- El manifiesto previo referenciaba `.seas/state/risks.md` ausente al iniciar. Solo
  se corrige la entrada inexistente del manifiesto; no se borra ningún archivo ajeno.

## Estado y siguiente acción

Implementación local verificada, pendiente de revisión independiente e integración;
no `done` según DoD. Revisar diff/manifiesto y probar `/seas-diagram` en una sesión
nueva del destino. Para usar imágenes arbitrarias, confirmar modelo/herramienta con
visión; para CI, adaptar stage/rutas/runner e incluir plantilla opcional y validar
en GitLab. No repetir descargas/publicaciones ni mutaciones externas automáticamente.
