#!/usr/bin/env bash
# guard-git-push.sh
#
# A PreToolUse hook for Claude Code. It rejects three things before the command runs:
#   1. Force pushes in any form (-f, --force, --force-with-lease, a +branch refspec)
#   2. Any push aimed at a protected branch (main, master, develop, dev, staging,
#      production), including a bare `git push` while sitting on one of them
#   3. Deleting a protected branch on the remote (--delete, or a :branch refspec)
#
# Why this exists: the "no force pushing" rule in CLAUDE.md is an instruction to the
# model, not a barrier. A model can ignore it, and the riskiest moment is auto mode
# when nobody is watching. This hook is what actually stops it.
#
# This is a local safeguard, not a replacement for server-side branch protection. If
# the repo lives on GitHub or GitLab, turn branch protection on there too. That is the
# only layer nobody can work around from any machine.
#
# To change the branch list: set CLAUDE_PROTECTED_BRANCHES, space separated. Example:
#   export CLAUDE_PROTECTED_BRANCHES="main master release trunk"

PROTECTED_DEFAULT="main master develop dev staging production"
read -r -a PROTECTED <<<"${CLAUDE_PROTECTED_BRANCHES:-$PROTECTED_DEFAULT}"

# Without jq this hook cannot read the payload. Fail open so the user's Bash tool does
# not die with it, but be loud so it is obvious the safeguard is currently inactive.
if ! command -v jq >/dev/null 2>&1; then
  echo "[guard-git-push] WARNING: jq is not installed, force-push protection is NOT ACTIVE. Install jq with your package manager (brew, apt, dnf, winget)" >&2
  exit 0
fi

INPUT=$(cat)
CMD=$(jq -r '.tool_input.command // empty' <<<"$INPUT" 2>/dev/null | tr -d '\r')
HOOK_CWD=$(jq -r '.cwd // empty' <<<"$INPUT" 2>/dev/null | tr -d '\r')
[ -z "$CMD" ] && exit 0

# Fast filter: the vast majority of commands never touch git push at all.
case "$CMD" in
*git*push*) ;;
*) exit 0 ;;
esac

REASON=""

is_protected() {
  local b="$1" p
  [ -z "$b" ] && return 1
  b="${b#refs/heads/}"
  for p in "${PROTECTED[@]}"; do
    [ "$b" = "$p" ] && return 0
  done
  return 1
}

# Split compound commands (&&, ||, ;, |, newline) into separate segments, so that
# `cd x && git push -f` is still caught.
analyze_segment() {
  local seg="$1"
  local -a tok
  read -r -a tok <<<"$seg"
  [ "${#tok[@]}" -eq 0 ] && return 0

  # Skip segments that only print text rather than running git.
  case "${tok[0]}" in
  echo | printf | cat | grep | rg | sed | awk | '#') return 0 ;;
  esac

  # Find the `git` token
  local i=0 gi=-1
  for ((i = 0; i < ${#tok[@]}; i++)); do
    case "${tok[$i]}" in
    git | /*/git) gi=$i; break ;;
    esac
  done
  [ "$gi" -lt 0 ] && return 0

  # Skip git's global options to find the subcommand. Also capture `git -C <path>`.
  local j=$((gi + 1)) sub="" repo_dir=""
  while [ "$j" -lt "${#tok[@]}" ]; do
    case "${tok[$j]}" in
    -C)
      repo_dir="${tok[$((j + 1))]}"; j=$((j + 2)); continue ;;
    -c)
      j=$((j + 2)); continue ;;
    --git-dir=* | --work-tree=* | --namespace=* | --exec-path=*)
      j=$((j + 1)); continue ;;
    -p | --paginate | --no-pager | --bare | --no-replace-objects)
      j=$((j + 1)); continue ;;
    -*)
      j=$((j + 1)); continue ;;
    *)
      sub="${tok[$j]}"; break ;;
    esac
  done
  [ "$sub" != "push" ] && return 0

  # Dissect the push arguments
  local force=0 delete=0 k has_refspec=0
  local -a refspecs=()
  local remote_seen=0
  for ((k = j + 1; k < ${#tok[@]}; k++)); do
    local a="${tok[$k]}"
    case "$a" in
    -f | --force | --force-with-lease | --force-with-lease=* | --force-if-includes)
      force=1 ;;
    --delete | -d)
      delete=1 ;;
    --repo=* | -o | --push-option=* | --receive-pack=* | --exec=*)
      : ;;
    -*)
      : ;;
    *)
      # The first positional argument is the remote, the rest are refspecs.
      if [ "$remote_seen" -eq 0 ]; then
        remote_seen=1
      else
        refspecs+=("$a"); has_refspec=1
      fi
      ;;
    esac
  done

  # Force push: rejected everywhere, per the rule in CLAUDE.md.
  if [ "$force" -eq 1 ]; then
    REASON="Force push blocked. The command was: '$seg'. Rewriting history that has already been pushed can permanently erase other people's commits. If the situation genuinely requires it, ask the user for explicit permission first and explain the risk, do not run it yourself."
    return 1
  fi

  # Work out the destination branch
  local target="" r
  if [ "$has_refspec" -eq 1 ]; then
    for r in "${refspecs[@]}"; do
      # A leading + is also a force marker
      if [ "${r:0:1}" = "+" ]; then
        REASON="Force push blocked. The command was: '$seg'. A refspec starting with '+' forces an overwrite, which is just as dangerous as --force."
        return 1
      fi
      # :branch means deleting the branch on the remote
      if [ "${r:0:1}" = ":" ]; then
        target="${r#:}"
        if is_protected "$target"; then
          REASON="Deleting the protected branch '$target' on the remote is blocked. The command was: '$seg'."
          return 1
        fi
        continue
      fi
      # src:dst, the destination is what matters
      if [[ "$r" == *:* ]]; then
        target="${r##*:}"
      else
        target="$r"
      fi
      if [ "$delete" -eq 1 ] && is_protected "$target"; then
        REASON="Deleting the protected branch '$target' on the remote is blocked. The command was: '$seg'."
        return 1
      fi
      if is_protected "$target"; then
        REASON="Pushing directly to the protected branch '$target' is blocked. The command was: '$seg'. Create a working branch and open a Pull Request instead. If the user really wants a direct push there, they run it themselves."
        return 1
      fi
    done
    return 0
  fi

  # No refspec: a bare `git push` follows whichever branch is currently checked out.
  local dir="${repo_dir:-${HOOK_CWD:-$PWD}}"
  local cur
  cur=$(git -C "$dir" --no-optional-locks branch --show-current 2>/dev/null)
  if is_protected "$cur"; then
    REASON="Pushing to the protected branch '$cur' is blocked. The command was: '$seg', and the currently checked-out branch is '$cur'. Create a working branch and open a Pull Request instead. If the user really wants a direct push there, they run it themselves."
    return 1
  fi
  return 0
}

# Split on shell separators, then inspect each segment.
CLEAN=$(printf '%s' "$CMD" | tr '\n' ';')
IFS=$'\n' read -r -d '' -a SEGMENTS < <(printf '%s' "$CLEAN" | sed -E 's/(\&\&|\|\||;|\|)/\n/g'; printf '\0')

for seg in "${SEGMENTS[@]}"; do
  seg="${seg#"${seg%%[![:space:]]*}"}"   # trim leading
  seg="${seg%"${seg##*[![:space:]]}"}"   # trim trailing
  [ -z "$seg" ] && continue
  if ! analyze_segment "$seg"; then
    jq -cn --arg reason "$REASON" '{
      hookSpecificOutput: {
        hookEventName: "PreToolUse",
        permissionDecision: "deny",
        permissionDecisionReason: $reason
      }
    }'
    exit 0
  fi
done

exit 0
