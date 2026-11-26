---
id: T-001
grupo: Agenda de turnos
estado: hecha
depende_de: []
repos: [app]
camino: directo
tamaño: M
preparada: true
sesion: 20261112T091500-4821-despacho
rama: tarea/T-001-alta-de-turnos
tomada: 2026-11-12T09:15
actualizada: 2026-11-12T12:40
hub: "[[Tablero]]"
---
# T-001 Alta de turnos

## Objetivo
Que el mostrador pueda reservar un turno para un cliente en un mecánico y un horario libres.

## Contexto
- [[2026-11-10 Turnos en bloques de 30 minutos]]: el turno reserva bloques consecutivos.
- [[Trampas del entorno]]: las pruebas dependen de la zona horaria.

## Base
**Archivos**
- `src/turnos/reservar.js`: función que valida y guarda un turno.
- `src/turnos/bloques.js`: genera la grilla de bloques de un día.
- `test/turnos/reservar.test.js`: pruebas del alta.

**Enfoque**
- Reservar es una sola transacción: verificar que todos los bloques estén libres y guardarlos.
- Reusar `bloques.js` para convertir un horario en la lista de bloques que ocupa.

**Tests**
- `reservar.test.js`: reserva simple, bloques ocupados, reparación de varios bloques.
- Comandos: `npm test`, `npm run test:e2e`.

**Cuidado**
- No editar migraciones aplicadas: si hace falta tocar la base, agregar una migración nueva.

## Terminada cuando
- Se puede reservar un turno desde el mostrador y queda en la agenda.
- Reservar un bloque ocupado devuelve un error claro.

## Registro
- 2026-11-12T09:15 tomada.
- 2026-11-12T12:40 terminada y mergeada en `main`.
