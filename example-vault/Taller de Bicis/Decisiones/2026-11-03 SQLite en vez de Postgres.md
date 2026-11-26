---
fecha: 2026-11-03
hub: "[[Inicio]]"
estado: vigente
---
# SQLite en vez de Postgres

## Contexto
La aplicación atiende un solo local, con unas pocas decenas de turnos por semana. Hay que elegir la base de datos antes de escribir el primer modelo.

## Decisión
Usar SQLite, con un único archivo de base de datos junto a la aplicación.

## Por qué
- No hay un servidor de base de datos que instalar, monitorear ni actualizar.
- La copia de seguridad es copiar un archivo.
- El volumen de datos y de escrituras concurrentes es muy bajo.

## Alternativas descartadas
- Postgres administrado: costo mensual y una pieza más que mantener, sin un problema real que lo justifique.
- Planilla compartida: no valida datos ni evita que dos personas reserven el mismo bloque.

## Cuándo revisarla
Si el taller abre un segundo local o aparecen escrituras desde más de un servidor.
