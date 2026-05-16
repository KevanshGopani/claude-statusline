# claude-statusline

A custom statusline for [Claude Code](https://docs.claude.com/claude-code) that shows context usage, 5-hour session usage, 7-day weekly usage, current model, effort level, and working directory in a clean two-line layout with colored progress bars.

## Preview

```
Context:[████████████████░░░░░░░░] 67%  Session:[██████░░░░░░░░░░░░░░░░░░] 25% * 3h 42m  Weekly:[████████░░░░░░░░░░░░░░░░] 33%

C:\Users\you\Projects\my-app                                       effort: high  |  Opus 4.7
```

- **Color thresholds:** green < 60%, yellow < 85%, red ≥ 85%
- **Session countdown:** time remaining until the 5-hour limit resets
- **Auto-aligned:** the second line right-aligns to your terminal width

---

## Requirements

| | macOS / Linux | Windows |
|---|---|---|
| Shell | `bash` (built-in) | Git Bash (from Git for Windows) |
| Runtime | Node.js (any recent version) | Node.js (any recent version) |
| Claude Code | installed and working | installed and working |

The script uses Node.js only to parse the JSON that Claude Code pipes in — no other dependencies.

---

## Installation — macOS / Linux

### 1. Install Node.js (if you don't have it)

```sh
# macOS (Homebrew)
brew install node

# Linux (Debian/Ubuntu)
sudo apt update && sudo apt install -y nodejs

# Verify
node --version
```

### 2. Download the statusline script

```sh
mkdir -p ~/.claude
curl -fsSL https://raw.githubusercontent.com/KevanshGopani/claude-statusline/main/statusline-command.sh \
  -o ~/.claude/statusline-command.sh
chmod +x ~/.claude/statusline-command.sh
```

### 3. Wire it into Claude Code settings

Open `~/.claude/settings.json` (create it if it doesn't exist) and add the `statusLine` block.

If the file is empty or new, use this exactly:

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash ~/.claude/statusline-command.sh"
  }
}
```

If the file **already has content**, merge the `statusLine` key into the existing object — do not replace the whole file. Example with other settings preserved:

```json
{
  "theme": "dark",
  "autoUpdatesChannel": "latest",
  "statusLine": {
    "type": "command",
    "command": "bash ~/.claude/statusline-command.sh"
  }
}
```

### 4. Restart Claude Code

Open a new Claude Code session — the statusline should appear.

---

## Installation — Windows

### 1. Install Git for Windows (includes Git Bash)

Download from https://git-scm.com/download/win and install with defaults. This gives you `bash`, `curl`, and standard POSIX utilities the script needs.

### 2. Install Node.js

Download the LTS installer from https://nodejs.org/ and install. Make sure "Add to PATH" is checked during installation.

### 3. Verify both are available — open **Git Bash** and run:

```sh
bash --version
node --version
```

Both should print versions. If not, restart your terminal so PATH updates take effect.

### 4. Download the statusline script — in **Git Bash**:

```sh
mkdir -p ~/.claude
curl -fsSL https://raw.githubusercontent.com/KevanshGopani/claude-statusline/main/statusline-command.sh \
  -o ~/.claude/statusline-command.sh
```

> On Windows, `~/.claude` resolves to `C:\Users\<YourName>\.claude\`. This is the same folder Claude Code uses for its config.

### 5. Wire it into Claude Code settings

Open `C:\Users\<YourName>\.claude\settings.json` in any text editor (Notepad, VS Code, etc.) — create the file if it doesn't exist yet.

If the file is empty or new:

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash ~/.claude/statusline-command.sh"
  }
}
```

If the file **already has content**, merge the `statusLine` key into the existing object — do not replace the whole file. Example:

```json
{
  "theme": "dark",
  "autoUpdatesChannel": "latest",
  "statusLine": {
    "type": "command",
    "command": "bash ~/.claude/statusline-command.sh"
  }
}
```

> The `bash` command works on Windows because Git Bash adds it to PATH during installation. If Claude Code reports `bash: command not found`, close and reopen Claude Code (so it picks up the updated PATH), or reinstall Git for Windows and ensure the "Use Git from the Windows Command Prompt" option is selected.

### 6. Restart Claude Code

Close Claude Code completely and reopen it. The statusline should appear at the bottom.

---

## Configuration

Open `statusline-command.sh` and tweak these near the top:

| Variable | Default | What it controls |
|---|---|---|
| `CONTEXT_BAR_WIDTH` | `24` | Width of the Context/Session/Weekly bars (characters) |
| `DEFAULT_BAR_WIDTH` | `10` | Fallback bar width (currently unused by the main render) |

Color thresholds live inside the `bar()` function (around lines 109–111) — change the percentage cutoffs or the ANSI 256-color codes:

```sh
if   [ "$p" -lt 60 ]; then color="\033[38;5;108m"   # green-ish
elif [ "$p" -lt 85 ]; then color="\033[38;5;180m"   # yellow-ish
else                       color="\033[38;5;174m"   # red-ish
fi
```

---

## How it works

Claude Code pipes a JSON object to the statusline command on stdin every time the statusline refreshes. The script:

1. Reads stdin and uses a tiny Node.js one-liner to extract fields (`workspace.current_dir`, `model.display_name`, `context_window.used_percentage`, `rate_limits.five_hour.*`, `rate_limits.seven_day.*`, `effort.level`).
2. Renders three progress bars with thresholded colors.
3. Computes a countdown to the session reset timestamp.
4. Right-aligns the second line (cwd ←→ effort | model) using `tput cols`.

Output is two lines separated by a blank line, with ANSI escape codes for color.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `node: command not found` | Node.js not on PATH. Reinstall or open a fresh terminal. |
| `bash: command not found` (Windows) | Install Git for Windows; relaunch Claude Code from a terminal that has Git Bash on PATH. |
| Statusline doesn't appear | Restart Claude Code fully after editing `settings.json`. Check JSON is valid. |
| Garbled characters / no colors | Your terminal doesn't support ANSI escape codes. Use Windows Terminal, iTerm2, or any modern terminal. |
| Bars show `--%` | The rate-limit / context fields aren't present in the JSON yet (e.g. very first message of a session). They'll fill in after the first response. |
| Statusline shows but no countdown | `rate_limits.five_hour.resets_at` not yet provided by Claude Code. Same fix as above. |

---

## License

MIT — see [LICENSE](LICENSE).
