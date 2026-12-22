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
#   ioc-scan.sh <repo-dir> --base <ref> <sha>...   only files that differ from <ref> (what a pull would add)
#   ioc-scan.sh <repo-dir> --staged     only the files staged for the next commit (fast, for pre-commit)
#
# Exit code: 0 = every target clean, 1 = at least one HIT, 2 = a target could not be read
# (2 wins over 1). Anything non-zero means "not proven clean".
set -u
export LC_ALL=C

repo=${1:?usage: ioc-scan.sh <repo-dir> <ref>... [--worktree]}; shift
[ $# -gt 0 ] || { echo "usage: ioc-scan.sh <repo-dir> <ref>... [--worktree]" >&2; exit 2; }

base=""
if [ "$1" = "--base" ]; then base=${2:-}; shift 2 || exit 2; [ $# -gt 0 ] || exit 2; fi

for tool in git grep awk sed cut tr head sort comm xargs wc mktemp; do
  command -v "$tool" >/dev/null 2>&1 || { echo "UNREAD cannot scan: $tool is missing" >&2; exit 2; }
done

# Git Bash on Windows rewrites arguments that look like paths, which corrupts <sha>:<path> and pathspecs.
if command -v cygpath >/dev/null 2>&1; then
  repo=$(cygpath -m "$repo")
  export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'
fi

g() { git -C "$repo" -c core.quotePath=false -c core.fsmonitor=false -c grep.fallbackToNoIndex=false "$@"; }

EXEC_PATTERN='eval\(|new[[:space:]]+Function|(^|[^A-Za-z0-9_$])Function\(|child_process|spawn\(|execSync|execFile|exec\(|global\[.!.\]|fromCharCode|atob\(|Buffer\.from\([^)]*base64'
FONT_PATTERN='child_process|require\(|eval\(|execSync|spawn\(|process\.'
CONFIG_RE='\.config\.(js|cjs|mjs|ts|cts|mts)$|(^|/)\.(eslintrc|prettierrc|postcssrc|babelrc|stylelintrc|lintstagedrc)(\.(js|cjs|mjs|ts|cts|mts))?$|(^|/)(gulpfile|gruntfile)\.(js|cjs|mjs|ts)$'
FONT_RE='\.(woff2|woff|ttf|otf|eot)$'
RC_RE='(^|/)\.(npmrc|yarnrc|yarnrc\.yml)$'
TASKS_RE='(^|/)\.vscode/tasks\.json$|\.code-workspace$'
NM_RE='(^|/)(node_modules|vendor|\.venv|venv)/'
# Strings a backdoor needs to pull its next command from a public blockchain.
# Split with '' so this file does not match its own pattern.
C2_PATTERN='eth_get''TransactionByHash|getAddress''Transactions|api\.ethpl''orer\.io|ethereum\.public''node\.com|api\.tron''grid\.io|bsc-data''seed|eth_c''all.{0,40}input'
VSCODE_OK_RE='(^|/)\.vscode/(settings|extensions|launch|tasks|keybindings|cspell|c_cpp_properties)\.json$|(^|/)\.vscode/[^/]+\.code-snippets$|(^|/)\.vscode/README(\.md)?$'

TAB=$(printf '\t')
LOADER_RE="($TAB|&|;|\\|) *node +[\"']?([^ ;&|]*/)?(init|api|loader|setup-env)(\\.[cm]?js)?[\"']? *(&|;|\$)|$TAB.*fonts/"

# Prints "<name><TAB><command>" per package.json script from stdin. Exit 3 = no JSON parser here.
# Probed by running: python3 on Windows can be a Microsoft Store stub. -I keeps a json.py planted
# in the repo from being imported.
PARSER=""
for c in python3 python py jq; do
  case "$c" in jq) probe='-n 1' ;; *) probe='-I -c 1' ;; esac
  # shellcheck disable=SC2086
  if "$c" $probe >/dev/null 2>&1 </dev/null; then PARSER=$c; break; fi
done
list_scripts() {
  case "$PARSER" in
    "") return 3 ;;
    jq) (set -o pipefail; jq -r '.scripts | if . == null then {} else . end | to_entries[]
          | [.key, (.value | tostring)] | map(gsub("[[:space:]]+"; " ")) | join("\t")' 2>/dev/null | tr -d '\r') ;;
    *) "$PARSER" -I -c '
import json, sys
scripts = json.loads(sys.stdin.buffer.read()).get("scripts") or {}
for name, command in scripts.items():
    line = "\t".join(" ".join(str(part).split()) for part in (name, command))
    sys.stdout.buffer.write((line + "\n").encode("utf-8", "replace"))
' 2>/dev/null ;;
  esac
}

TMP=$(mktemp "${TMPDIR:-/tmp}/ioc-scan.XXXXXX") || exit 2
trap 'rm -f "$TMP"' EXIT

overall=0
bump() { [ "$1" -gt "$overall" ] && overall=$1; }

# Strip control characters and cap length, so hostile names or content cannot rewrite the
# terminal or smuggle long instructions into an agent's context.
clean_text() { tr -d '\000-\010\013-\037\177' | cut -c1-300; }

has_nul() { [ "$(tr -d '\000' <"$TMP" | wc -c)" -ne "$(wc -c <"$TMP")" ]; }

# $1 label, $2 newline-separated paths, $3 symlink paths, $4 reader, $5 grep target ("" = worktree)
scan() {
  local label=$1 files=$2 links=$3 reader=$4 target=$5 hits=() f s maxlen pat rc

  while IFS= read -r f; do
    [ -n "$f" ] && hits+=("path git had to quote (control, quote or backslash in the name): $f")
  done < <(grep '^"' <<<"$files")

  while IFS= read -r f; do
    [ -n "$f" ] && hits+=("symlink or submodule as an editor folder, font folder or config file: $f")
  done < <(grep -iE "(^|/)(\.vscode|fonts)(/|\$)|$CONFIG_RE|$RC_RE|(^|/)package\.json\$" <<<"$links" | grep -viE "$NM_RE")

  # macOS reads U+017F as s and U+212A as k; Windows drops trailing dots and spaces.
  while IFS= read -r f; do
    [ -n "$f" ] && hits+=("path that the OS reads as another name: $f")
  done < <(grep -iE "$(printf '\305\277|\342\204\252')|(^|/)\.vscode[. ]+(/|\$)" <<<"$files")

  # Attributes that make git write other bytes to disk than the ones scanned here.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ! "$reader" "$f" >"$TMP" 2>/dev/null; then hits+=("unreadable .gitattributes: $f"); continue; fi
    grep -a 'working-tree-encoding=' "$TMP" | grep -qaviE 'working-tree-encoding="?utf-8"?([[:space:]]|$)' \
      && hits+=("git rewrites file content on checkout (working-tree-encoding): $f")
  done < <(grep -iE '(^|/)\.gitattributes$' <<<"$files")
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    "$reader" "$f" 2>/dev/null | head -c 40 | grep -qa '^version https://git-lfs' && hits+=("config stored in git-lfs, real content not visible: $f")
  done < <(grep -iE "$CONFIG_RE|$RC_RE|$TASKS_RE|(^|/)package\.json\$" <<<"$files" | grep -viE "$NM_RE")

  # Editor tasks that run on folder open, and unknown files dropped next to them.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ! "$reader" "$f" >"$TMP" 2>/dev/null; then hits+=("unreadable editor task file: $f"); continue; fi
    if has_nul; then hits+=("editor task file is not plain text: $f"); continue; fi
    # Any runOn except "default" counts, whatever the spacing, comments or \u escapes around it.
    tr -d '[:space:]' <"$TMP" | sed 's/"runOn":"default"//g' | grep -qiE 'runOn|\\u00[2-7]' && hits+=("editor task runs on folder open: $f")
  done < <(grep -iE "$TASKS_RE" <<<"$files")
  s=$(grep -iE '(^|/)\.vscode/' <<<"$files" | grep -viE "$VSCODE_OK_RE")
  [ -n "$s" ] && hits+=("unknown file inside .vscode: $(tr '\n' ' ' <<<"$s")")

  s=$(grep -iE '(^|/)fonts/' <<<"$files" | grep -viE "$NM_RE" \
        | grep -viE '\.(woff2|woff|ttf|otf|eot|svg|css|scss|less|md|txt|json|license|ofl|png|jpe?g|gif|webp|ico)$|/(LICENSE|OFL|README)[^/]*$')
  [ -n "$s" ] && hits+=("non-font file in a fonts folder (payloads hide there): $(tr '\n' ' ' <<<"$s")")

  # JS configs: a loader shows up as a very long line (code pushed off-screen) or an exec primitive.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ! "$reader" "$f" >"$TMP" 2>/dev/null; then hits+=("unreadable config: $f"); continue; fi
    if has_nul; then hits+=("config with a NUL byte: $f"); continue; fi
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
    s=$(list_scripts <"$TMP"); rc=$?
    if [ $rc -eq 3 ]; then hits+=("cannot check $f: install python3 or jq, then run this again"); continue; fi
    s=$(grep -iE "$LOADER_RE" <<<"$s" | cut -f1 | tr '\n' ' ')
    if [ $rc -ne 0 ]; then hits+=("package.json not parseable, treated as hostile: $f")
    elif [ -n "$s" ]; then hits+=("package.json script runs a loader first in $f: $s"); fi
  done < <(grep -iE '(^|/)package\.json$' <<<"$files" | grep -viE "$NM_RE")

  # Package manager rc files that can run code on the next install.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if ! "$reader" "$f" >"$TMP" 2>/dev/null; then hits+=("unreadable rc file: $f"); continue; fi
    grep -qiE 'node-options|onload-script|script-shell|yarnPath|yarn-path' "$TMP" \
      && hits+=("package manager rc file can run code: $f")
  done < <(grep -iE "$RC_RE" <<<"$files" | grep -viE "$NM_RE")

  # Backdoors that fetch their next command from a blockchain, in any source file.
  # -a: a NUL byte or a "-diff" attribute must not hide a source file from the search.
  : >"$TMP"
  if [ -n "$target" ]; then
    s=$(grep -v '^"' <<<"$files" | grep -viE '(^|/)node_modules/|^$' | sed 's/^/:(literal)/' | tr '\n' '\0' | { IFS= read -r -d '' first && { printf '%s\0' "$first"; cat; } | xargs -0 git -C "$repo" -c core.quotePath=false grep -l -a -i -E -e "$C2_PATTERN" "$target" -- 2>"$TMP"; } | sed "s#^$target:##" | head -10)
  else
    s=$(g grep -l -a -i -E -e "$C2_PATTERN" --untracked -- ':(exclude,glob)**/node_modules/**' 2>"$TMP" | head -10)
  fi
  [ -s "$TMP" ] && hits+=("source search failed: $(head -1 "$TMP")")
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
    links=$(awk -F'\t' '$1 ~ /^1[26]0000 /{print $2}' <<<"$staged")
    files=$(printf '%s\n%s\n' "$files" "$(grep '^"' <<<"$changed")" | grep -v '^$' | sort -u)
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
    links=$(awk -F'\t' '$1 ~ /^1[26]0000 /{print $2}' <<<"$tracked" | sort -u)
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
  if [ -n "$base" ] && known=$(g ls-tree -r --full-tree "$base" 2>/dev/null); then
    listing=$(comm -13 <(sort <<<"$known") <(sort <<<"$listing"))
    if [ -z "$listing" ]; then printf 'CLEAN  %s (nothing new)\n' "$ref" | clean_text; continue; fi
  fi
  files=$(cut -f2- <<<"$listing")
  links=$(awk -F'\t' '$1 ~ /^1[26]0000 /{print $2}' <<<"$listing")
  scan "$ref (${_sha:0:9})" "$files" "$links" read_blob "$_sha"
done

exit $overall
