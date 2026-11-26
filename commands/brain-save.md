---
description: Save a decision, learning or gotcha from this session to the project's second brain
argument-hint: "[what to save — optional]"
---
Resolve the vault from the config file (`$CSB_CONFIG`, default `~/.claude-second-brain/config`; strip any `\r` when reading it). `VAULTS_DIR` is the folder holding the vaults and `MAP_FILE` is a file with one `ProjectFolderName|VaultName` per line (`#` starts a comment). The vault is the entry whose project folder name equals a segment of the current working directory (the deepest such segment wins). The vault lives in `$VAULTS_DIR/<vault>`. Config values may contain ~ or $HOME: expand them. If the config is missing or nothing matches, ask which vault to use.

Notes are written in the language set by `NOTES_LANG` in that config (default `es`: Spanish). Folder names, field names and state values below stay as written.

What to save: `$ARGUMENTS`. If empty, pick the durable items from this conversation: decisions made, root causes of bugs, non-obvious gotchas, preferences. Skip anything already in the code or git history, and anything only relevant to this session.

Vault layout: `Inicio.md` (hub: what it is, stack, production, decisions list, pending), `Decisiones/`, `Recursos/`, `Inbox/`, `_plantillas/`. If `_plantillas/` is missing, copy it from `~/.claude/second-brain/templates/`.

For each item:
1. Search the vault (`rg -il`) for a note that already covers it. Update it instead of duplicating.
2. Decision → `Decisiones/YYYY-MM-DD short-title.md` from `_plantillas/Decision.md` (context, decision, why, discarded alternatives), and link it in the hub's decisions list as `- [[note]]: what it constrains, in one line`. If it supersedes an older decision, set the old one's `estado: reemplazada`, add a `> Reemplazada por [[new]]` line under its title and `> Reemplaza a [[old]]` in the new one, and move the old one to the hub's «Reemplazadas» line.
3. Gotcha / how-to → a note in `Recursos/`, linked from the hub. If the note has sections (e.g. an environment gotchas note), add the item to its section.
4. State change → the hub is a snapshot, not a log. **Replace** the `## Producción` lines that changed (deployed commit, migrations, release ids) instead of adding a paragraph, and prepend the old state, dated, to `Recursos/Bitácora.md` (create it if missing). Remove `## Pendientes` items that are done or past their date (move them to the log's «Pendientes superados»). Work for Claude goes to the task board (`/tareas agregar`), not to the hub's pending list.
5. Size: the SessionStart hook injects only the first 8000 bytes of the hub. Keep `Inicio.md` under 7000 bytes (`wc -c`); if it grows past that, move history to the log before finishing.

Rules: links as `[[Note name]]`; absolute dates; neutral language; short and scannable. Never store secrets, tokens, ID documents or personal data of third parties — note where they live instead. Never delete notes.
Finish with the list of files created or updated.
