---
id: T-003
grupo: Avisos a clientes
estado: pendiente
depende_de: [T-002]
repos: [app]
camino: plan
tamaño: M
preparada: true
sesion:
rama:
tomada:
actualizada: 2026-11-20T10:05
hub: "[[Tablero]]"
---
# T-003 Aviso de bicicleta lista

## Objetivo
Que el cliente reciba un mensaje cuando el mecánico marca su bicicleta como lista.

## Contexto
- [[Inicio]]: el texto del aviso y el proveedor de mensajería están pendientes de confirmar con el dueño.

## Base
**Archivos**
- `src/turnos/estado.js`: cambia el estado de un turno; ahí se dispara el aviso.
- `src/avisos/enviar.js`: no existe todavía; se crea detrás de una interfaz para poder cambiar de proveedor.
- `test/avisos/enviar.test.js`: no existe todavía; se crea con un proveedor falso.

**Enfoque**
- Escribir primero el plan: la interfaz del proveedor, el reintento y qué pasa si el envío falla.
- Un aviso que falla no debe impedir marcar la bicicleta como lista.

**Tests**
- `enviar.test.js`: envío correcto, proveedor caído, no duplicar el aviso si se marca dos veces.
- Comandos: `npm test`, `npm run test:e2e`.

**Cuidado**
- Depende de que [[T-002 Cancelar y mover turnos]] no cambie los nombres de los estados.

**Para el dueño**
- Texto del aviso y proveedor de mensajería (ver «Pendientes» del hub).

## Terminada cuando
- Marcar una bicicleta como lista envía un aviso una sola vez.
- Si el proveedor falla, el turno igual queda como listo y el fallo se registra.

## Registro
- 2026-11-20T10:05 creada y preparada.
