#!/bin/bash
# Install claude-second-brain for macOS, Linux or Git Bash on Windows.
#   ./install.sh --vaults <dir> [--sync git|off] [--force]
# Links commands/* and hooks/* into ~/.claude, scripts/ and templates/ into ~/.claude/second-brain,
# writes ~/.claude-second-brain/config, creates an example map file, and prints the hooks snippet
# to paste into ~/.claude/settings.json. It never edits settings.json.
# Anything that already exists is kept unless you answer y to the prompt or pass --force.
# Where symlinks are not permitted (Windows without developer mode) it copies instead; re-run after pulling.
set -eu

REPO="$(cd "$(dirname "$0")" && pwd)"
C="$HOME/.claude"
CFG_DIR="$HOME/.claude-second-brain"
CFG="$CFG_DIR/config"
VAULTS="" SYNC="off" FORCE=0

die() { echo "error: $*" >&2; exit 1; }
usage() { echo "usage: $0 --vaults <dir> [--sync git|off] [--force]"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --vaults) [ $# -ge 2 ] || die "--vaults needs a folder"; VAULTS="$2"; shift 2 ;;
    --sync)   [ $# -ge 2 ] || die "--sync needs git or off"; SYNC="$2"; shift 2 ;;
    --force)  FORCE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "unknown argument: $1" ;;
  esac
done
[ -n "$VAULTS" ] || { usage >&2; die "--vaults is required"; }
[ "$SYNC" = "git" ] || [ "$SYNC" = "off" ] || die "--sync must be git or off, not '$SYNC'"
[ -d "$VAULTS" ] || die "$VAULTS is not a folder: create it first (it holds one folder per vault)"
VAULTS="$(cd "$VAULTS" && pwd)"

# Check everything before writing anything.
SYNC_REPO=""
if [ "$SYNC" = "git" ]; then
  SYNC_REPO="$(git -C "$VAULTS" rev-parse --show-toplevel 2>/dev/null)" ||
    die "--sync git needs $VAULTS inside a git repository (git init, then add a remote), or use --sync off"
  [ -n "$(git -C "$SYNC_REPO" remote 2>/dev/null)" ] ||
    die "the git repository at $SYNC_REPO has no remote: add one (git remote add origin <url>), or use --sync off"
fi
MAP="$VAULTS/brains.conf"

confirm() {  # confirm <question>: yes with --force or a y answer; no on EOF (no terminal)
  [ "$FORCE" = 1 ] && return 0
  printf '%s [y/N] ' "$1" >&2
  local ans=""
  read -r ans || true
  case "$ans" in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac
}

# On Git Bash, ln -s must make a real Windows symlink or fail, never a fake one.
export MSYS=winsymlinks:nativestrict
COPIED=0 KEPT=0
link() {  # link <source> <target>
  local src="$1" dst="$2"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then echo "ok      $dst"; return; fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    if [ ! -L "$dst" ] && diff -rq "$src" "$dst" >/dev/null 2>&1; then echo "ok      $dst (copy, up to date)"; return; fi
    if ! confirm "$dst exists. Replace it?"; then echo "kept    $dst"; KEPT=1; return; fi
    rm -rf "${dst:?}"
  fi
  mkdir -p "$(dirname "$dst")"
  if ln -s "$src" "$dst" 2>/dev/null && [ -L "$dst" ]; then
    echo "linked  $dst"
  else
    rm -rf "${dst:?}"
    cp -R "$src" "$dst"
    COPIED=1
    echo "copied  $dst"
  fi
}

for f in "$REPO"/commands/*; do link "$f" "$C/commands/$(basename "$f")"; done
for f in "$REPO"/hooks/*;    do link "$f" "$C/hooks/$(basename "$f")"; done
link "$REPO/scripts"   "$C/second-brain/scripts"
link "$REPO/templates" "$C/second-brain/templates"

esc() { printf '%s' "$1" | sed -e 's/[\\"$`]/\\&/g'; }  # safe inside the double quotes the hooks eval
write_config=1
if [ -e "$CFG" ] && ! confirm "$CFG exists. Overwrite it?"; then write_config=0; KEPT=1; echo "kept    $CFG"; fi
if [ "$write_config" = 1 ]; then
  mkdir -p "$CFG_DIR"
  {
    echo "# claude-second-brain settings (read by the hooks and the slash commands)"
    echo "VAULTS_DIR=\"$(esc "$VAULTS")\""
    echo "MAP_FILE=\"$(esc "$MAP")\""
    echo "SYNC=$SYNC"
    echo "SYNC_REPO=\"$(esc "$SYNC_REPO")\""
    echo "NOTES_LANG=es"
  } > "$CFG"
  echo "wrote   $CFG"
fi

if [ ! -e "$MAP" ]; then
  cat > "$MAP" <<'EOF'
# One line per project: ProjectFolderName|VaultName
# The folder name is matched against the folders of the directory Claude Code starts in.
# VaultName is a folder inside the vaults folder that holds an Inicio.md hub note.
# Example:
# my-app|My App
EOF
  echo "created $MAP (add one line per project)"
fi

[ "$COPIED" = 1 ] && echo "note: symlinks are not permitted here, so files were copied. Re-run this installer after pulling updates."
[ "$KEPT" = 1 ] && echo "note: some existing files were kept. Re-run with --force to replace them."
cat <<EOF

Last step (not done for you): merge this into the "hooks" of ~/.claude/settings.json.

EOF
cat "$REPO/settings-snippet.json"
exit 0
