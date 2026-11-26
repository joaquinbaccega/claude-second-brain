# claude-second-brain

Memoria persistente y un tablero de tareas compartido para [Claude Code](https://claude.com/claude-code), guardados como notas de [Obsidian](https://obsidian.md) (Markdown plano) y sincronizados entre máquinas con git.

## El problema

- Claude Code no recuerda nada entre sesiones. Las decisiones, las causas de los errores y las trampas del entorno hay que volver a explicarlas o redescubrirlas.
- Con varias sesiones en paralelo sobre el mismo proyecto, cada una relee el código por su cuenta y dos sesiones pueden tomar la misma tarea o pisarse los mismos archivos.

## Cómo funciona

![Diagrama: el hook inyecta el hub al abrir, /brain-load lee todo, /brain-save guarda, git sincroniza](docs/diagrama.png)

Cada proyecto tiene un vault (una carpeta de notas) con esta estructura:

```
Taller de Bicis/
  Inicio.md            hub: qué es el proyecto, producción, decisiones vigentes, pendientes
  Decisiones/          una nota por decisión: contexto, decisión, por qué, alternativas descartadas
  Recursos/            trampas del entorno, instrucciones, bitácora de estados anteriores
  Tareas/              una nota por tarea (T-001 ...), Grupos.md y el Tablero.md generado
  _plantillas/         plantillas de decisión y de tarea
```

En `example-vault/` hay un vault completo y ficticio para ver el formato.

### Al abrir una sesión: `hooks/brain-context`

Un hook de `SessionStart` busca en qué proyecto está la sesión y le inyecta a Claude el hub (`Inicio.md`) de su vault. La búsqueda compara el nombre de las carpetas del directorio de trabajo con el archivo `brains.conf` (una línea `CarpetaDelProyecto|NombreDelVault`); gana la carpeta más profunda que coincida. Si ningún proyecto coincide, no hace nada.

Del hub se inyectan hasta 8000 bytes; si lo supera, avisa. Si el vault tiene un `Tareas/Tablero.md`, también inyecta las tareas no bloqueadas, por prioridad de grupo.

### Durante el trabajo: `/brain-load` y `/brain-save`

- `/brain-load` lee el hub, todas las decisiones que enlaza y las notas de `Recursos/` que importen para la tarea, y responde con un resumen corto.
- `/brain-save` guarda lo duradero de la sesión: decisiones (con contexto, razones y alternativas descartadas), causas de errores, trampas y cambios de estado. Busca primero una nota existente para actualizarla en lugar de duplicarla, mantiene el hub como una foto del estado actual y pasa el historial a `Recursos/Bitácora.md`. No guarda secretos ni datos personales de terceros.

### Tareas en paralelo: `/tareas`

Un tablero compartido para que varias sesiones trabajen sin pisarse y sin releer el código. Tiene tres roles:

- **Planificador** (`/tareas agregar`, `/tareas preparar`): lee el código una sola vez y escribe en cada tarea sus dependencias, el camino (`directo`, `plan`, `diseño` o `prototipo`) y la **Base**: los archivos exactos, el enfoque, las pruebas, las trampas y lo que debe aprobar el dueño. Con la Base escrita, quien toma la tarea no necesita explorar el repositorio.
- **Despachador** (`/tareas`, o `/tareas N`): toma las tareas libres, le entrega cada una a un subagente en segundo plano (hasta 5 a la vez), revisa lo que vuelve con un revisor nuevo y mantiene el tablero. Nunca hace merge, push ni deploy salvo que el dueño lo delegue.
- **Tomador** (`/tareas tomar`, o un subagente despachado): parte de la Base, trabaja en un worktree propio y deja la tarea `lista`.

Otros modos: `/tareas estado` muestra el tablero y `/tareas mergear` integra las tareas terminadas, en orden de dependencias.

Cómo se evita el pisado entre sesiones:

- Cada tarea se reclama con `mkdir`, que es atómico, en `~/.claude/state/tareas/<vault>/`. Los locks son por máquina: no hay que despachar tareas del mismo vault desde dos máquinas a la vez.
- Dos tareas que tocan los mismos archivos del mismo repositorio no se despachan juntas.
- Las migraciones de base de datos se reservan una por tarea, para que no choquen los números.

`scripts/tablero.py` regenera `Tareas/Tablero.md` a partir de las notas de tareas y de `Tareas/Grupos.md` (la tabla de grupos y prioridades). El tablero es una vista derivada: la fuente de verdad son las notas.

### Sincronización: `hooks/brain-sync`

Con `SYNC=git`, al abrir una sesión hace `git pull --ff-only` y al cerrarla confirma los cambios de los vaults, hace `pull --rebase` y `push`. Con `SYNC=off` no toca git. Nunca bloquea una sesión.

- Solo se confirma lo que está dentro de `VAULTS_DIR`.
- Hay un solo `brain-sync` a la vez entre sesiones (un lock que vence a los 2 minutos).
- Si algo falla, queda una marca `.sync-failed` dentro del directorio `.git` y la próxima sesión lo avisa. Mientras la marca exista no se sincroniza: se resuelve a mano y se borra la marca (una sincronización limpia también la borra).

## Requisitos

- Claude Code.
- Bash: los hooks son scripts de Bash. En Windows hace falta Git Bash (viene con Git for Windows).
- Python 3, para `scripts/tablero.py` (en Windows el comando suele ser `python`).
- Git, solo si usás `SYNC=git`.
- Obsidian es opcional: los vaults son carpetas de Markdown y se pueden usar sin él.

## Instalación

El instalador enlaza los comandos y los hooks en `~/.claude`, escribe la configuración en `~/.claude-second-brain/config` y crea un `brains.conf` de ejemplo en la carpeta de vaults si no existe. No modifica `~/.claude/settings.json`: imprime el fragmento para pegar. Lo que ya existe se conserva salvo que respondas `y` o pases `--force` (`-Force` en Windows).

`<dir>` es una carpeta que ya existe y que contiene un vault por subcarpeta.

### Windows

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Vaults <dir> [-Sync git]
```

En Windows PowerShell 5.1 los enlaces simbólicos solo se crean desde una consola elevada (ejecutada como administrador); en una consola normal el instalador copia los archivos y lo avisa. Una copia no se actualiza sola: hay que volver a ejecutar el instalador después de cada `git pull`.

### macOS y Linux

```bash
./install.sh --vaults <dir> [--sync git]
```

### Último paso, en todos los sistemas

Copiar el contenido de [`settings-snippet.json`](settings-snippet.json) en `~/.claude/settings.json`, dentro de `hooks` (el instalador también lo imprime). Registra `brain-context` en `SessionStart` y `brain-sync end` en `SessionEnd`.

Con `--sync git`, `<dir>` tiene que estar dentro de un repositorio git que tenga un remoto configurado.

### Probarlo con el vault de ejemplo

```bash
./install.sh --vaults example-vault
```

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Vaults example-vault
```

Atención: el instalador reescribe `~/.claude-second-brain/config` para que apunte a `example-vault` (si ya existe una configuración, pregunta antes de sobrescribirla). Al terminar la prueba, volvé a ejecutar el instalador con tu carpeta de vaults.

Luego abrí Claude Code en una carpeta llamada `taller-bicis`: `example-vault/brains.conf` ya relaciona ese nombre con el vault `Taller de Bicis`.

## Configuración

`~/.claude-second-brain/config` (o la ruta de la variable `CSB_CONFIG`):

| Variable | Significado |
|---|---|
| `VAULTS_DIR` | Carpeta que contiene los vaults. Ruta absoluta. |
| `MAP_FILE` | Archivo con una línea `CarpetaDelProyecto\|NombreDelVault` por proyecto (`#` comenta). |
| `SYNC` | `git` o `off`. |
| `SYNC_REPO` | Repositorio git que contiene `VAULTS_DIR`. Si falta, se usa `VAULTS_DIR`. |
| `NOTES_LANG` | Idioma en el que se escriben las notas. Por defecto `es`. |

Puntos a tener en cuenta:

- Los hooks leen el archivo de configuración como código de shell (`eval`). Poné solo valores en los que confíes. Las comillas importan: `"$HOME/vaults"` funciona, pero `"~/vaults"` entre comillas no se expande y los hooks no encuentran el vault.
- `VAULTS_DIR` tiene que ser una ruta absoluta (el instalador ya la escribe así).
- Con `SYNC=git`, los cambios en archivos ya versionados fuera de los vaults, dentro de `SYNC_REPO`, bloquean la sincronización hasta que se resuelvan: queda la marca `.sync-failed` y la próxima sesión lo avisa.
- Los nombres de vault pueden tener tildes y espacios, y `brains.conf` puede estar guardado con CRLF.

## Pruebas

```bash
bash test/e2e.sh
```

Arma repositorios y un `HOME` temporales, y no toca la configuración real. Imprime `PASS` o `FAIL: <caso>`.

## Créditos

Está hecho para Claude Code (Anthropic) y Obsidian. `/tareas` usa, si están instaladas, las habilidades del plugin [superpowers](https://github.com/obra/superpowers) (`writing-plans`, `brainstorming`, `executing-plans`, `requesting-code-review`, entre otras); sin el plugin, hace el paso equivalente a mano.

## Licencia

MIT. Ver [LICENSE](LICENSE).
