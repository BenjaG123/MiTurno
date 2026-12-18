# miturno

Flutter counter-template app (Android/iOS, Material). Entrypoint: `lib/main.dart` (`MyApp` → `MyHomePage`); the only test, `test/widget_test.dart`, asserts the counter increments. No state-management or routing layers yet.

## Commands (verified with Flutter 3.35.4 / Dart 3.9.2)

- `flutter pub get`
- `flutter analyze` (uses `package:flutter_lints/flutter.yaml`)
- `flutter test`
- Single test: `flutter test test/widget_test.dart`
- `flutter run`

## SEAS workflow toolkit (`.opencode/`, `.seas/`)

This repo vendors the SEAS agent suite. Its docs, skills, workflows and rules are in Spanish; keep edits in Spanish.

- `.seas/state/backlog.json` is the plan source of truth (currently empty). The PM (`seas-project-manager`) is the only backlog writer during an iteration; specialists are delegated via subagents one level deep, writers sequentially in one checkout.
- Workflows live in `.seas/workflows/`; OpenCode commands (`/seas-init`, `/seas-run`, `/seas-iterate`, …) are in `.opencode/commands/`; rules in `.seas/rules/`. Evidence goes to `.seas/evidence/` with no secrets.
- Check SEAS changes with `python .seas/scripts/validate_package.py`, `python .seas/scripts/check_state.py`, and `PYTHONUTF8=1 python -m unittest discover -s .seas/tests -v` (use `LC_ALL=C` on Unix; 4 PlantUML integration tests skip without `PLANTUML_TEST_JAR`).
- `.seas/state/checkpoint.md` describes prior SEAS/PlantUML toolkit work, not an app plan.

### Current repo gaps to know before using SEAS

- `.seas/project.json` is still the template (placeholder `name`, empty `stack`, null `commands`); run bootstrap/`/seas-init` to confirm real values instead of trusting them.
- `opencode.json` is missing at the repo root; `validate_package.py` and `install.py` expect it and currently fail without it.
- There is no `.git` directory in this checkout, so branch/MR/integration gates cannot be observed until git is initialized.

### Commit-message rule (checked by `.seas/tests/test_tools.py`)

Before proposing or creating a commit, cargar `seas-conventional-commits` y redactar un mensaje completo (cabecera, cuerpo y pies aplicables). Redactar no autoriza ejecutar: no hagas staging, commit, push ni MR sin autorización explícita.
