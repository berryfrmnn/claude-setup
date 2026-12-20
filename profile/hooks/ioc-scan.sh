#!/usr/bin/env bash
# Scan git commits (or a working tree) for supply-chain malware that hides in repositories:
# editor tasks that run on folder open, fake fonts, obfuscated JS configs, package.json loaders,
# and Python backdoors that fetch commands from a blockchain.
#
# Reads git blobs and files only. Never checks out, never runs node or npm, never opens an
# editor, and never lets repo content pick a program to run (no textconv, filters, fsmonitor,
# or pager). Safe to point at a poisoned commit.
#
# Usage:
#   ioc-scan.sh <repo-dir> <ref-or-sha> [<ref-or-sha> ...] [--worktree]
#   ioc-scan.sh <repo-dir> --staged     only the files staged for the next commit (fast, for pre-commit)
#
# Exit code: 0 = every target clean, 1 = at least one HIT, 2 = a target could not be read
# (2 wins over 1). Anything non-zero means "not proven clean".
set -u
export LC_ALL=C

repo=${1:?usage: ioc-scan.sh <repo-dir> <ref>... [--worktree]}; shift
[ $# -gt 0 ] || { echo "usage: ioc-scan.sh <repo-dir> <ref>... [--worktree]" >&2; exit 2; }

g() { git -C "$repo" -c core.quotePath=false -c core.fsmonitor=false -c grep.fallbackToNoIndex=false "$@"; }

EXEC_PATTERN='eval\(|new[[:space:]]+Function|(^|[^A-Za-z0-9_$])Function\(|child_process|spawn\(|execSync|execFile|exec\(|global\[.!.\]|fromCharCode|atob\(|Buffer\.from\([^)]*base64'
FONT_PATTERN='child_process|require\(|eval\(|execSync|spawn\(|process\.'
CONFIG_RE='\.config\.(js|cjs|mjs|ts|cts|mts)$|(^|/)\.(eslintrc|prettierrc|postcssrc|babelrc|stylelintrc|lintstagedrc)(\.(js|cjs|mjs|ts|cts|mts))?$|(^|/)(gulpfile|gruntfile)\.(js|cjs|mjs|ts)$'
FONT_RE='\.(woff2|woff|ttf|otf|eot)$'
NM_RE='(^|/)(node_modules|vendor|\.venv|venv)/'
# Strings a backdoor needs to pull its next command from a public blockchain.
# Split with '' so this file does not match its own pattern.
C2_PATTERN='eth_get''TransactionByHash|getAddress''Transactions|api\.ethpl''orer\.io|ethereum\.public''node\.com|api\.tron''grid\.io|bsc-data''seed|eth_c''all.{0,40}input'
VSCODE_OK_RE='(^|/)\.vscode/(settings|extensions|launch|tasks|keybindings|cspell|c_cpp_properties)\.json$|(^|/)\.vscode/[^/]+\.code-snippets$|(^|/)\.vscode/README(\.md)?$'

TMP=$(mktemp "${TMPDIR:-/tmp}/ioc-scan.XXXXXX") || exit 2
trap 'rm -f "$TMP"' EXIT

overall=0
bump() { [ "$1" -gt "$overall" ] && overall=$1; }

# Strip control characters and cap length, so hostile names or content cannot rewrite the
# terminal or smuggle long instructions into an agent's context.
clean_text() { tr -d '\000-\010\013-\037\177' | cut -c1-300; }

# $1 label, $2 newline-separated paths, $3 symlink paths, $4 reader, $5 grep target ("" = worktree)
scan() {
  local label=$1 files=$2 links=$3 reader=$4 target=$5 hits=() f s maxlen pat rc

  while IFS= read -r f; do
    [ -n "$f" ] && hits+=("path git had to quote (control, quote or backslash in the name): $f")
  done < <(grep '^"' <<<"$files")

  while IFS= read -r f; do
    [ -n "$f" ] && hits+=("symlink into an editor or font folder: $f")
  done < <(grep -iE '(^|/)(\.vscode|fonts)(/|$)' <<<"$links")

  # Editor tasks that run on folder open, and unknown files dropped next to them.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ! "$reader" "$f" >"$TMP" 2>/dev/null; then hits+=("unreadable editor task file: $f"); continue; fi
    grep -qiE '"runOn"[[:space:]]*:[[:space:]]*"folderOpen"' "$TMP" && hits+=("editor task runs on folder open: $f")
  done < <(grep -iE '(^|/)\.vscode/tasks\.json$' <<<"$files")
  s=$(grep -iE '(^|/)\.vscode/' <<<"$files" | grep -viE "$VSCODE_OK_RE")
  [ -n "$s" ] && hits+=("unknown file inside .vscode: $(tr '\n' ' ' <<<"$s")")

  s=$(grep -iE '(^|/)fonts/' <<<"$files" | grep -viE "$NM_RE" \
        | grep -viE '\.(woff2|woff|ttf|otf|eot|svg|css|scss|less|md|txt|json|license|ofl|png|jpe?g|gif|webp|ico)$|/(LICENSE|OFL|README)[^/]*$')
  [ -n "$s" ] && hits+=("non-font file in a fonts folder (payloads hide there): $(tr '\n' ' ' <<<"$s")")

  # JS configs: a loader shows up as a very long line (code pushed off-screen) or an exec primitive.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ! "$reader" "$f" >"$TMP" 2>/dev/null; then hits+=("unreadable config: $f"); continue; fi
    maxlen=$(awk '{ if (length($0)>m) m=length($0) } END {print m+0}' "$TMP")
    pat=$(grep -cE "$EXEC_PATTERN" "$TMP")
    case "$maxlen$pat" in ''|*[!0-9]*) hits+=("could not measure config: $f"); continue;; esac
    if [ "$maxlen" -gt 400 ] || [ "$pat" -gt 0 ]; then
      hits+=("suspicious config: $f (longest line $maxlen chars, exec patterns $pat)")
    fi
  done < <(grep -iE "$CONFIG_RE" <<<"$files" | grep -viE "$NM_RE")

  # Fonts: real ones are compressed binary.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ! "$reader" "$f" >"$TMP" 2>/dev/null; then hits+=("unreadable font: $f"); continue; fi
    if [ "$(tr -d '\011\012\015\040-\176' <"$TMP" | head -c 1 | wc -c | tr -d ' ')" = "0" ]; then
      hits+=("fake font (plain text, real fonts are binary): $f"); continue
    fi
    case "$f" in
      *.[wW][oO][fF][fF]2) [ "$(head -c 4 "$TMP")" = "wOF2" ] || { hits+=("fake font (no woff2 magic): $f"); continue; } ;;
    esac
    grep -qaE "$FONT_PATTERN" "$TMP" && hits+=("font contains JS primitives: $f")
  done < <(grep -iE "$FONT_RE" <<<"$files" | grep -viE "$NM_RE")

  # package.json scripts that run a loader before the real command (`node init && vite`).
  # Parsed as JSON: keys can be split across lines or written as \u escapes.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ! "$reader" "$f" >"$TMP" 2>/dev/null; then hits+=("unreadable package.json: $f"); continue; fi
    s=$(python3 - "$TMP" 2>&1 <<'PY'
import json, re, sys
loader = re.compile(r"(^|&&|;|\|\|)\s*node\s+(\./)?([\w.-]+/)*(init|api|loader|setup-env)(\.c?js)?\s*(&&|;|$)|fonts/", re.I)
with open(sys.argv[1], "rb") as fh:
    data = json.load(fh)
scripts = data.get("scripts") or {}
print(" ".join(sorted(k for k, v in scripts.items() if loader.search(str(v)))))
PY
)
    rc=$?
    if [ $rc -ne 0 ]; then hits+=("package.json not parseable, treated as hostile: $f")
    elif [ -n "$s" ]; then hits+=("package.json script runs a loader first in $f: $s"); fi
  done < <(grep -iE '(^|/)package\.json$' <<<"$files" | grep -viE "$NM_RE")

  # Package manager rc files that can run code on the next install.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ! "$reader" "$f" >"$TMP" 2>/dev/null; then hits+=("unreadable rc file: $f"); continue; fi
    grep -qiE 'node-options|onload-script|script-shell|yarnPath|yarn-path' "$TMP" \
      && hits+=("package manager rc file can run code: $f")
  done < <(grep -iE '(^|/)\.(npmrc|yarnrc|yarnrc\.yml)$' <<<"$files" | grep -viE "$NM_RE")

  # Backdoors that fetch their next command from a blockchain, in any source file.
  if [ "$target" = "--cached" ]; then
    s=$(printf '%s\n' "$files" | sed 's/^/:(literal)/' | tr '\n' '\0' | xargs -0 git -C "$repo" -c core.quotePath=false grep --cached -l -I -i -E "$C2_PATTERN" -- 2>/dev/null | head -10)
  elif [ -n "$target" ]; then
    s=$(g grep -l -I -i -E "$C2_PATTERN" "$target" -- ':(exclude,glob)**/node_modules/**' ':(exclude,glob)**/vendor/**' 2>/dev/null | sed "s#^$target:##" | head -10)
  else
    s=$(g grep -l -I -i -E "$C2_PATTERN" --untracked -- ':(exclude,glob)**/node_modules/**' ':(exclude,glob)**/vendor/**' 2>/dev/null | head -10)
  fi
  [ -n "$s" ] && hits+=("code that reads commands from a blockchain: $(tr '\n' ' ' <<<"$s")")

  if [ ${#hits[@]} -eq 0 ]; then
    printf 'CLEAN  %s\n' "$label" | clean_text
  else
    printf 'HIT    %s\n' "$label" | clean_text
    printf '%s\n' "${hits[@]}" | clean_text | sed 's/^/         - /'
    bump 1
  fi
}

read_blob() { g cat-file blob "$_sha:$1"; }
read_index() { g cat-file blob ":$1"; }

# Refuses symlinks, devices and fifos: `cat` on /dev/stdin or /dev/zero hangs or eats input.
read_file() { local p="$repo/$1"; [ -f "$p" ] && [ ! -L "$p" ] && cat -- "$p" </dev/null; }

for ref in "$@"; do
  if [ "$ref" = "--staged" ]; then
    if ! changed=$(g diff --cached --name-only --diff-filter=ACMRT); then echo "UNREAD staged files in $repo"; bump 2; continue; fi
    if [ -z "$changed" ]; then printf 'CLEAN  staged files in %s (none)\n' "$repo" | clean_text; continue; fi
    staged=$(printf '%s\n' "$changed" | sed 's/^/:(literal)/' | tr '\n' '\0' | xargs -0 git -C "$repo" -c core.quotePath=false ls-files -s --)
    files=$(cut -f2- <<<"$staged")
    links=$(awk -F'\t' '$1 ~ /^120000 /{print $2}' <<<"$staged")
    if [ -z "$files" ]; then printf 'CLEAN  staged files in %s (none)\n' "$repo" | clean_text; continue; fi
    scan "staged files in $repo" "$files" "$links" read_index "--cached"
    continue
  fi
  if [ "$ref" = "--worktree" ]; then
    if ! tracked=$(g ls-files -s); then echo "UNREAD worktree $repo"; bump 2; continue; fi
    untracked=$(g ls-files --others --exclude-standard) || { echo "UNREAD worktree $repo"; bump 2; continue; }
    # .vscode/ and fonts/ are often gitignored, so list them from disk too.
    hot=$(cd "$repo" && for d in .vscode public/fonts; do
        { [ -e "$d" ] || [ -L "$d" ]; } && [ -d "$d" ] && [ ! -L "$d" ] && find "$d" -mindepth 1 -type f 2>/dev/null
      done)
    files=$(printf '%s\n%s\n%s\n' "$(cut -f2- <<<"$tracked")" "$untracked" "$hot" | grep -v '^$' | sort -u)
    links=$(awk -F'\t' '$1 ~ /^120000 /{print $2}' <<<"$tracked" | sort -u)
    scan "worktree $repo" "$files" "$links" read_file ""
    continue
  fi

  if ! _sha=$(g rev-parse --verify --quiet "$ref^{commit}"); then
    echo "UNREAD $ref (not a commit in the local object store)" | clean_text
    bump 2; continue
  fi
  if ! listing=$(g ls-tree -r --full-tree "$_sha"); then
    echo "UNREAD $ref: tree not readable" | clean_text
    bump 2; continue
  fi
  files=$(cut -f2- <<<"$listing")
  links=$(awk -F'\t' '$1 ~ /^120000 /{print $2}' <<<"$listing")
  scan "$ref (${_sha:0:9})" "$files" "$links" read_blob "$_sha"
done

exit $overall
