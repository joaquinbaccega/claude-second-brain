---
fecha: 2026-11-10
hub: "[[Inicio]]"
estado: vigente
---
# Turnos en bloques de 30 minutos

## Contexto
Las reparaciones duran entre 15 minutos (inflar y ajustar) y varias horas (service completo). Hay que decidir cómo se representa la duración en la agenda.

## Decisión
La agenda se divide en bloques fijos de 30 minutos. Cada tipo de reparación declara cuántos bloques ocupa, y el turno reserva bloques consecutivos de un mecánico.

## Por qué
- Reservar bloques consecutivos se valida con una consulta simple: no hay solapamientos posibles.
- La persona del mostrador entiende la grilla sin explicación.
- Una duración estimada en minutos libres daba huecos imposibles de llenar.

## Alternativas descartadas
- Duración en minutos libres: agenda difícil de leer y validaciones de solapamiento más complejas.
- Un turno por día y por mecánico: deja el taller ocioso en las reparaciones cortas.
