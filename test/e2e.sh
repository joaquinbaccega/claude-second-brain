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
before=$(remote_count)
echo "edit-1" >> "$VAULTS/$VAULT/Inicio.md"
echo "edit-1" >> "$VAULTS/$VAULT/Recursos/Bitácora.md"
# 3. A change outside VAULTS_DIR (tracked and untracked) must stay out of the commit.
echo "changed" >> "$REPO/outside.txt"
echo "stray" > "$REPO/stray.txt"
bash "$HOOKS/brain-sync" end
[ "$(remote_count)" -eq $((before + 1)) ] || fail "git sync commit"
[ -f "$MARK" ] && fail "git sync marker"
files="$(git --git-dir="$REMOTE" show --name-only --format= main)"
[[ "$files" == *"Inicio.md"* ]] || fail "git sync hub in commit"
[[ "$files" == *"outside.txt"* || "$files" == *"stray.txt"* ]] && fail "outside file in commit"
git -C "$REPO" checkout -q -- outside.txt
rm -f "$REPO/stray.txt"

# 4. SYNC=off: no commit, no marker.
write_config off
head_before="$(git -C "$REPO" rev-parse HEAD)"
before=$(remote_count)
echo "edit-off" >> "$VAULTS/$VAULT/Inicio.md"
bash "$HOOKS/brain-sync" end
[ "$(remote_count)" -eq "$before" ] || fail "sync off pushed"
[ "$(git -C "$REPO" rev-parse HEAD)" = "$head_before" ] || fail "sync off committed"
[ -f "$MARK" ] && fail "sync off marker"

# 5. Two concurrent `end` runs leave exactly one commit.
write_config git
before=$(remote_count)
echo "edit-par" >> "$VAULTS/$VAULT/Inicio.md"
bash "$HOOKS/brain-sync" end & p1=$!
bash "$HOOKS/brain-sync" end & p2=$!
wait "$p1" "$p2"
[ "$(remote_count)" -eq $((before + 1)) ] || fail "parallel end commits ($(( $(remote_count) - before )))"
[ -f "$MARK" ] && fail "parallel end marker"
[ -f "$REPO/.git/brain-sync.lock" ] && fail "parallel end lock left behind"

# 6. Missing config: silent no-op.
rm -f "$CSB_CONFIG"
out="$(CLAUDE_PROJECT_DIR="$TMP/proyectos/cafe" bash "$HOOKS/brain-context"; bash "$HOOKS/brain-sync" end)"
[ -z "$out" ] || fail "missing config not silent"

echo PASS
exit 0
