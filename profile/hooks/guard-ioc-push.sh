#!/usr/bin/env bash
# guard-ioc-push.sh: a PreToolUse hook for Claude Code.
# Before an agent runs `git push`, it scans the commit being pushed for malware signs
# (hooks/ioc-scan.sh) and blocks the command on a hit. It also blocks `--no-verify`, which would
# skip the global git pre-push hook that does the same scan for pushes typed by people.
set -u
here=$(cd "$(dirname "$0")" && pwd)

if ! command -v jq >/dev/null 2>&1; then
  echo "[guard-ioc-push] WARNING: jq is not installed, the malware scan before push is NOT ACTIVE." >&2
  exit 0
fi

INPUT=$(cat)
CMD=$(jq -r '.tool_input.command // empty' <<<"$INPUT" 2>/dev/null | tr -d '\r')
HOOK_CWD=$(jq -r '.cwd // empty' <<<"$INPUT" 2>/dev/null | tr -d '\r')
CMD=${CMD//$'\\\n'/ }
case "$CMD" in *git*push*) ;; *) exit 0 ;; esac

if grep -qiE '(^|[[:space:]])--no-v|core\.hooksPath' <<<"$(grep -oE 'git[^;&|]*push[^;&|]*' <<<"$CMD")"; then
  echo "Blocked: git push with --no-verify or its own core.hooksPath skips the malware scan. Push without it." >&2
  exit 2
fi

# Work out the repository: `git -C <dir>`, else the last `cd <dir>` before the push, else the cwd.
dir=$(grep -oE 'git[[:space:]]+-C[[:space:]]+[^[:space:];&|]+' <<<"$CMD" | tail -1 | awk '{print $3}')
[ -z "$dir" ] && dir=$(grep -oE '(^|[;&|][[:space:]]*)cd[[:space:]]+[^[:space:];&|]+' <<<"$CMD" | tail -1 | awk '{print $NF}')
dir=${dir:-$HOOK_CWD}
dir=${dir/#\~/$HOME}
case "$dir" in /*|[A-Za-z]:*) ;; *) dir="${HOOK_CWD:-$PWD}/$dir" ;; esac
dir=${dir%\"}; dir=${dir#\"}; dir=${dir%\'}; dir=${dir#\'}
repo=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0

out=$("$BASH" "$here/ioc-scan.sh" "$repo" HEAD 2>&1); rc=$?
if [ $rc -ne 0 ]; then
  printf '%s\n' "$out" >&2
  echo "Blocked: HEAD of $repo carries malware signs (scan exit $rc). Do not push, run npm, or open it in an editor. Report it to the user." >&2
  exit 2
fi
exit 0
