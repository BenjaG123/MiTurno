---
name: seas-gitflow
description: Trabajar con features, hotfixes e integración vía MR en GitLab.
---

# seas-gitflow

## Cuándo usarla

Trabajar con features, hotfixes e integración vía MR en GitLab.

## Entradas

- Estrategia y ramas reales en `.seas/project.json`; Git y opcional extensión git-flow.

## Procedimiento

Antes de proponer o crear commits, carga `seas-conventional-commits` y redacta el mensaje completo según el diff real. Esta regla también cubre mensajes de squash, merge, revert y amend cuando se controlen; no autoriza esas operaciones.

1. Inspecciona estado; no descartes archivos ajenos. Confirma origen/destino antes de crear ramas.
2. Si git-flow está instalado y configurado: git flow feature start <nombre>; luego git flow feature publish <nombre>.
3. Sin extensión: git switch -c feature/<nombre> <develop> y git push -u origin feature/<nombre>.
4. Actualizaciones de feature publicada usan git push con opciones del MR si corresponde.
5. No ejecutes feature finish antes del MR: fusionaría localmente y eludiría el flujo de revisión.
6. Tras MR fusionado, actualiza develop con pull --ff-only y elimina rama local solo si su contenido está integrado.
7. Hotfix parte de main y necesita integración de retorno a develop. No supongas que finish de release automatiza MRs.

## Salidas y terminación

- Rama correcta, commits pertinentes, MR y sincronización comprobada.

## Restricciones

Respeta el alcance y permisos del agente. Si falta una entrada imprescindible, devuelve `blocked` con causa y acción concreta; conserva evidencia parcial. No declares éxito sin verificar las salidas.
