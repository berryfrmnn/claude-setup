#!/usr/bin/env bash
# Installer setting Claude Code. Jalan di macOS, Linux, WSL, dan Windows (Git Bash).
#
# PRINSIP: script ini TIDAK PERNAH menghapus atau menimpa apa pun milikmu.
# Kalau file tujuan sudah ada, versi baru ditulis dengan akhiran ".shared"
# supaya kamu (atau agent Claude) bisa membandingkan dan menggabungkan manual.
# Satu-satunya "rm" di script ini menyasar file sementara buatan script sendiri
# (hasil mktemp), bukan file apa pun di dalam folder Claude-mu.
#
# Pemakaian:
#   bash install.sh                 -> pasang ke ~/.claude (profil utama)
#   bash install.sh ~/.claude-coba  -> pasang ke profil terpisah (nama bebas)

set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/profile"
TARGET="${1:-$HOME/.claude}"
TARGET="${TARGET/#\~/$HOME}"

# File .claude.json ada di luar folder profil kalau memakai ~/.claude,
# tapi ada di DALAM folder profil kalau memakai CLAUDE_CONFIG_DIR custom.
if [ "$TARGET" = "$HOME/.claude" ]; then
  CONFIG_JSON="$HOME/.claude.json"
else
  CONFIG_JSON="$TARGET/.claude.json"
fi

# Platform: menentukan saran perintah pasang dan bentuk path yang ditulis ke file.
case "$(uname -s)" in
  Darwin)               PLATFORM="macos";   PKG="brew install" ;;
  Linux)                PLATFORM="linux";   PKG="sudo apt install"
                        grep -qi microsoft /proc/version 2>/dev/null && PLATFORM="wsl"
                        command -v dnf >/dev/null 2>&1 && PKG="sudo dnf install"
                        command -v pacman >/dev/null 2>&1 && PKG="sudo pacman -S"
                        command -v brew >/dev/null 2>&1 && PKG="brew install" ;;
  MINGW*|MSYS*|CYGWIN*) PLATFORM="windows"; PKG="winget install" ;;
  *)                    PLATFORM="unknown"; PKG="pasang" ;;
esac

# Path yang ditulis ke settings.json dan dokumen. Di Git Bash, /c/Users/... diubah menjadi C:/Users/...
# supaya terbaca oleh bash maupun Node di Windows.
WRITE_DIR="$TARGET"; WRITE_JSON="$CONFIG_JSON"
if [ "$PLATFORM" = "windows" ] && command -v cygpath >/dev/null 2>&1; then
  mkdir -p "$TARGET"
  WRITE_DIR="$(cygpath -m "$TARGET")"; WRITE_JSON="$(cygpath -m "$CONFIG_JSON")"
fi

# File rc tempat alias ditulis, sesuai shell yang dipakai.
case "${SHELL:-}" in
  */zsh)  RC_FILE="~/.zshrc" ;;
  */fish) RC_FILE="~/.config/fish/config.fish" ;;
  *)      RC_FILE="~/.bashrc" ;;
esac

INSTALLED=()
CONFLICTS=()

mkdir -p "$TARGET"

# place <file-sumber> <file-tujuan> [rewrite]
place() {
  local src="$1" dst="$2" rewrite="${3:-no}" tmp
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
      return 0                      # sudah identik, tidak perlu apa-apa
    fi
    cat "$tmp" > "$dst.shared"
    CONFLICTS+=("$dst")
  else
    cat "$tmp" > "$dst"
    INSTALLED+=("$dst")
  fi
  rm -f "$tmp"
}

echo "Memasang setting ke: $TARGET  (platform: $PLATFORM)"
echo

# File yang mengandung path absolut -> perlu rewrite token
place "$SRC/settings.json"         "$TARGET/settings.json"         rewrite
place "$SRC/statusline-command.sh" "$TARGET/statusline-command.sh" rewrite
# Aturan global ada di AGENTS.md supaya harness lain (Codex, Cursor, Copilot) ikut membacanya.
# CLAUDE.md hanya penunjuk yang meng-import AGENTS.md.
place "$SRC/AGENTS.md"             "$TARGET/AGENTS.md"             rewrite
place "$SRC/CLAUDE.md"             "$TARGET/CLAUDE.md"
place "$SRC/RTK.md"                "$TARGET/RTK.md"

# File apa adanya
place "$SRC/settings.local.json"   "$TARGET/settings.local.json"
place "$SRC/mcp-servers.example.json" "$TARGET/mcp-servers.example.json"

# agents: salin per file, dengan rewrite (agent tanpa token tidak berubah)
while IFS= read -r f; do
  place "$f" "$TARGET/agents/${f#"$SRC/agents/"}" rewrite
done < <(find "$SRC/agents" -type f)

# hooks: salin per file, dengan rewrite
while IFS= read -r f; do
  place "$f" "$TARGET/hooks/${f#"$SRC/hooks/"}" rewrite
done < <(find "$SRC/hooks" -type f)

# skills: salin per file
while IFS= read -r f; do
  place "$f" "$TARGET/skills/${f#"$SRC/skills/"}"
done < <(find "$SRC/skills" -type f)

# docs: rincian aturan yang dirujuk AGENTS.md (AGENTS.md dijaga di bawah 500 baris)
while IFS= read -r f; do
  place "$f" "$TARGET/docs/${f#"$SRC/docs/"}" rewrite
done < <(find "$SRC/docs" -type f)

# templates: contoh design brief dan contoh laporan E2E (berisi video dan gambar, disalin apa adanya)
while IFS= read -r f; do
  place "$f" "$TARGET/templates/${f#"$SRC/templates/"}"
done < <(find "$SRC/templates" -type f)

# e2e: perekam video + pembuat laporan. Hanya file .md yang memuat token path.
while IFS= read -r f; do
  case "$f" in
    *.md) place "$f" "$TARGET/e2e/${f#"$SRC/e2e/"}" rewrite ;;
    *)    place "$f" "$TARGET/e2e/${f#"$SRC/e2e/"}" ;;
  esac
done < <(find "$SRC/e2e" -type f -not -path '*/node_modules/*')

# Agent go dan js menulis memori ke folder ini dan menganggapnya sudah ada
mkdir -p "$TARGET/agent-memory/agent-go" "$TARGET/agent-memory/agent-js"

# Pastikan script bisa dieksekusi
chmod +x "$TARGET/statusline-command.sh" 2>/dev/null || true
chmod +x "$TARGET"/statusline-command.sh.shared 2>/dev/null || true
chmod +x "$TARGET"/hooks/*.sh 2>/dev/null || true
chmod +x "$TARGET"/hooks/*.sh.shared 2>/dev/null || true

echo "Terpasang (${#INSTALLED[@]} file):"
if [ "${#INSTALLED[@]}" -eq 0 ]; then echo "  (tidak ada file baru)"; else printf '  %s\n' "${INSTALLED[@]}"; fi
echo
echo "Perlu digabung manual (${#CONFLICTS[@]} file, versi baru ada di *.shared):"
if [ "${#CONFLICTS[@]}" -eq 0 ]; then
  echo "  (tidak ada konflik)"
else
  for c in "${CONFLICTS[@]}"; do echo "  $c  ->  $c.shared"; done
fi
echo

echo "Cek dependency:"
for bin in jq git curl rtk node npx gh; do
  if command -v "$bin" >/dev/null 2>&1; then echo "  ada     $bin"; else echo "  KURANG  $bin  (pasang: $PKG $bin, lihat INSTALL.md bagian Platform)"; fi
done
echo
if [ "$TARGET" != "$HOME/.claude" ]; then
  ALIAS_NAME="$(basename "$TARGET")"          # contoh: .claude-coba
  ALIAS_NAME="${ALIAS_NAME#.claude-}"         # contoh: coba
  [ -z "$ALIAS_NAME" ] && ALIAS_NAME="claude2"
  echo "PENTING: kamu memasang ke profil terpisah, jadi perintah 'claude' biasa TIDAK memakainya."
  echo "Supaya bisa dipanggil, tambahkan sendiri satu baris ini ke $RC_FILE:"
  echo
  echo "    alias $ALIAS_NAME='CLAUDE_CONFIG_DIR=$TARGET claude'"
  echo
  echo "Script ini sengaja tidak mengubah file itu. Setelah ditambahkan,"
  echo "buka terminal baru atau jalankan: source $RC_FILE"
  echo
fi
echo "Pengaman git: hook 'guard-git-push.sh' terpasang dan akan menolak force push"
echo "serta push langsung ke branch terlindungi. Hook baru terbaca setelah Claude Code"
echo "di-restart. Kalau kamu SUDAH punya blok \"hooks\" sendiri di settings.json, file"
echo "baru ada di settings.json.shared dan blok itu perlu kamu gabung manual."
echo
echo "rtk: hook 'rtk hook claude' meringkas output command supaya hemat token. Kalau rtk"
echo "belum terpasang, pasang dulu (lihat INSTALL.md bagian Platform). Tanpa rtk, hook itu gagal di setiap"
echo "perintah Bash."
echo
# Plugin: dipasang langsung supaya user tinggal restart Claude Code. superpowers wajib (dipakai untuk
# brainstorming design brief dan kerja subagent). Yang sudah terpasang dilewati.
PLUGINS_FAILED=()
if command -v claude >/dev/null 2>&1; then
  echo "Memasang plugin (butuh internet):"
  export CLAUDE_CONFIG_DIR="$TARGET"
  [ "$TARGET" = "$HOME/.claude" ] && unset CLAUDE_CONFIG_DIR
  for m in anthropics/claude-plugins-official cathrynlavery/diagram-design DietrichGebert/ponytail; do
    claude plugin marketplace add "$m" >/dev/null 2>&1 || true   # gagal di sini biasanya berarti sudah terdaftar
  done
  INSTALLED_PLUGINS="$(claude plugin list 2>/dev/null || true)"
  for p in superpowers@claude-plugins-official frontend-design@claude-plugins-official code-simplifier@claude-plugins-official diagram-design@diagram-design ponytail@ponytail; do
    if printf '%s' "$INSTALLED_PLUGINS" | grep -q "$p"; then
      echo "  ada     $p"
    elif claude plugin install "$p" >/dev/null 2>&1; then
      echo "  pasang  $p"
    else
      echo "  GAGAL   $p"
      PLUGINS_FAILED+=("$p")
    fi
  done
  unset CLAUDE_CONFIG_DIR
  if [ "${#PLUGINS_FAILED[@]}" -gt 0 ]; then
    echo "  Pasang ulang yang gagal dengan: claude plugin install <nama>"
  fi
else
  echo "Plugin: perintah 'claude' tidak ditemukan, plugin belum dipasang."
fi
echo

# Perekam E2E butuh paket playwright. Browser tidak diunduh: perekam memakai Google Chrome yang sudah terpasang.
if command -v npm >/dev/null 2>&1; then
  if [ -d "$TARGET/e2e/node_modules/playwright" ]; then
    echo "Perekam E2E: playwright sudah terpasang."
  elif (cd "$TARGET/e2e" && npm install --silent >/dev/null 2>&1); then
    echo "Perekam E2E: playwright terpasang di $TARGET/e2e."
  else
    echo "Perekam E2E: GAGAL memasang playwright. Jalankan sendiri: cd $TARGET/e2e && npm install"
  fi
else
  echo "Perekam E2E: npm tidak ada. Pasang Node.js, lalu: cd $TARGET/e2e && npm install"
fi
echo
echo "Selesai. MCP server (chrome-devtools dan playwright wajib) dipasang lewat langkah di INSTALL.md,"
echo "daftarnya ada di mcp-servers.example.json."
