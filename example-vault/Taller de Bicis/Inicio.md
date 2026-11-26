# Taller de Bicis

Vault de ejemplo, totalmente ficticio. Es el hub: lo que se inyecta al abrir una sesión.

## Qué es
Aplicación web para que un taller de bicicletas gestione turnos de reparación, el estado de cada bicicleta y los avisos a los clientes. Un solo local, dos mecánicos y una persona en el mostrador.

## Stack
- Backend: Node.js con Fastify y SQLite (un archivo, sin servidor de base de datos).
- Frontend: páginas HTML con un poco de JavaScript, sin framework.
- Pruebas: `npm test` (unitarias) y `npm run test:e2e` (navegador).

## Producción
- Servidor: una máquina virtual chica en un proveedor genérico.
- Última versión publicada: `v0.4.2` (2026-11-18).
- Migraciones aplicadas: hasta la `0007`.
- Copia de seguridad: el archivo de SQLite se copia cada noche a un almacenamiento externo.

## Decisiones
- [[2026-11-03 SQLite en vez de Postgres]]: la base es un archivo; nada de servidor de base de datos hasta que haya más de un local.
- [[2026-11-10 Turnos en bloques de 30 minutos]]: la agenda se divide en bloques fijos de 30 minutos; una reparación ocupa uno o más bloques.

Reemplazadas: ninguna.

## Recursos
- [[Trampas del entorno]]: problemas conocidos al correr el proyecto en local.

## Tareas
Tablero con las tareas en curso y las que siguen: [[Tablero]]. Prioridades y reglas de grupos: [[Grupos]].

## Pendientes
- Definir con el dueño del taller qué texto llevan los avisos por WhatsApp.
- Confirmar el proveedor de mensajería antes de empezar [[T-003 Aviso de bicicleta lista]].
