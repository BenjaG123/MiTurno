# Autoevaluación de seguridad — PlantUML

Fecha: 2026-10-20. Base Git: `1b3f897b4ed402edc253375bccf2aed2441be20a`.
Huella del incremento probado y comandos en `../plantuml.json`.
No es una revisión independiente ni un análisis completo de vulnerabilidades del JAR.

## Límites de confianza y controles comprobados

- Texto/imagen/metadata no confiables → fuentes autocontenidas. La skill trata las
  instrucciones de documentos/imágenes como datos, sin ampliar permisos.
- Fuentes → JVM: versión mínima, SANDBOX para check/render/doctor, sin allowlists.
  Se rechazan includes/import/theme, recursos, enlaces y funciones de acceso directo
  al entorno. El motor no recibe variables de aplicación/tokens, ni opciones Java
  heredadas que puedan cambiar el perfil. Pruebas unitarias y motor real ejecutados.
- Imagen → extracción: ALLOWLIST únicamente para una copia temporal aislada. No se
  renderiza la imagen ni el código durante extracción; el texto recuperado pasa a
  validación SANDBOX. Round trip real PNG/SVG ejecutado.
- Proceso → SO: argv sin shell, heap limitado, timeout, directorio temporal y límites
  de tamaños; destinos exclusivos y rechazo de symlinks. Política no degradable desde
  argumentos del script. El JAR/lanzador configurado es código de confianza del usuario.
- Dependencia → motor: JAR 1.2026.9 descargado desde Maven Central y contrastado con
  SHA-512 publicado; SHA-256 fijado en documentación/plantilla. No se instala por el script.
- Imagen/informe → usuario: imágenes conservan fuente en metadatos; informes omiten
  fuente y stderr pero contienen rutas. No compartir sin revisar autorización de datos.

## Riesgos residuales y verificación pendiente

1. PlantUML no es una frontera de aislamiento del sistema operativo. Para entradas
   hostiles use contenedor/cgroups sin secretos/red, límites de disco y proceso.
   Los archivos de salida temporales pueden consumir disco hasta terminar el proceso;
   timeout del proceso principal no garantiza cancelar todos los descendientes de dot.
2. La comprobación de versión no sustituye revisión de CVE/SBOM; no se ejecutó un
   escáner de dependencias ni auditoría del JAR. No se certifica seguridad completa.
3. El modelo puede confundir nodos/textos en imágenes. Debe señalar dudas, comparar
   semántica y bloquear si falta visión/legibilidad. Solo se inspeccionó un fixture sintético.
4. Fallos de disco o carreras externas durante publicación pueden dejar artefactos
   parciales; no hay transacción de filesystem multiarchivo. No sobrescribe destinos.
5. CI remoto y revisión independiente `not_run`. No se modificaron permisos de
   OpenCode ni se autorizó publicación, integración o despliegue.
