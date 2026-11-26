---
hub: "[[Inicio]]"
---
# Trampas del entorno

Problemas conocidos al correr el proyecto en local. Cada ítem va en su sección.

## Base de datos
- **El archivo de SQLite queda bloqueado si hay dos procesos escribiendo.** Si `npm run dev` y `npm run test:e2e` corren a la vez contra el mismo archivo, uno falla con `SQLITE_BUSY`. Las pruebas usan un archivo temporal propio (`DB_FILE=:memory:` no sirve para e2e porque el servidor corre en otro proceso).
- **Las migraciones no se editan una vez aplicadas.** Un cambio va en una migración nueva; editar la `0007` rompe la base de producción.

## Pruebas
- **Las pruebas de e2e dependen de la zona horaria.** Los bloques de 30 minutos se calculan en hora local del taller; si la máquina corre en UTC, fijar `TZ=America/Argentina/Buenos_Aires` antes de `npm run test:e2e`.
