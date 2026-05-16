#!/bin/sh
# claude-statusline: two-line statusline for Claude Code
# Renders context, 5-hour session, and 7-day weekly usage bars plus
# working directory, effort level, and model.
# Repo: https://github.com/KevanshGopani/claude-statusline

# Portable ESC for ANSI escape stripping (GNU sed supports \x1b, BSD sed does not)
ESC=$(printf '\033')

input=$(cat)

# Parse JSON in one Node.js call. Normalizes resets_at to a Unix timestamp
# (accepts either a number or an ISO 8601 string). Emits tab-separated fields.
# If node is unavailable or JSON is invalid, $data stays empty and the
# statusline degrades gracefully to dashed bars.
data=$(
  printf '%s' "$input" | node -e '
    let d = "";
    process.stdin.on("data", c => d += c);
    process.stdin.on("end", () => {
      try {
        const o = JSON.parse(d);
        const get = p => p.split(".").reduce((a, k) => (a == null ? a : a[k]), o);
        const toUnix = v => {
          if (v == null || v === "") return "";
          if (typeof v === "number" && isFinite(v)) return Math.floor(v);
          const n = Date.parse(String(v));
          return isNaN(n) ? "" : Math.floor(n / 1000);
        };
        const num = v => (typeof v === "number" && isFinite(v) ? v : (v == null ? "" : v));
        const fields = [
          get("workspace.current_dir") || get("cwd") || "unknown",
          get("model.display_name") || "unknown",
          num(get("context_window.used_percentage")),
          num(get("rate_limits.five_hour.used_percentage")),
          toUnix(get("rate_limits.five_hour.resets_at")),
          num(get("rate_limits.seven_day.used_percentage")),
          toUnix(get("rate_limits.seven_day.resets_at")),
          get("effort.level") ?? ""
        ];
        process.stdout.write(fields.join("\t"));
      } catch (e) {}
    });
  ' 2>/dev/null
)

cwd=$(printf '%s' "$data" | cut -f1)
model=$(printf '%s' "$data" | cut -f2)
ctx=$(printf '%s' "$data" | cut -f3)
day=$(printf '%s' "$data" | cut -f4)
day_reset=$(printf '%s' "$data" | cut -f5)
wk=$(printf '%s' "$data" | cut -f6)
effort=$(printf '%s' "$data" | cut -f8)

# Defaults when node is missing or JSON parsing failed
[ -z "$cwd" ] && cwd="unknown"
[ -z "$model" ] && model="unknown"

countdown() {
  ts="$1"
  [ -z "$ts" ] && { printf -- "--"; return; }
  # Guard against non-numeric values (would crash arithmetic expansion on some shells)
  case "$ts" in
    ''|*[!0-9]*) printf -- "--"; return ;;
  esac
  now_s=$(date +%s)
  diff=$(( ts - now_s ))
  [ "$diff" -le 0 ] && { printf "0m"; return; }
  d=$(( diff / 86400 ))
  h=$(( (diff % 86400) / 3600 ))
  m=$(( (diff % 3600) / 60 ))
  if [ "$d" -gt 0 ]; then
    printf "%dd %02dh" "$d" "$h"
  elif [ "$h" -gt 0 ]; then
    printf "%dh %02dm" "$h" "$m"
  else
    printf "%dm" "$m"
  fi
}

CONTEXT_BAR_WIDTH=24
DEFAULT_BAR_WIDTH=10

bar() {
  label="$1"
  pct="$2"
  label_color="$3"
  width="${4:-$DEFAULT_BAR_WIDTH}"

  if [ -z "$pct" ]; then
    empty=""
    i=0
    while [ "$i" -lt "$width" ]; do
      empty="${empty}-"
      i=$((i+1))
    done
    printf "%b%s:\033[0m\033[90m[%s]\033[0m \033[90m--%%\033[0m" "$label_color" "$label" "$empty"
    return
  fi

  p=$(printf "%.0f" "$pct" 2>/dev/null)
  case "$p" in
    ''|*[!0-9-]*) p=0 ;;
  esac
  filled=$(( p * width / 100 ))
  [ "$filled" -gt "$width" ] && filled=$width
  [ "$filled" -lt 0 ] && filled=0

  if [ "$p" -lt 60 ]; then color="\033[38;5;108m"
  elif [ "$p" -lt 85 ]; then color="\033[38;5;180m"
  else color="\033[38;5;174m"
  fi

  inner=""
  i=0
  while [ "$i" -lt "$width" ]; do
    if [ "$i" -lt "$filled" ]; then
      inner="${inner}█"
    else
      inner="${inner}\033[90m░\033[0m"
    fi
    i=$((i+1))
  done

  printf "%b%s:\033[0m[%b] %b%d%%\033[0m" "$label_color" "$label" "$inner" "$color" "$p"
}

# Visible width: strip ANSI escape sequences, then count characters.
# We use $ESC (literal escape byte) rather than \x1b so BSD sed (macOS) also works.
# Strings measured here only contain ASCII outside of the stripped escapes, so
# byte count == column count even when the shell locale is C.
vlen() {
  printf '%s' "$1" | sed "s/${ESC}\[[0-9;]*m//g" | awk '{ printf "%d", length }'
}

if [ -z "$day_reset" ]; then
  session_text="--"
else
  session_text=$(countdown "$day_reset")
fi

ctx_seg=$(bar "Context" "$ctx" "\033[1;96m" "$CONTEXT_BAR_WIDTH")
wk_seg=$(bar "Weekly" "$wk" "\033[1;95m" "$CONTEXT_BAR_WIDTH")
session_bar=$(bar "Session" "$day" "\033[1;94m" "$CONTEXT_BAR_WIDTH")
session_seg=$(printf "%b \033[90m*\033[0m \033[92m%s\033[0m" "$session_bar" "$session_text")
cwd_seg=$(printf "\033[1;36m%s\033[0m" "$cwd")

line1_left="${ctx_seg}  ${session_seg}  ${wk_seg}"

if [ -n "$effort" ]; then
  effort_seg=$(printf "\033[1;33meffort:\033[0m \033[93m%s\033[0m" "$effort")
else
  effort_seg=""
fi
model_seg=$(printf "\033[1;33m%s\033[0m" "$model")

if [ -n "$effort_seg" ]; then
  line2_right=$(printf "%b  \033[90m|\033[0m  %b" "$effort_seg" "$model_seg")
else
  line2_right="$model_seg"
fi

cols=$(tput cols 2>/dev/null)
case "$cols" in
  ''|*[!0-9]*) cols=120 ;;
esac

right_align() {
  left="$1"
  right="$2"
  if [ -z "$right" ]; then
    printf "%b" "$left"
    return
  fi
  lv=$(vlen "$left")
  rv=$(vlen "$right")
  pad=$(( cols - lv - rv ))
  [ "$pad" -lt 1 ] && pad=1
  printf "%b%*s%b" "$left" "$pad" "" "$right"
}

right_align "$line1_left" ""
printf "\n\n"
right_align "$cwd_seg" "$line2_right"
