# Install Instructions (for the Claude Code agent)

Hello Claude. This document is a work order for you. Your user received this Claude Code setup package from a teammate and wants you to install it on this machine until it is done. The package runs on macOS, Linux, and Windows.

Talk to the user in the language they write in. Commands, file names, and code stay as written here.

## Step 0: get the package

If you are reading this on GitHub and the package is not on this machine yet, clone it first, then run every command in this document from inside that folder:

```bash
git clone --depth 1 https://github.com/berryfrmnn/claude-setup "$(mktemp -d)/claude-setup" && cd "$_"
```

Already cloned: `git pull` in that folder. Do not copy file contents from the web page one by one; `install.sh` needs the whole `profile/` folder.

## Platform: identify the machine first

Run `uname -s` and adapt the commands in this document. Every script in this package is bash, so only the way dependencies are installed and a few paths differ.

| | macOS | Linux | Windows |
|---|---|---|---|
| Shell to run `install.sh` | Terminal | Terminal | **WSL** (recommended) or **Git Bash**. Not PowerShell or CMD |
| Profile folder | `~/.claude` | `~/.claude` | Git Bash: `~/.claude` = `C:\Users\<name>\.claude`. WSL: `~/.claude` inside WSL, separate from the Windows build of Claude Code |
| Install `jq`, `gh`, `node` | `brew install jq gh node` | `sudo apt install jq gh nodejs npm` (or `dnf`, `pacman`) | `winget install jqlang.jq GitHub.cli OpenJS.NodeJS.LTS` |
| Install `rtk` | `brew install rtk` | Follow rtk's official instructions for Linux | Follow rtk's official instructions for Windows, if any |
| Alias file (separate profile) | `~/.zshrc` | `~/.bashrc` or `~/.zshrc`, by `$SHELL` | Git Bash: `~/.bashrc`. PowerShell: a function in `$PROFILE` |
| Chrome for E2E and DevTools | Google Chrome | Google Chrome (not the Chromium snap) | Google Chrome. From WSL, browser tools reach the Windows Chrome only when Claude Code itself runs on Windows |

Per-platform rules:

- **`rtk` cannot be installed on this OS:** do not leave its hook dangling, because a failing hook breaks every Bash command. Remove the `rtk hook claude` entry from `hooks.PreToolUse` in `settings.json` and the `@RTK.md` line from `CLAUDE.md`, then say so in the report. Do not guess rtk's package name: check its official documentation first.
- **Windows with Git Bash:** the installer writes paths as `C:/Users/...` so both bash and Node can read them. In E2E scenario files, import the recorder as a URL: `import { runScenario } from 'file:///C:/Users/<name>/.claude/e2e/recorder.mjs'`.
- **Windows with WSL:** install inside WSL if Claude Code is run from WSL. If the user runs the Windows build of Claude Code, install through Git Bash so it lands in the right profile. Unsure which: check `which claude` in both places, and ask if both exist.
- **Windows, two gits:** Git for Windows and the git inside WSL have separate configs. If the user pulls from both, run `install.sh` in both, otherwise one of them is not scanned for malware.
- **Windows, `$'\r': command not found`:** the package was cloned before it had `.gitattributes`. Clone it again.
- **git 2.29 or newer** is needed on every OS, otherwise a plain `git pull` is not scanned; `install.sh` warns about it.
- **A command that does not exist on this OS** (for example `brew` on Linux): use its equivalent from the table; do not install a new package manager just for that.
- This package is tested on macOS. On Linux and Windows, report honestly every step that behaves differently.

## How to work: install everything, ask once

**The default is to install everything without asking.** This package is meant to be installed whole. Half installed, the results fall far below the team standard (design briefs with no styling, no E2E report).

- Questions may appear **once**, in Step 2, and only for decisions that really exist on this machine.
- Every question uses the multiple-choice tool (`AskUserQuestion`), with the suggested option first and labelled **(Recommended)**. Send them all in one call.
- A decision that does not apply on this machine (for example no conflicting file): **do not ask**, just do it.
- The user answers "whatever" or does not pick: use the Recommended option.
- Outside Step 2, never ask "may I continue?" or "shall I install this?". Do it, then report.

Things only the user can do (logging in to `gh`, authenticating MCP servers, turning on Chrome remote debugging, restarting Claude Code) are collected and given **once at the end**, in Step 8.

## Safety rules

1. **No user file is lost.** Before changing or replacing a file the user owns, back it up next to it with the suffix `.bak-<YYYYMMDD>`. No `rm` on user files.
2. **`*.shared` files are made by the installer, they are not the user's.** Once their content is merged, delete them yourself without asking. `.bak-*` backups stay.
3. **Do not copy credentials.** This package holds no tokens. Never fill in a login on the user's behalf.
4. **Auto-compact at most 500k tokens (MANDATORY on every install and update).** Check `autoCompactWindow` in the merged `settings.json`, the top-level key and every per-model one under `modelSettings`:
   - missing, or above `500000`: set it to `500000`
   - `500000` or below: leave it as it is
   - also check `CLAUDE_CODE_AUTO_COMPACT_WINDOW` in its `env` block, since it overrides the key: above 500k, set it to `500000` the same way
5. **No Remote Control at startup.** The merged `settings.json` always has `"remoteControlAtStartup": false`, even if the user's old file said `true`, so a new session never connects to Remote Control by itself. This only stops the automatic connect at startup: the user can still run `/rc` in any session when they want it. Do not set `disableRemoteControl`.
6. **Report things as they are.** A step that failed or was skipped is named, with the reason.

## Step 1: inspect the machine (no questions)

```bash
ls -la ~/.claude/ 2>/dev/null | head -40
ls -l ~/.claude/settings.json ~/.claude/CLAUDE.md ~/.claude/AGENTS.md 2>/dev/null
jq '{statusLine, hooks: (.hooks // {} | keys)}' ~/.claude/settings.json 2>/dev/null
for b in jq git curl rtk node npx gh; do command -v $b >/dev/null && echo "found $b" || echo "MISSING $b"; done
# agents and skills whose name matches something in the package
for f in profile/agents/*.md; do n=$(basename "$f"); [ -e ~/.claude/agents/$n ] && ! cmp -s "$f" ~/.claude/agents/$n && echo "CONFLICT agent: $n"; done
for d in profile/skills/*/; do n=$(basename "$d"); [ -e ~/.claude/skills/$n ] && ! diff -rq "$d" ~/.claude/skills/$n >/dev/null && echo "CONFLICT skill: $n"; done
```

Note four facts: (a) whether the user already has `settings.json`, `CLAUDE.md`, or `AGENTS.md`; (b) whether their `settings.json` already has a `statusLine` or `hooks`; (c) which agents or skills conflict by name; (d) which dependencies are missing.

## Step 2: one round of questions, only the ones that apply

Build the questions from this table. Ask **only the rows whose condition is met**. If none is met (a clean machine), skip this step.

| # | Ask when | First option (Recommended) | Other option |
|---|---|---|---|
| 1 | The user already has `settings.json`, `CLAUDE.md`, or `AGENTS.md` | **Use this profile, `~/.claude` (Recommended)**: active as soon as they type `claude`; old files are backed up | Create a separate new profile (`~/.claude-<name>`, needs an alias) |
| 2 | The user already has `CLAUDE.md` or `AGENTS.md` | **Merge and create `AGENTS.md` (Recommended)**: the package rules and your old rules are combined in `AGENTS.md`; `CLAUDE.md` becomes a pointer | Keep only the old rules (the package rules are not active; the brief and E2E standards do not apply) |
| 3 | The user's `settings.json` already has `statusLine` or `hooks` | **Replace with the package version (Recommended)**: the package statusline is used, the package hooks are added, your old hooks keep running | Keep the old statusline and hooks |
| 4 | An agent or skill conflicts by name | **Rename yours, install the package version (Recommended)**: yours becomes `<name>-old`, the package version takes the original name | Keep yours; the package version is not installed |
| 5 | `~/.codex` exists (Codex is installed) | **Give Codex the same rules (Recommended)**: `~/.codex/AGENTS.md` gets a copy of the package `AGENTS.md`; the lines already in it are kept at the end. Asked again on every update, since a copy does not follow changes | Leave Codex as it is |
| 6 | `git config --global core.hooksPath` is already set to another folder | **Use the package git hooks (Recommended)**: `core.hooksPath` points to `<profile>/git-hooks`, so every commit, push and pull is scanned for malware; the old value is written in the report, and its hooks keep running only if they live in each repo's `.git/hooks` | Keep the current hooks folder (pushes are not scanned by git; only agent pushes are) |
| 7 | Updating: a file from an earlier install of this package differs from the new version (the user edited it, or it is just older) | **Merge automatically (Recommended)**: a 3-way merge keeps your edits and adds the package changes; the old copy is kept as `.bak-<date>`. Agents never read `*.shared`, so a file left unmerged means the new rules are not active | Write the new version as `<file>.shared` and merge by hand |

The question tool holds four questions: if more than four apply, ask the rest in a second call right after. Name the file or agent in the question itself, so it can be answered without reading earlier chat. If the user picks a new profile in question 1, ask for its name as a follow-up, then do the section "Separate profile" at the end of this document.

**Never asked:** agents, skills, templates, and the E2E recorder that do not conflict are installed directly. Plugins are installed directly by the installer. The `chrome-devtools` and `playwright` MCP servers are required and installed directly.

## Step 3: run the installer

```bash
bash install.sh                    # into ~/.claude
# or: bash install.sh ~/.claude-<name>   only if the user picked a new profile
# question 7 answered "by hand": CLAUDE_SETUP_MERGE=shared bash install.sh
```

The installer copies `AGENTS.md`, `CLAUDE.md` (pointer), `docs/` (rule detail), `settings.json`, the statusline, `agents/`, `skills/`, `hooks/`, `templates/`, and `e2e/`, replaces the `__CONFIG_DIR__` token with the real path, then **installs the seven plugins**, clones the `generate-icons` skill, and installs the `playwright` package for the E2E recorder. A file that does not exist yet is installed directly. A file the user owns that exists with different content is **3-way merged** by default: the common base is the package version installed last time (kept in `<profile>/.claude-setup-base/`), or, on a first update, the version in this repo's git history closest to the user's file. The user's edits stay, the package changes are added, the old copy is kept as `.bak-<date>`. Only when the user's edits and the package change the same lines, or the file is the user's own and not from this package (no common base, for example their own `CLAUDE.md` from before), is the new version written as `<file>.shared`; Step 4 merges it. Run by hand in a terminal, the installer asks this once (question 7); run by an agent, there is no terminal, so it merges unless `CLAUDE_SETUP_MERGE=shared` is set. The report at the end of the output is the work list for Step 4.

## Step 4: merge the conflicts, following the Step 2 answers

Do this without asking again.

**Back up `CLAUDE.md` and `AGENTS.md` before touching them (MANDATORY, no exceptions).** They hold the user's own rules and are the files most likely to lose something in a merge. The installer already backs up every file it leaves as `.shared`; check that, and make any missing backup yourself. Never overwrite an existing backup:

```bash
P=~/.claude   # or the separate profile folder
for f in CLAUDE.md AGENTS.md; do
  [ -f "$P/$f" ] || continue
  b="$P/$f.bak-$(date +%Y%m%d)"
  [ -e "$b" ] || cp -p "$P/$f" "$b"
  cmp -s "$P/$f" "$b" && echo "backup OK: $b" || echo "CHECK: $b differs from $f (made earlier today?)"
done
```

Every existing file must print `backup OK`, or a `CHECK` line whose backup holds the user's original rules (read it). Without a confirmed backup, do not merge: stop and report. Name each backup in the final report. Every other user file you change gets the same `.bak-<YYYYMMDD>` copy first.

| File | How to merge |
|---|---|
| Listed under "Merged" in the installer output | Nothing to do. Read the diff against its `.bak-<date>` once to confirm no personal rule was lost. |
| `AGENTS.md`, `CLAUDE.md` left as `.shared` on an **update** | Merge by hand line by line: keep every personal line, take every package change, and on a line both changed, keep the package wording plus the personal intent. Never leave the rules in `.shared`: agents do not read it. |
| `AGENTS.md`, `CLAUDE.md` | Answer "Merge": `AGENTS.md` holds the package rules in full, then the user's old rules (from their old `CLAUDE.md` and `AGENTS.md`) are appended under a section `# Personal rules (from the previous setup)`, opened by one sentence: when they conflict with the rules above, the personal rules win. Drop personal rules that say exactly the same as a package rule. `CLAUDE.md` is replaced by the pointer from the package (`@AGENTS.md` and `@RTK.md`). Answer "Keep": leave the user's files, delete the `.shared` ones, and note in the report that the package standard is not active. |
| `settings.json` | Then apply safety rules 4 and 5 (auto-compact at most 500k, no Remote Control at startup). Merge per key. Keys missing from the user's file are added. `enabledPlugins` and `extraKnownMarketplaces` are merged (the user's stay, the package's are added). The user's `model`, `permissions`, and `theme` are kept. `statusLine` and `hooks`: follow the answer to question 3. For "Replace", `statusLine` uses the package version and the package hook entries are **added** to the `hooks.PreToolUse` array; the user's old hooks are not removed. |
| `settings.local.json` | Merge the `permissions.allow` arrays, drop duplicates. |
| `docs/`, `templates/`, `e2e/` | Nothing to merge: the installer already replaced them with the package version and kept the old file as `.bak-<date>`. These belong to the package, so an update must reach users who installed earlier. Tell the user that briefs and E2E reports now follow the new templates. |
| Conflicting `agents/`, `skills/` | Answer "Rename": rename the user's file or folder to `<name>-old` and change the `name:` field in its frontmatter too, then move the `.shared` version to the original name. Answer "Keep": just delete its `.shared`. |
| `statusline-command.sh`, `hooks/*.sh` | Follow the answer to question 3. |

**Codex (question 5 answered "Give Codex the same rules"):** Codex reads `~/.codex/AGENTS.md` and does not follow `@` imports, so it gets a copy. Back up the old file, then write the installed `AGENTS.md` followed by the lines the old file held that are not already in it:

```bash
C=~/.codex; [ -f $C/AGENTS.md ] && cp -p $C/AGENTS.md $C/AGENTS.md.bak-$(date +%Y%m%d)
{ cat ~/.claude/AGENTS.md; [ -f $C/AGENTS.md.bak-$(date +%Y%m%d) ] && grep -vxF -f ~/.claude/AGENTS.md $C/AGENTS.md.bak-$(date +%Y%m%d); } > $C/AGENTS.md.new && mv $C/AGENTS.md.new $C/AGENTS.md
```

For a separate profile, read its `AGENTS.md` instead of `~/.claude/AGENTS.md`. Tell the user the copy must be refreshed after each update (the next install asks).

When everything is merged, **delete every `*.shared` file** and make sure none is left:

```bash
find ~/.claude -name '*.shared' -not -path '*/projects/*' -print
```

That command must print nothing.

## Step 5: dependencies and plugins (install directly)

```bash
# only the ones MISSING in Step 1; commands per OS are in the Platform table
brew install jq rtk gh node     # macOS
```

`rtk` is required because `settings.json` installs the hook `rtk hook claude`. Without rtk that hook fails on every Bash command.

The plugins **were already installed by the installer** in Step 3 (seven plugins: `superpowers`, `frontend-design`, `code-simplifier`, `diagram-design`, `ponytail`, `emil`, `impeccable`), so the user only has to restart at the end. Here, just prove it:

```bash
claude plugin list
```

All seven must appear. `impeccable` brings a hook that scans UI files the agent edits; tell the user in the final report. `superpowers` is **required**: the rules use it for design brief brainstorming and parallel subagent work. If the installer reported `FAILED` for a plugin, install it again now with `claude plugin install <name>@<marketplace>` and put the error message in the report if it still fails. For a separate profile, prefix the `claude` commands with `CLAUDE_CONFIG_DIR=<profile path>`.

## Step 6: MCP servers

The source is `mcp-servers.example.json`. Write to the `mcpServers` key in `~/.claude.json` (for a separate profile: `<profile>/.claude.json`). **Merge, never overwrite the whole file.** Back that file up first. A server that already exists under the same name is left alone, except a `chrome-devtools` without `--autoConnect`: add that flag.

| Server | Status | Action |
|---|---|---|
| `chrome-devtools` (with `--autoConnect`) | **Required** | Install without asking. Used to verify screens in the Chrome the user is already using, including pages that need a login |
| `playwright` | **Required** | Install without asking. Used for E2E and video recording |
| `clickup` (`https://mcp.clickup.com/mcp`) | **Recommended** | Install without asking. Used to read tasks and acceptance criteria. A user who does not use ClickUp simply does not log in |
| `claude-design`, `flownest-mcp` | Optional | Do not install; mention in the final report that both are available under `optionalMcpServers` |

## Step 7: verify, with evidence

```bash
C=~/.claude    # replace with the profile path for a separate profile
python3 -c "import json; json.load(open('$C/settings.json')); print('settings.json valid')"
bash -n $C/statusline-command.sh && echo "statusline ok"
grep -c "__CONFIG_DIR__\|__CONFIG_JSON__" $C/settings.json $C/statusline-command.sh $C/AGENTS.md $C/e2e/README.md $C/docs/*.md $C/agents/*.md
wc -l $C/AGENTS.md      # must be under 500
grep -c "@AGENTS.md" $C/CLAUDE.md
grep -c "Feature E2E Test Report" $C/AGENTS.md
ls $C/templates/design-brief/index.html $C/templates/design-brief/prototype.html $C/templates/e2e-report-example/index.html $C/e2e/recorder.mjs $C/e2e/node_modules/playwright/package.json
find $C -name '*.shared' -not -path '*/projects/*' | wc -l
rtk --version && claude plugin list
```

What must happen:

- The token `grep -c` line prints `0` for every file.
- `@AGENTS.md` is in `CLAUDE.md` (result `1`), and `AGENTS.md` holds the E2E section (result `1`). If the user chose to keep their old rules, say so in the report.
- All four files on the `ls` line exist.
- The number of `.shared` files is `0`.
- `git config --global --get core.hooksPath` prints `<profile>/git-hooks` (unless the user kept their own in question 6), and `bash <profile>/hooks/ioc-scan.sh <any repo> HEAD` exits `0` on a clean repo. Then run `bash tests/git-hooks.sh <profile>/git-hooks` from the package: it must end with `All checks passed.`
- `jq -c '[.autoCompactWindow, (.modelSettings // {} | map_values(.autoCompactWindow)), .env.CLAUDE_CODE_AUTO_COMPACT_WINDOW, .remoteControlAtStartup]' $C/settings.json` shows no window above `500000` and `false` at the end.

Prove the guard hook really blocks:

```bash
# Must print "deny"
echo '{"tool_name":"Bash","cwd":"'"$PWD"'","tool_input":{"command":"git push --force origin main"}}' \
  | bash ~/.claude/hooks/guard-git-push.sh | jq -r '.hookSpecificOutput.permissionDecision'
```

Prove the E2E recorder runs (about 40 seconds, using the installed Chrome):

```bash
cd ~/.claude/e2e && node example/invite.e2e.mjs /tmp/e2e-example && node build-report.mjs /tmp/e2e-example
ls /tmp/e2e-example/media/*.webm | wc -l     # must be 4
```

If any proof fails, do not report done. Find the cause first.

## Step 8: hand over to the user, one list

Close with a short report: what was installed, what was merged, which backups were made, and what failed. Then give **one list** of the things only the user can do, in order:

1. **Turn on remote debugging in Chrome.** Open `chrome://inspect/#remote-debugging` and tick "Allow remote debugging for this browser instance". Needs Chrome 144 or newer. The first time the agent connects, Chrome shows a dialog: click **Allow**. If a browser command seems to hang, that dialog is waiting.
2. **Close Claude Code and open it again.** `settings.json`, hooks, the statusline, plugins, and MCP servers are only read at start.
3. **Type `/mcp`**, pick `clickup`, and log in through the browser. `chrome-devtools` and `playwright` must show as connected without a login.
4. **`gh auth login`** if `gh auth status` shows no login (pick GitHub.com, HTTPS, through the browser). With more than one account, say which account each repo uses; see `AGENTS.md`, section "GitHub accounts".
5. **Try it:** in a repo, ask for a small feature. Claude must offer a design brief, and after finishing offer E2E with video.

## Separate profile (only if picked in Step 2)

The name comes from the user, in the pattern `~/.claude-<name>`. After `bash install.sh ~/.claude-<name>`, that profile needs one alias line. The target file follows the Platform table (the example below uses `~/.zshrc`). First check `echo $SHELL` and `grep -n "CLAUDE_CONFIG_DIR" ~/.zshrc`. If an alias with that name does not exist yet, append it at the very bottom with `>>` (not `>`), then show `tail -3 ~/.zshrc`:

```bash
echo "alias <name>='CLAUDE_CONFIG_DIR=\$HOME/.claude-<name> claude'" >> ~/.zshrc
```

Picking a separate profile already means agreeing to the alias, so do not ask again. Remind the user to run `source ~/.zshrc` or open a new terminal.

## What is not in this package (on purpose)

- **Credentials and accounts.** Users log in with their own accounts.
- **Conversation history and memory** (`projects/`, `sessions/`, `history.jsonl`).
- **The `plugins/` folder.** Plugins are installed by the installer from their marketplaces.
- **Project-specific rules.** This package holds only global rules. Project rules (document locations, report language, PR flow) are written in each repo's `AGENTS.md`.
