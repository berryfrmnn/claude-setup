#!/usr/bin/env bash
# Claude Code setup installer. Runs on macOS, Linux, WSL, and Windows (Git Bash).
#
# It never deletes or overwrites a file you own. When a target file already exists with different
# content, the new version is written next to it as "<file>.shared" for a manual merge.
#
# Usage:
#   bash install.sh                 -> install into ~/.claude (main profile)
#   bash install.sh ~/.claude-work  -> install into a separate profile (any name)

set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/profile"
TARGET="${1:-$HOME/.claude}"
TARGET="${TARGET/#\~/$HOME}"

# .claude.json sits outside the profile folder for ~/.claude, inside it for a custom CLAUDE_CONFIG_DIR.
if [ "$TARGET" = "$HOME/.claude" ]; then
  CONFIG_JSON="$HOME/.claude.json"
else
  CONFIG_JSON="$TARGET/.claude.json"
fi

# Platform decides the install hint and the path form written into files.
case "$(uname -s)" in
  Darwin)               PLATFORM="macos";   PKG="brew install" ;;
  Linux)                PLATFORM="linux";   PKG="sudo apt install"
                        grep -qi microsoft /proc/version 2>/dev/null && PLATFORM="wsl"
                        command -v dnf >/dev/null 2>&1 && PKG="sudo dnf install"
                        command -v pacman >/dev/null 2>&1 && PKG="sudo pacman -S"
                        command -v brew >/dev/null 2>&1 && PKG="brew install" ;;
  MINGW*|MSYS*|CYGWIN*) PLATFORM="windows"; PKG="winget install" ;;
  *)                    PLATFORM="unknown"; PKG="install" ;;
esac

# On Git Bash, /c/Users/... becomes C:/Users/... so both bash and Node can read the written paths.
WRITE_DIR="$TARGET"; WRITE_JSON="$CONFIG_JSON"
if [ "$PLATFORM" = "windows" ] && command -v cygpath >/dev/null 2>&1; then
  mkdir -p "$TARGET"
  WRITE_DIR="$(cygpath -m "$TARGET")"; WRITE_JSON="$(cygpath -m "$CONFIG_JSON")"
fi

# The rc file an alias would go into, by shell.
case "${SHELL:-}" in
  */zsh)  RC_FILE="~/.zshrc" ;;
  */fish) RC_FILE="~/.config/fish/config.fish" ;;
  *)      RC_FILE="~/.bashrc" ;;
esac

INSTALLED=()
CONFLICTS=()
REPLACED=()
STAMP="$(date +%Y%m%d)"

mkdir -p "$TARGET"

# place <source-file> <target-file> [rewrite] [owned]
# owned: docs, templates, e2e belong to the package, so a changed copy is backed up and replaced, never merged.
place() {
  local src="$1" dst="$2" rewrite="${3:-no}" owned="${4:-no}" tmp
  mkdir -p "$(dirname "$dst")"

  tmp="$(mktemp)"
  if [ "$rewrite" = "rewrite" ]; then
    sed -e "s|__CONFIG_DIR__|$WRITE_DIR|g" -e "s|__CONFIG_JSON__|$WRITE_JSON|g" "$src" > "$tmp"
  else
    cat "$src" > "$tmp"
  fi

  if [ -e "$dst" ]; then
    if cmp -s "$tmp" "$dst"; then
      rm -f "$tmp"
      return 0                      # identical, nothing to do
    fi
    if [ "$owned" = "owned" ]; then
      cp -p "$dst" "$dst.bak-$STAMP"
      cat "$tmp" > "$dst"
      REPLACED+=("$dst")
    else
      cat "$tmp" > "$dst.shared"
      CONFLICTS+=("$dst")
    fi
  else
    cat "$tmp" > "$dst"
    INSTALLED+=("$dst")
  fi
  rm -f "$tmp"
}

echo "Installing into: $TARGET  (platform: $PLATFORM)"
echo

# Files holding absolute paths need the token rewrite.
place "$SRC/settings.json"         "$TARGET/settings.json"         rewrite
place "$SRC/statusline-command.sh" "$TARGET/statusline-command.sh" rewrite
# Global rules live in AGENTS.md so other harnesses read them too; CLAUDE.md only imports it.
place "$SRC/AGENTS.md"             "$TARGET/AGENTS.md"             rewrite
place "$SRC/CLAUDE.md"             "$TARGET/CLAUDE.md"
place "$SRC/RTK.md"                "$TARGET/RTK.md"

place "$SRC/settings.local.json"   "$TARGET/settings.local.json"
place "$SRC/mcp-servers.example.json" "$TARGET/mcp-servers.example.json"

while IFS= read -r f; do
  place "$f" "$TARGET/agents/${f#"$SRC/agents/"}" rewrite
done < <(find "$SRC/agents" -type f)

while IFS= read -r f; do
  place "$f" "$TARGET/hooks/${f#"$SRC/hooks/"}" rewrite
done < <(find "$SRC/hooks" -type f)

while IFS= read -r f; do
  place "$f" "$TARGET/skills/${f#"$SRC/skills/"}"
done < <(find "$SRC/skills" -type f)

# docs: rule detail that AGENTS.md points to.
while IFS= read -r f; do
  place "$f" "$TARGET/docs/${f#"$SRC/docs/"}" rewrite owned
done < <(find "$SRC/docs" -type f)

# templates hold video and images, so they are copied as is.
while IFS= read -r f; do
  place "$f" "$TARGET/templates/${f#"$SRC/templates/"}" no owned
done < <(find "$SRC/templates" -type f)

# git-hooks: global hooks that scan for malware before every push and chain to each repo's own hooks.
while IFS= read -r f; do
  place "$f" "$TARGET/git-hooks/${f#"$SRC/git-hooks/"}" no owned
done < <(find "$SRC/git-hooks" -type f)
chmod +x "$TARGET"/git-hooks/* "$TARGET"/hooks/*.sh 2>/dev/null || true

# e2e: only the .md files carry path tokens.
while IFS= read -r f; do
  case "$f" in
    *.md) place "$f" "$TARGET/e2e/${f#"$SRC/e2e/"}" rewrite owned ;;
    *)    place "$f" "$TARGET/e2e/${f#"$SRC/e2e/"}" no owned ;;
  esac
done < <(find "$SRC/e2e" -type f -not -path '*/node_modules/*')

# The go and js agents write memory here and expect the folders to exist.
mkdir -p "$TARGET/agent-memory/agent-go" "$TARGET/agent-memory/agent-js"

chmod +x "$TARGET/statusline-command.sh" 2>/dev/null || true
chmod +x "$TARGET"/statusline-command.sh.shared 2>/dev/null || true
chmod +x "$TARGET"/hooks/*.sh 2>/dev/null || true
chmod +x "$TARGET"/hooks/*.sh.shared 2>/dev/null || true

echo "Installed: ${#INSTALLED[@]} new files."
echo
if [ ${#REPLACED[@]} -gt 0 ]; then
  echo "Updated to the package version (${#REPLACED[@]} files in docs/, templates/, e2e/; the old copy is <file>.bak-$STAMP)."
  echo
fi
echo "Need a manual merge (${#CONFLICTS[@]} files, the new version is in *.shared):"
if [ "${#CONFLICTS[@]}" -eq 0 ]; then
  echo "  (no conflicts)"
else
  for c in "${CONFLICTS[@]}"; do echo "  $c  ->  $c.shared"; done
fi
echo

echo "Dependency check:"
for bin in jq git curl rtk node npx gh; do
  if command -v "$bin" >/dev/null 2>&1; then echo "  found    $bin"; else echo "  MISSING  $bin  (install: $PKG $bin, see INSTALL.md section Platform)"; fi
done
echo
if [ "$TARGET" != "$HOME/.claude" ]; then
  ALIAS_NAME="$(basename "$TARGET")"          # e.g. .claude-work
  ALIAS_NAME="${ALIAS_NAME#.claude-}"         # e.g. work
  [ -z "$ALIAS_NAME" ] && ALIAS_NAME="claude2"
  echo "IMPORTANT: this is a separate profile, so the plain 'claude' command does NOT use it."
  echo "To call it, add this line to $RC_FILE yourself:"
  echo
  echo "    alias $ALIAS_NAME='CLAUDE_CONFIG_DIR=$TARGET claude'"
  echo
  echo "This script does not edit that file. Afterwards open a new terminal or run: source $RC_FILE"
  echo
fi
echo "Git guard: the 'guard-git-push.sh' hook is installed and rejects force pushes and direct"
echo "pushes to protected branches. Hooks are read after Claude Code restarts. If you already had"
echo "your own \"hooks\" block in settings.json, the new file is settings.json.shared and that block"
echo "needs a manual merge."
echo
echo "rtk: the 'rtk hook claude' hook condenses command output to save tokens. If rtk is missing,"
echo "install it first (see INSTALL.md section Platform). Without rtk the hook fails on every Bash command."
echo
# Plugins are installed here so the user only has to restart Claude Code. superpowers is required
# (design brief brainstorming, subagent work). Already installed ones are skipped.
PLUGINS_FAILED=()
if command -v claude >/dev/null 2>&1; then
  echo "Installing plugins (needs internet):"
  export CLAUDE_CONFIG_DIR="$TARGET"
  [ "$TARGET" = "$HOME/.claude" ] && unset CLAUDE_CONFIG_DIR
  for m in anthropics/claude-plugins-official cathrynlavery/diagram-design DietrichGebert/ponytail emilkowalski/skills pbakaus/impeccable; do
    claude plugin marketplace add "$m" >/dev/null 2>&1 || true   # a failure here usually means it is already added
  done
  INSTALLED_PLUGINS="$(claude plugin list 2>/dev/null || true)"
  for p in superpowers@claude-plugins-official frontend-design@claude-plugins-official code-simplifier@claude-plugins-official diagram-design@diagram-design ponytail@ponytail emil@emilkowalski impeccable@impeccable; do
    if printf '%s' "$INSTALLED_PLUGINS" | grep -q "$p"; then
      echo "  present    $p"
    elif claude plugin install "$p" >/dev/null 2>&1; then
      echo "  installed  $p"
    else
      echo "  FAILED     $p"
      PLUGINS_FAILED+=("$p")
    fi
  done
  unset CLAUDE_CONFIG_DIR
  if [ "${#PLUGINS_FAILED[@]}" -gt 0 ]; then
    echo "  Retry the failed ones with: claude plugin install <name>"
  fi
else
  echo "Plugins: the 'claude' command was not found, plugins are not installed."
fi
echo

# generate-icons is a third-party skill kept in its own repository, so it is cloned, not vendored.
if [ -d "$TARGET/skills/generate-icons" ]; then
  echo "Skill generate-icons: already present."
elif git clone --quiet --depth 1 https://github.com/sergiobanhos/generate-icons "$TARGET/skills/generate-icons" 2>/dev/null; then
  echo "Skill generate-icons: installed in $TARGET/skills/generate-icons."
else
  echo "Skill generate-icons: FAILED to clone. Run it yourself: git clone https://github.com/sergiobanhos/generate-icons $TARGET/skills/generate-icons"
fi
echo

# Every git push on this machine is scanned first, by people and agents alike.
current_hooks=$(git config --global --get core.hooksPath 2>/dev/null || true)
if [ -z "$current_hooks" ]; then
  git config --global core.hooksPath "$WRITE_DIR/git-hooks" && echo "Git hooks: core.hooksPath set to $WRITE_DIR/git-hooks (malware scan before every push)."
elif [ "$current_hooks" = "$WRITE_DIR/git-hooks" ]; then
  echo "Git hooks: already active."
else
  echo "Git hooks: NOT set. core.hooksPath already points to $current_hooks; INSTALL.md question 6 decides."
fi
echo

# The E2E recorder needs the playwright package. No browser download: it uses the installed Google Chrome.
if command -v npm >/dev/null 2>&1; then
  if [ -d "$TARGET/e2e/node_modules/playwright" ]; then
    echo "E2E recorder: playwright is already installed."
  elif (cd "$TARGET/e2e" && npm install --silent >/dev/null 2>&1); then
    echo "E2E recorder: playwright installed in $TARGET/e2e."
  else
    echo "E2E recorder: FAILED to install playwright. Run it yourself: cd $TARGET/e2e && npm install"
  fi
else
  echo "E2E recorder: npm not found. Install Node.js, then: cd $TARGET/e2e && npm install"
fi
echo
echo "Done. MCP servers (chrome-devtools and playwright are required) are installed through the steps"
echo "in INSTALL.md; the list is in mcp-servers.example.json."
