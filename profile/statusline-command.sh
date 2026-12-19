#!/bin/bash
# Claude Code custom status line
# Reads the JSON payload Claude Code pipes on stdin and renders two lines:
#   1) provider/model | cwd | git branch | context used% | 5h/7d rate limit
#   2) cost | cache efficiency% | messages | mcp servers

input=$(cat)

# --- Provider / Model ---
model=$(echo "$input" | jq -r '.model.display_name // "unknown"')
provider="Claude"

# --- Context window limit (denominator for the context % gauge) ---
# Prefer an explicit field from the payload; fall back to signals; then default.
# Override anytime with:  export STATUSLINE_CTX_LIMIT=200000
ctx_limit=$(echo "$input" | jq -r '
  .context_window.max_input_tokens
  // .context_window.context_window_tokens
  // .context_window.max_tokens
  // .context_window.total_tokens
  // .context_window.size
  // empty' 2>/dev/null)
if [ -n "$STATUSLINE_CTX_LIMIT" ]; then
  ctx_limit="$STATUSLINE_CTX_LIMIT"
elif [ -z "$ctx_limit" ]; then
  model_id=$(echo "$input" | jq -r '.model.id // empty')
  exceeds=$(echo "$input" | jq -r '.exceeds_200k_tokens // empty')
  case "$model_id$model" in
  *1m* | *1M*) ctx_limit=1000000 ;;
  esac
  [ -z "$ctx_limit" ] && [ "$exceeds" = "true" ] && ctx_limit=1000000
fi
# Default assumes a 1M window (this setup); change to 200000 for 200k-only models.
[ -z "$ctx_limit" ] && ctx_limit=1000000

if [ "$ctx_limit" -ge 1000000 ] 2>/dev/null; then
  ctx_limit_label=$(awk -v l="$ctx_limit" 'BEGIN{v=l/1000000; if (v==int(v)) printf "%dM", v; else printf "%.1fM", v}')
else
  ctx_limit_label=$(awk -v l="$ctx_limit" 'BEGIN{printf "%dk", l/1000}')
fi

# --- Current directory (folder name only) ---
cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // ""')
if [ -n "$cwd" ]; then
  case "$cwd" in
  "$HOME") dir="~" ;;
  *) dir=$(basename "$cwd") ;;
  esac
else
  dir="?"
fi

# --- Git branch (skip optional locks, omit gracefully if not a repo) ---
branch=""
if [ -n "$cwd" ] && git -C "$cwd" --no-optional-locks rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  branch=$(git -C "$cwd" --no-optional-locks branch --show-current 2>/dev/null)
  if [ -z "$branch" ]; then
    branch=$(git -C "$cwd" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
  fi
fi

# --- Rate limits (5-hour / 7-day), only present for subscribers after first API response ---
five_hour=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
seven_day=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
five_hour_resets=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
seven_day_resets=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')
now_epoch=$(date +%s)

# --- Cost (client-side estimate, accumulates over the session) ---
cost=$(echo "$input" | jq -r '.cost.total_cost_usd // empty')

# --- Token usage from the most recent API response (used for cache efficiency below) ---
in_tok=$(echo "$input" | jq -r '.context_window.current_usage.input_tokens // empty')
cache_w_tok=$(echo "$input" | jq -r '.context_window.current_usage.cache_creation_input_tokens // empty')
cache_r_tok=$(echo "$input" | jq -r '.context_window.current_usage.cache_read_input_tokens // empty')

# --- Cache efficiency: share of input tokens served from cache vs freshly processed ---
cache_eff=""
ctx_tokens=""
if [ -n "$in_tok" ] && [ -n "$cache_w_tok" ] && [ -n "$cache_r_tok" ]; then
  cache_eff=$(awk -v i="$in_tok" -v w="$cache_w_tok" -v r="$cache_r_tok" \
    'BEGIN{t=i+w+r; if (t>0) printf "%.0f", r*100/t}')
  ctx_tokens=$(awk -v i="$in_tok" -v w="$cache_w_tok" -v r="$cache_r_tok" 'BEGIN{print i+w+r}')
fi

# --- Context used as a share of the window limit ---
ctx_pct=""
[ -n "$ctx_tokens" ] && [ "$ctx_limit" -gt 0 ] 2>/dev/null &&
  ctx_pct=$(awk -v t="$ctx_tokens" -v l="$ctx_limit" 'BEGIN{printf "%.0f", t*100/l}')

# --- Message count (assistant turns in the transcript so far) ---
transcript=$(echo "$input" | jq -r '.transcript_path // empty')
msg_count=""
[ -n "$transcript" ] && [ -f "$transcript" ] && msg_count=$(grep -o '"type":"assistant"' "$transcript" 2>/dev/null | wc -l | tr -d ' ')

# --- Cumulative session tokens from the transcript ---
# fresh = new input + output + cache creation (the real work this session).
# out   = output tokens only (generation). cache_read is excluded on purpose:
# it is heavily discounted and re-counts the cached prefix every turn, which
# would inflate the total into the millions and mislead.
sess_fresh=""
sess_out=""
if [ -n "$transcript" ] && [ -f "$transcript" ]; then
  sess=$(jq -R 'fromjson? | select(.type=="assistant") | .message.usage // empty' "$transcript" 2>/dev/null |
    jq -sr '[ (map((.input_tokens // 0) + (.output_tokens // 0) + (.cache_creation_input_tokens // 0)) | add // 0), (map(.output_tokens // 0) | add // 0) ] | "\(.[0]) \(.[1])"' 2>/dev/null)
  if [ -n "$sess" ] && [ "$sess" != " " ]; then
    sess_fresh=${sess%% *}
    sess_out=${sess##* }
  fi
fi

# --- MCP servers configured (user + project scope; best-effort local count) ---
count_mcp_servers() {
  local cwd="$1" total=0 n
  if [ -f "__CONFIG_DIR__/settings.json" ]; then
    n=$(jq -r '.mcpServers // {} | length' "__CONFIG_DIR__/settings.json" 2>/dev/null)
    total=$((total + ${n:-0}))
  fi
  if [ -f "__CONFIG_JSON__" ]; then
    n=$(jq -r '.mcpServers // {} | length' "__CONFIG_JSON__" 2>/dev/null)
    total=$((total + ${n:-0}))
    if [ -n "$cwd" ]; then
      n=$(jq -r --arg d "$cwd" '.projects[$d].mcpServers // {} | length' "__CONFIG_JSON__" 2>/dev/null)
      total=$((total + ${n:-0}))
    fi
  fi
  if [ -n "$cwd" ]; then
    [ -f "$cwd/.mcp.json" ] && {
      n=$(jq -r '.mcpServers // {} | length' "$cwd/.mcp.json" 2>/dev/null)
      total=$((total + ${n:-0}))
    }
    [ -f "$cwd/.claude/settings.json" ] && {
      n=$(jq -r '.mcpServers // {} | length' "$cwd/.claude/settings.json" 2>/dev/null)
      total=$((total + ${n:-0}))
    }
    [ -f "$cwd/.claude/settings.local.json" ] && {
      n=$(jq -r '.mcpServers // {} | length' "$cwd/.claude/settings.local.json" 2>/dev/null)
      total=$((total + ${n:-0}))
    }
  fi
  echo "$total"
}
mcp_count=$(count_mcp_servers "$cwd")

# --- Colors (dim palette, safe for both light/dark terminals) ---
DIM=$'\033[2m'
CYAN=$'\033[2;36m'
GREEN=$'\033[2;32m'
YELLOW=$'\033[2;33m'
MAGENTA=$'\033[2;35m'
RESET=$'\033[0m'

# --- Repeat a UTF-8 char N times without relying on seq (macOS/BSD seq
# treats "seq 1 0" as a descending 1,0 range instead of empty, which breaks
# bar rendering at 0% and 100%) ---
repeat_char() {
  local char="$1" count="$2" out="" i
  for ((i = 0; i < count; i++)); do out+="$char"; done
  printf '%s' "$out"
}

# --- Render a small filled/empty bar for a 0-100 percentage ---
bar() {
  local pct="$1" width=8
  local filled
  filled=$(awk -v p="$pct" -v w="$width" 'BEGIN{printf "%.0f", p*w/100}')
  [ "$filled" -lt 0 ] 2>/dev/null && filled=0
  [ "$filled" -gt "$width" ] 2>/dev/null && filled=$width
  local empty=$((width - filled))
  repeat_char $'\xe2\x96\x88' "$filled"
  repeat_char $'\xe2\x96\x91' "$empty"
  printf ' %s%%' "$(printf '%.0f' "$pct")"
}

# --- Format seconds-until as a compact countdown, e.g. "2h 15m" or "1d 4h" ---
countdown() {
  local resets_at="$1" now="$2"
  [[ "$resets_at" =~ ^[0-9]+$ ]] || return
  local secs_left=$((resets_at - now))
  [ "$secs_left" -le 0 ] && return
  local days=$((secs_left / 86400))
  local hours=$(((secs_left % 86400) / 3600))
  local mins=$(((secs_left % 3600) / 60))
  if [ "$days" -gt 0 ]; then
    printf '%dd %dh' "$days" "$hours"
  elif [ "$hours" -gt 0 ]; then
    printf '%dh %dm' "$hours" "$mins"
  else
    printf '%dm' "$mins"
  fi
}

# --- Currency formatting with more precision for sub-cent costs ---
fmt_cost() {
  awk -v c="$1" 'BEGIN{ if (c<1) printf "$%.4f", c; else printf "$%.2f", c }'
}

# --- Compact token count, e.g. "132k" or "1.2M" ---
fmt_tokens() {
  awk -v n="$1" 'BEGIN{
    if (n >= 1000000) printf "%.1fM", n/1000000;
    else if (n >= 1000) printf "%dk", int(n/1000+0.5);
    else printf "%d", n;
  }'
}

join_parts() {
  local out=""
  for p in "$@"; do
    [ -z "$p" ] && continue
    if [ -z "$out" ]; then out="$p"; else out="$out ${DIM}|${RESET} $p"; fi
  done
  printf '%s' "$out"
}

# --- Line 1: provider/model, directory, git branch, messages, MCP servers, cost ---
line1_parts=()
line1_parts+=("${CYAN}🤖 ${provider} ${model}${RESET}")
# Signed-in Claude account: each profile keeps it in <config dir>/.claude.json (~/.claude.json for the default profile).
acct_file="${CLAUDE_CONFIG_DIR:+$CLAUDE_CONFIG_DIR/.claude.json}"
acct_email=$(jq -r '.oauthAccount.emailAddress // empty' "${acct_file:-$HOME/.claude.json}" 2>/dev/null)
[ -n "$acct_email" ] && line1_parts+=("${DIM}👤 ${acct_email}${RESET}")
line1_parts+=("${DIM}📁 ${dir}${RESET}")
[ -n "$branch" ] && line1_parts+=("${GREEN}🔀 ${branch}${RESET}")
[ -n "$msg_count" ] && line1_parts+=("${DIM}💬 ${msg_count}${RESET}")
[ -n "$mcp_count" ] && [ "$mcp_count" != "0" ] && line1_parts+=("${DIM}🔌 ${mcp_count}${RESET}")
[ -n "$cost" ] && line1_parts+=("${GREEN}💰 $(fmt_cost "$cost")${RESET}")
[ -n "$sess_fresh" ] && [ "$sess_fresh" != "0" ] &&
  line1_parts+=("${DIM}🎫 $(fmt_tokens "$sess_fresh") · out $(fmt_tokens "${sess_out:-0}")${RESET}")

# --- Line 2: context usage, cache efficiency, rate limits ---
line2_parts=()
if [ -n "$ctx_tokens" ]; then
  ctx_str="🧠 $(fmt_tokens "$ctx_tokens") / ${ctx_limit_label}"
  [ -n "$ctx_pct" ] && ctx_str+=" (${ctx_pct}%)"
  line2_parts+=("${YELLOW}${ctx_str}${RESET}")
fi
[ -n "$cache_eff" ] && line2_parts+=("${CYAN}⚡${cache_eff}%${RESET}")
if [ -n "$five_hour" ]; then
  five_str="⏱️ 5h $(bar "$five_hour")"
  five_cd=$(countdown "$five_hour_resets" "$now_epoch")
  [ -n "$five_cd" ] && five_str+=" (${five_cd})"
  line2_parts+=("${MAGENTA}${five_str}${RESET}")
elif [ -n "$seven_day" ]; then
  # Claude Code sent rate limits but no 5-hour bucket: show a dash so the gap is visible, not silent.
  line2_parts+=("${MAGENTA}⏱️ 5h –${RESET}")
fi
if [ -n "$seven_day" ]; then
  seven_str="📅 7d $(bar "$seven_day")"
  seven_cd=$(countdown "$seven_day_resets" "$now_epoch")
  [ -n "$seven_cd" ] && seven_str+=" (${seven_cd})"
  line2_parts+=("${MAGENTA}${seven_str}${RESET}")
fi

echo "$(join_parts "${line1_parts[@]}")"
if [ "${#line2_parts[@]}" -gt 0 ]; then
  echo "$(join_parts "${line2_parts[@]}")"
fi

# Always exit 0. Without this, a session whose second line is still empty (early on,
# before any context or rate-limit data exists) makes the final test fail and the
# script exit with status 1, so Claude Code treats the statusline as broken.
exit 0
