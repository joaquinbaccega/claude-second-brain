---
description: Load the full second brain (Obsidian vault) of the current project
argument-hint: "[vault name — optional]"
---
Resolve the vault: `$ARGUMENTS` if given; otherwise use the config file (`$CSB_CONFIG`, default `~/.claude-second-brain/config`; strip any `\r` when reading it). `VAULTS_DIR` is the folder holding the vaults and `MAP_FILE` is a file with one `ProjectFolderName|VaultName` per line (`#` starts a comment). The vault is the entry whose project folder name equals a segment of the current working directory (the deepest such segment wins). The vault lives in `$VAULTS_DIR/<vault>`. Config values may contain ~ or $HOME: expand them. If the config is missing or nothing matches, say so and list the vaults available in `VAULTS_DIR`.

1. Read `Inicio.md` (the hub) and every note linked under its `## Decisiones`.
2. List `Recursos/` and `Inbox/`; read the notes relevant to the current task.
3. Reply with a 5-line max summary, in the user's language: current state, active decisions that constrain work, open pending items. Do not dump note contents.
