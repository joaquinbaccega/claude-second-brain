---
id: T-002
grupo: Agenda de turnos
estado: pendiente
depende_de: [T-001]
repos: [app]
camino: directo
tamaño: S
preparada: true
sesion:
rama:
tomada:
actualizada: 2026-11-20T10:00
hub: "[[Tablero]]"
---
# T-002 Cancelar y mover turnos

## Objetivo
Que el mostrador pueda cancelar un turno o moverlo a otro horario sin dejar bloques ocupados de más.

## Contexto
- [[2026-11-10 Turnos en bloques de 30 minutos]]: los bloques liberados vuelven a estar disponibles.

## Base
**Archivos**
- `src/turnos/reservar.js`: de ahí sale la validación de bloques libres; mover reusa esa lógica.
- `src/turnos/cancelar.js`: no existe todavía; se crea.
- `test/turnos/cancelar.test.js`: no existe todavía; se crea.

**Enfoque**
- Cancelar borra los bloques del turno y marca el turno como `cancelado`.
- Mover es cancelar más reservar dentro de una sola transacción, para no perder el lugar si el nuevo horario está ocupado.

**Tests**
- `cancelar.test.js`: cancelar libera bloques, mover a un horario ocupado no cambia nada, mover a uno libre sí.
- Comandos: `npm test`.

**Cuidado**
- [[T-003 Aviso de bicicleta lista]] va a leer el estado del turno: no renombrar `cancelado`.

## Terminada cuando
- Cancelar y mover funcionan desde el mostrador y los bloques liberados se pueden reservar de nuevo.

## Registro
- 2026-11-20T10:00 creada y preparada.
