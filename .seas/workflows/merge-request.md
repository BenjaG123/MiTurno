# Workflow: Merge request

## Entrada

Argumentos del comando, `.seas/project.json`, estado y documentos afectados.

## Skills

- `seas-gitlab-merge-request`
- `seas-gitflow`
- `seas-quality-gates`
- `seas-conventional-commits` (si se prepara un mensaje de squash/merge)

## Secuencia

1. Lee `.seas/templates/merge-request.md` y rellena descripción con requisitos y resultados reales.
2. Obtén source/target/remoto del proyecto o argumentos y verifica rama/diff/commits. Gates de integración/terminación pendientes o fallidos se describen, no impiden por sí solos abrir un MR para aprobación humana.
3. Usa el script para propuesta local sin red. Una solicitud explícita de crear/enviar/registrar (también en lenguaje natural), o `/seas-mr ... --execute`, autoriza ejecución dentro de permisos; preparar no autoriza enviar. Selecciona explícitamente `--transport api` para SHA ya publicado (incluido develop→master) o `--transport push` para publicar commits de una rama no protegida.
4. Permisos del runtime se aplican en ambos casos. La skill no soporta auto_merge; no fusiona ni programa fusión. En forks, confirma que target-remote corresponde a target-project mediante web/API autorizada.
5. Ejecuta el transporte autorizado. Push exige checkout limpio/source actual; API requiere credenciales de entorno y SHA source local igual al publicado, sin incorporar cambios locales. El script obtiene destino remoto y exige commits/diff integrables. API verifica proyectos, detecta duplicados, crea/localiza y comprueba URL/ramas/SHA por GET. Está prohibido glab, también como fallback.
6. No cambies automáticamente de mecanismo ni inventes commits. Sin autenticación/mecanismo autorizado registra blocked. API termina en `MR_REGISTERED` solo tras verificar; push o POST no observado queda `MR_PENDING_VERIFICATION`. CI no observado permanece not_run. Registrar termina la solicitud de apertura, no marca la tarea de desarrollo done; aprobación y fusión son humanas.
7. Cuando se solicite un mensaje de squash/merge, el agente lo redacta completo con `seas-conventional-commits`. El script no lo configura; entrega el texto para web/API autorizada e informa aplicación pendiente hasta observarlo. No crea commits ni autoriza fusión.

## Salidas

- Propuesta o MR registrado y verificado, URL/SHA y estado de CI distinguido; aprobación/fusión humanas fuera del alcance.

## Fallos y recuperación

Conserva evidencia parcial y registra `blocked` si falta una entrada necesaria para registrar/verificar el MR. Gates pendientes no bloquean la apertura ni se convierten en pass. Ante timeout de creación consulta duplicados antes de repetir. Nunca omitas verificación para simular registro. Guarda checkpoint antes de detener una ejecución que haya modificado archivos.
