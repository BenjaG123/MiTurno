# Verificación: skill PlantUML

Fuente: petición del usuario de generar PlantUML e imágenes desde información y de
reconstruir diagramas desde imágenes, con integración completa acordada.
No es un backlog de aplicación y no crea RF/CU ni tareas ficticias completadas.

| Criterio local | Verificación |
| --- | --- |
| PLU-AC1: información → fuente autocontenida | Skill/procedimiento, ejemplo UTF-8 y revisión semántica del ejemplo |
| PLU-AC2: fuente → PNG y SVG reales | RealEngineTests.test_render_both_and_round_trip_png_svg y test_components_and_doctor |
| PLU-AC3: imagen con fuente → .puml editable | Round trip PNG/SVG con texto acentuado y rutas con espacios |
| PLU-AC4: imagen sin fuente → reconstrucción visual explícita | Código 3 sin archivo ficticio; procedimiento de visión y comparación manual de fixture, sin certificar todos los modelos |
| PLU-AC5: errores no son éxito | Sintaxis inválida, dependencias/versión ausentes, timeout, cero fuentes, segunda imagen fallida |
| PLU-AC6: uso local seguro y sin sobrescribir | Política autocontenida, argv sin shell, entorno sin tokens, perfiles, symlinks y escritura exclusiva |
| PLU-AC7: integración SEAS | Catálogo, perfiles, comando/workflows, instalación fresca y validadores existentes |
| PLU-AC8: CI opcional reproducible | Plantilla YAML, versión/checksum fijados, sin allow_failure; CI Lint/pipeline reales not_run |

Comando reproducible (requiere JAR preparado explícitamente):

```bash
env LC_ALL=C PLANTUML_TEST_JAR=/tmp/opencode/plantuml-1.2026.9.jar python3 -m unittest discover -s .seas/tests -v
python3 .seas/scripts/validate_package.py
python3 .seas/scripts/check_state.py
```

Sin `PLANTUML_TEST_JAR`, cuatro pruebas de integración se omiten como `not_run`.
La suite previa tiene una aserción del mensaje de Git en inglés: con locale español
falla; `LC_ALL=C` fija el idioma del entorno sin modificar ni ocultar ese fallo histórico.
Evidencia y huellas: `.seas/evidence/plantuml/`; resumen `.seas/evidence/plantuml.json`.
Revisión independiente, GitLab CI y runtime OpenCode requieren evidencia separada.
