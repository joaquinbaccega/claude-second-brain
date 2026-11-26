#!/bin/bash
# End-to-end test for hooks/brain-context and hooks/brain-sync.
# Builds everything under a temporary HOME; never touches the real one.
# Prints PASS or "FAIL: <case>" and exits 0 or 1.
HOOKS="$(cd "$(dirname "$0")/../hooks" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home"
export CSB_CONFIG="$TMP/config"
export GIT_CONFIG_NOSYSTEM=1
unset CLAUDE_PROJECT_DIR
mkdir -p "$HOME"

fail() { echo "FAIL: $1"; exit 1; }

REMOTE="$TMP/remote.git"
REPO="$TMP/sync"
VAULTS="$REPO/vaults"
VAULT="Café Ñandú"

# Bare remote plus a clone that holds the vaults one level below its root.
git init -q --bare -b main "$REMOTE" || fail "setup: bare remote"
git clone -q "$REMOTE" "$REPO" 2>/dev/null || fail "setup: clone"
git -C "$REPO" config user.name "Test"
git -C "$REPO" config user.email "test@example.com"
git -C "$REPO" checkout -q -b main 2>/dev/null
mkdir -p "$VAULTS/$VAULT/Recursos"
printf '# Hub\nhub-line-one\n' > "$VAULTS/$VAULT/Inicio.md"
printf '# Log\n' > "$VAULTS/$VAULT/Recursos/Bitácora.md"
echo "tracked" > "$REPO/outside.txt"
git -C "$REPO" add -A
git -C "$REPO" commit -q -m "init"
git -C "$REPO" push -q -u origin main 2>/dev/null || fail "setup: initial push"

# Map file saved with CRLF, as a Windows editor would.
MAP="$TMP/brains.conf"
printf '# project|vault\r\ncafe|%s\r\n' "$VAULT" > "$MAP"

write_config() {
  cat > "$CSB_CONFIG" <<EOF
VAULTS_DIR="$VAULTS"
MAP_FILE="$MAP"
SYNC=$1
SYNC_REPO="$REPO"
EOF
}
remote_count() { git --git-dir="$REMOTE" rev-list --count main; }
MARK="$REPO/.git/.sync-failed"

write_config git

# 1. brain-context finds the vault (accents, spaces, CRLF map) from a subfolder.
out="$(CLAUDE_PROJECT_DIR="$TMP/proyectos/cafe/sub" bash "$HOOKS/brain-context")"
[[ "$out" == *"## Second brain: $VAULT"$'\n'* ]] || fail "context header"
[[ "$out" == *"hub-line-one"* ]] || fail "context hub content"

# 2. SYNC=git: an edited hub reaches the remote, no failure marker.
#    An untracked file outside VAULTS_DIR neither blocks the sync nor enters the commit.
before=$(remote_count)
echo "edit-1" >> "$VAULTS/$VAULT/Inicio.md"
echo "edit-1" >> "$VAULTS/$VAULT/Recursos/Bitácora.md"
echo "stray" > "$REPO/stray.txt"
bash "$HOOKS/brain-sync" end
[ "$(remote_count)" -eq $((before + 1)) ] || fail "git sync commit"
[ -f "$MARK" ] && fail "git sync marker"
files="$(git --git-dir="$REMOTE" show --name-only --format= main)"
[[ "$files" == *"Inicio.md"* ]] || fail "git sync hub in commit"
[[ "$files" == *"stray.txt"* ]] && fail "untracked outside file in commit"
rm -f "$REPO/stray.txt"

# Clear a marker and push what a blocked run left committed locally.
recover() {
  rm -f "$MARK"
  bash "$HOOKS/brain-sync" end
  [ -f "$MARK" ] && fail "$1: recovery marker"
  [ "$(git -C "$REPO" rev-parse HEAD)" = "$(git --git-dir="$REMOTE" rev-parse main)" ] || fail "$1: recovery push"
}

# 3. A modified tracked file outside VAULTS_DIR: no pull or push, marker set, the file is untouched.
before=$(remote_count)
echo "edit-2" >> "$VAULTS/$VAULT/Inicio.md"
echo "changed" >> "$REPO/outside.txt"
outside_before="$(cat "$REPO/outside.txt")"
bash "$HOOKS/brain-sync" end
[ "$(remote_count)" -eq "$before" ] || fail "dirty outside pushed"
[ -f "$MARK" ] || fail "dirty outside marker"
[ "$(cat "$REPO/outside.txt")" = "$outside_before" ] || fail "dirty outside content changed"
[[ "$(git -C "$REPO" show --name-only --format= HEAD)" == *"outside.txt"* ]] && fail "dirty outside in commit"
git -C "$REPO" checkout -q -- outside.txt
recover "dirty outside"

# 4. A file staged by hand outside VAULTS_DIR never enters the sync commit.
echo "edit-3" >> "$VAULTS/$VAULT/Inicio.md"
echo "staged" > "$REPO/staged.txt"
git -C "$REPO" add staged.txt
bash "$HOOKS/brain-sync" end
files="$(git -C "$REPO" show --name-only --format= HEAD)"
[[ "$files" == *"Inicio.md"* ]] || fail "pre-staged: hub not committed"
[[ "$files" == *"staged.txt"* ]] && fail "pre-staged outside file in commit"
git -C "$REPO" diff --cached --quiet -- staged.txt && fail "pre-staged file lost from index"
git -C "$REPO" rm -q --cached staged.txt
rm -f "$REPO/staged.txt"
recover "pre-staged"

# 5. SYNC=off: no commit, no marker.
write_config off
head_before="$(git -C "$REPO" rev-parse HEAD)"
before=$(remote_count)
echo "edit-off" >> "$VAULTS/$VAULT/Inicio.md"
bash "$HOOKS/brain-sync" end
[ "$(remote_count)" -eq "$before" ] || fail "sync off pushed"
[ "$(git -C "$REPO" rev-parse HEAD)" = "$head_before" ] || fail "sync off committed"
[ -f "$MARK" ] && fail "sync off marker"
write_config git

# 6. Lock: a fresh lock makes `end` a no-op; a stale one (over 120 s) is taken over.
LOCK="$REPO/.git/brain-sync.lock"
before=$(remote_count)
head_before="$(git -C "$REPO" rev-parse HEAD)"
fresh=$(date +%s)
echo "$fresh" > "$LOCK"
bash "$HOOKS/brain-sync" end
[ "$(git -C "$REPO" rev-parse HEAD)" = "$head_before" ] || fail "fresh lock: committed"
[ "$(remote_count)" -eq "$before" ] || fail "fresh lock: pushed"
[ "$(cat "$LOCK" 2>/dev/null)" = "$fresh" ] || fail "fresh lock: lock changed"
echo $((fresh - 200)) > "$LOCK"
bash "$HOOKS/brain-sync" end
[ "$(remote_count)" -eq $((before + 1)) ] || fail "stale lock: commit count"
[ -f "$LOCK" ] && fail "stale lock: lock left behind"
[ -f "$MARK" ] && fail "stale lock: marker"

# 7. Two concurrent `end` runs leave exactly one commit.
before=$(remote_count)
echo "edit-par" >> "$VAULTS/$VAULT/Inicio.md"
bash "$HOOKS/brain-sync" end & p1=$!
bash "$HOOKS/brain-sync" end & p2=$!
wait "$p1" "$p2"
[ "$(remote_count)" -eq $((before + 1)) ] || fail "parallel end commits ($(( $(remote_count) - before )))"
[ -f "$MARK" ] && fail "parallel end marker"
[ -f "$LOCK" ] && fail "parallel end lock left behind"

# 8. Missing config: silent no-op.
rm -f "$CSB_CONFIG"
out="$(CLAUDE_PROJECT_DIR="$TMP/proyectos/cafe" bash "$HOOKS/brain-context"; bash "$HOOKS/brain-sync" end)"
[ -z "$out" ] || fail "missing config not silent"

# 9. scripts/tablero.py builds the grouped board from two tasks and a Grupos.md.
PY=""
for c in python3 python; do "$c" -c 'import sys' >/dev/null 2>&1 && { PY="$c"; break; }; done
if [ -z "$PY" ]; then
  echo "SKIP: tablero.py (python not found)"
else
  BV="$TMP/boardvault"
  mkdir -p "$BV/Tareas"
  printf '| Prioridad | Grupo | Qué abarca |\n|---|---|---|\n| 1 | Núcleo | x |\n' > "$BV/Tareas/Grupos.md"
  printf -- '---\nid: T-001\ngrupo: Núcleo\nestado: pendiente\ndepende_de: []\ncamino: directo\npreparada: true\n---\n# T-001 Uno\n' > "$BV/Tareas/T-001 Uno.md"
  printf -- '---\nid: T-002\ngrupo: Núcleo\nestado: pendiente\ndepende_de: [T-001]\ncamino: directo\npreparada: true\n---\n# T-002 Dos\n' > "$BV/Tareas/T-002 Dos.md"
  "$PY" "$HOOKS/../scripts/tablero.py" "$BV" || fail "tablero: script error"
  B="$BV/Tareas/Tablero.md"
  grep -q '^## 1\. Núcleo' "$B" || fail "tablero: group section"
  grep -q '\[\[T-001 Uno\]\].*| libre |' "$B" || fail "tablero: T-001 row"
  grep -q '\[\[T-002 Dos\]\].*| bloqueada |' "$B" || fail "tablero: T-002 row"
fi

# 10. install.sh: links, config, example map, prompts and --force, SYNC checks (own HOME, no real settings).
ROOT="$(cd "$HOOKS/.." && pwd)"
IH="$TMP/inst-home"
IV="$TMP/My Vaults"
mkdir -p "$IH" "$IV/Demo Vault"
printf '# Hub\ninstalled-hub-line\n' > "$IV/Demo Vault/Inicio.md"
inst() { ( unset CSB_CONFIG; HOME="$IH" bash "$ROOT/install.sh" "$@" ) </dev/null; }
ICFG="$IH/.claude-second-brain/config"
cfg_get() { ( . "$ICFG"; eval "printf '%s' \"\$$1\"" ); }
IV_ABS="$(cd "$IV" && pwd)"
REPO_ABS="$(cd "$REPO" && pwd)"

out="$(inst --vaults "$IV" 2>&1)" || fail "install: exit status ($out)"
for f in commands/tareas.md commands/brain-save.md commands/brain-load.md hooks/brain-context hooks/brain-sync \
         second-brain/scripts/tablero.py second-brain/templates/Tarea.md second-brain/templates/Decision.md; do
  [ -e "$IH/.claude/$f" ] || fail "install: missing ~/.claude/$f"
done
[ -f "$ICFG" ] || fail "install: no config"
[ "$(cfg_get VAULTS_DIR)" = "$IV_ABS" ] || fail "install: VAULTS_DIR ($(cfg_get VAULTS_DIR))"
[ "$(cfg_get MAP_FILE)" = "$IV_ABS/brains.conf" ] || fail "install: MAP_FILE"
[ "$(cfg_get SYNC)" = "off" ] || fail "install: SYNC default"
[ "$(cfg_get NOTES_LANG)" = "es" ] || fail "install: NOTES_LANG"
[ -f "$IV/brains.conf" ] && [[ "$(cat "$IV/brains.conf")" == *"#"* ]] || fail "install: example map"
[[ "$out" == *"brain-context"* && "$out" == *"brain-sync end"* ]] || fail "install: snippet not printed"
[ -e "$IH/.claude/settings.json" ] && fail "install: touched settings.json"

# The installed hook works through the installed config.
printf 'demo|Demo Vault\n' >> "$IV/brains.conf"
out="$(unset CSB_CONFIG; HOME="$IH" CLAUDE_PROJECT_DIR="$TMP/p/demo" bash "$IH/.claude/hooks/brain-context")"
[[ "$out" == *"installed-hub-line"* ]] || fail "install: installed hook does not find the vault"

# An existing config or command is kept without --force, replaced with it.
echo "# mine" >> "$ICFG"
inst --vaults "$IV" >/dev/null 2>&1 || fail "install: rerun status"
[[ "$(cat "$ICFG")" == *"# mine"* ]] || fail "install: config overwritten without --force"
rm -f "$IH/.claude/commands/tareas.md"
echo "my own tareas" > "$IH/.claude/commands/tareas.md"
inst --vaults "$IV" >/dev/null 2>&1 || fail "install: rerun with own command"
[ "$(cat "$IH/.claude/commands/tareas.md")" = "my own tareas" ] || fail "install: command overwritten without --force"
inst --vaults "$IV" --force >/dev/null 2>&1 || fail "install: --force status"
[[ "$(cat "$ICFG")" == *"# mine"* ]] && fail "install: --force kept the old config"
[[ "$(cat "$IH/.claude/commands/tareas.md")" == *"Shared task board"* ]] || fail "install: --force kept the old command"

# A relative --vaults is stored as an absolute path.
( cd "$TMP" && inst --vaults "My Vaults" --force >/dev/null 2>&1 ) || fail "install: relative status"
[ "$(cfg_get VAULTS_DIR)" = "$IV_ABS" ] || fail "install: relative VAULTS_DIR"

# --sync git: SYNC_REPO is the repo root; without a repo or a remote it errors and keeps the config.
inst --vaults "$VAULTS" --sync git --force >/dev/null 2>&1 || fail "install: sync git status"
[ "$(cfg_get SYNC)" = "git" ] || fail "install: SYNC git"
[ "$(cd "$(cfg_get SYNC_REPO)" && pwd)" = "$REPO_ABS" ] || fail "install: SYNC_REPO ($(cfg_get SYNC_REPO))"
inst --vaults "$IV" --sync git --force >/dev/null 2>&1 && fail "install: sync git outside a repo succeeded"
mkdir -p "$TMP/norem" && git init -q "$TMP/norem"
inst --vaults "$TMP/norem" --sync git --force >/dev/null 2>&1 && fail "install: sync git without remote succeeded"
[ "$(cfg_get VAULTS_DIR)" = "$(cd "$VAULTS" && pwd)" ] || fail "install: failed run changed the config"
inst --sync git >/dev/null 2>&1 && fail "install: missing --vaults succeeded"

echo PASS
exit 0
