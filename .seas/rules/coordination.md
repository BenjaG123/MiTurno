# Coordinación y evidencia

PM es único escritor del backlog. Los subagentes devuelven resultados y pueden guardar evidencia en rutas de tarea que no se solapen.
No ejecutes dos escritores en el mismo checkout. Para trabajo paralelo usa worktrees y ramas independientes, define contratos y vuelve a probar tras integrar.
Revisores de lectura tienen edit y shell denegados; su padre persiste el informe. Esta restricción no es un sandbox del sistema operativo.
No uses bash/task/permission ni singular agent/command para archivos nuevos de v2.
Permisos se evalúan por reglas ordenadas; las específicas de agentes pueden refinar las globales. Revisa configuraciones superiores existentes.
