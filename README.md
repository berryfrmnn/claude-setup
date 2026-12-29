# Claude Code Team Setup

A ready-to-use Claude Code configuration for macOS, Linux, and Windows (through WSL or Git Bash): team working rules, specialist agents, skills, a design brief template, an E2E recorder with video, a statusline, plugins, and MCP servers.

## Install

Open Claude Code in any folder and paste this:

> Clone https://github.com/berryfrmnn/claude-setup into a temporary folder, read INSTALL.md inside it, and carry out its steps until done.

Claude installs everything itself. It asks **once**, and only if you already have your own setup (a rules file, statusline, hooks, or an agent with the same name). Every question has a **(Recommended)** option: when in doubt, pick that.

None of your files are lost. A file that gets changed is backed up first as `<file>.bak-<date>`.

To install without the agent:

```bash
git clone https://github.com/berryfrmnn/claude-setup && cd claude-setup && bash install.sh
```

then follow `INSTALL.md` from Step 4.

**Updating:** paste the same sentence again. Identical files are skipped. `docs/`, `templates/`, and `e2e/` are replaced with the new version (the old copy is kept as `.bak-<date>`), so every user gets the current templates. Your own rules and settings are merged, not replaced.

## What you do yourself afterwards

Claude lists these again at the end of the install.

1. **Turn on remote debugging in Chrome:** open `chrome://inspect/#remote-debugging` and tick "Allow remote debugging for this browser instance" (Chrome 144 or newer). The first time Claude connects, click **Allow** in the Chrome dialog.
2. **Close Claude Code and open it again.**
3. **Type `/mcp`**, pick `clickup`, and log in through the browser.
4. **`gh auth login`** if you have never done it.

## What is in the package

| Part | Purpose |
|---|---|
| `AGENTS.md` | All global working rules. They live in `AGENTS.md` so other harnesses read them too. Codex gets a copy in `~/.codex/AGENTS.md` if you agree during install (refreshed on each update) |
| `docs/` | Rule detail (design brief, test cases, E2E, Feature Map, verification). `AGENTS.md` stays under 500 lines and says when each document must be read |
| `CLAUDE.md` | Only a pointer that imports `AGENTS.md`. New rules go in `AGENTS.md`, not here |
| `templates/design-brief/` | The standard design brief, filled in as an example. `index.html`: summary, tasks and AC, decisions, flowchart, sequence, ERD, screens, negative scenarios, event tracking, and a record of the answers you gave in the CLI. `prototype.html`: the clickable screens, built from the app's design system, with a button back to the brief. Open `index.html` in a browser to see it |
| `templates/e2e-report-example/` | An example E2E report with video, chapters, and screenshots |
| `e2e/` | The E2E recorder (`recorder.mjs`) and the report builder (`build-report.mjs`). One run produces video, screenshots, and a result per step. See `e2e/README.md` |
| `agents/` | 9 specialist agents: Go, JS, Python, Flutter, UI/UX, design UI review, QA, security, technical writer |
| `skills/` | 29 skills (React, Go, Python, Flutter, Playwright, test cases, security), plus `generate-icons` cloned from its own repository |
| `git-hooks/`, `hooks/ioc-scan.sh` | Malware scan on every `git commit` (staged files), every `git push` (full tree), and every `git pull` and merge (incoming commits, before any file changes), plus a warning after a checkout or clone, on the machine, by people and agents alike, set as the global `core.hooksPath`; each repo's own hooks still run |
| `settings.json` | Model, statusline, git guard hook, malware scan hook for agent pushes, rtk hook, 7 plugins, auto-compact at 500k tokens (a lower value you already have is kept), no Remote Control at startup (`/rc` still works by hand) |
| `hooks/guard-git-push.sh` | Rejects force pushes and direct pushes to protected branches |
| `mcp-servers.example.json` | `chrome-devtools` and `playwright` (required), `clickup` (recommended), two optional ones |

## How Claude works after the install

Claude asks with clickable options at these moments. The recommended option always comes first.

| When | Question | Recommended |
|---|---|---|
| You ask for a new feature without mentioning a brief | Write a design brief first? | Yes, write the brief |
| A feature is finished | Run E2E with video and write the HTML report? | Yes, with video |
| After an E2E or smoke test | Keep the scenarios as an automated regression suite? | Yes |
| Before a commit or PR | Run a medium code review and a security audit? | Code review medium |
| Work, a `/goal`, or an auto mode run is finished | Commit, push, or open a PR? Claude never does any of them unless told in the current session, even if memory says otherwise. Options: commit only, commit and push and open a PR to dev/staging/master (the ones that exist), or "I'll do it myself" | Commit only |
| A new branch is needed | Branch name for this feature? | One branch per feature until release |
| The repo has no `docs/` folder | Create `docs/`? | Yes |
| A change touches a database query | Record the indexes in `docs/db-index/<feature>.md`? | Yes |

A design brief always starts from `templates/design-brief/`, so every brief looks the same. Questions are asked in the CLI, where you can answer right away; the brief only records the answers, and what turned out different after the build. An E2E report always covers positive, negative, **and** edge cases, and every scenario is mapped to its task and acceptance criteria (ClickUp, Jira, or Flownest) when there is one.

Running `/goal` switches on the auto mode rules: the design brief and the E2E report become mandatory, and both list the decisions the agent made on its own so you know what to review.

Code rules that apply as well: readable names (`user`, `users`, `product`, not `u`, `p`), new code files stay under 1000 lines, comments are at most 3 lines (1 preferred), and work is split across subagents in parallel with the main session as orchestrator.

Want to change a template? Ask Claude to edit the files in `templates/design-brief/` or `e2e/build-report.mjs` in your profile folder. The next brief or report follows.

## Three kinds of documents

| Document | When | Answers |
|---|---|---|
| **Design brief** (`docs/<feature>/index.html`) | Before a feature is built | What we build and why |
| **Feature Map** (`docs/maps/<feature>.md`) | Before touching existing code | Where the feature lives today |
| **E2E report** (`docs/reports/<FEATURE>/index.html`) | After the implementation is tested | Is it proven to work |

## Third-party plugins and skills

The installer adds these from their own repositories. They are not copied into this repo, so their licences stay with their authors and updates come from the source.

| Name | Source | Licence | Used for |
|---|---|---|---|
| `superpowers`, `frontend-design`, `code-simplifier` | `anthropics/claude-plugins-official` | see source | Brainstorming and subagent work, visual direction, simplifying code |
| `diagram-design` | `cathrynlavery/diagram-design` | see source | Diagrams in briefs and docs |
| `ponytail` | `DietrichGebert/ponytail` | see source | Choosing the smallest solution that works |
| `emil` | `emilkowalski/skills` | MIT | Worst-case data, layout shift, native feel on phones, UI library choice, motion |
| `impeccable` | `pbakaus/impeccable` | Apache-2.0 | UI audit, critique, hardening. It installs a hook that scans UI files the agent edits |
| `generate-icons` (skill) | `sergiobanhos/generate-icons` | MIT | An original icon set matched to the design system |

These run other people's code on your machine. Read a plugin's repository before trusting it, and remove one with `claude plugin uninstall <name>` if you do not want it.

## Notes

- **Use a Claude subscription, not an API key.** At `/login` pick "Claude account with subscription". If the header shows "API Usage Billing", an API key is being used.
- **`rtk` is required** (install commands per OS are in `INSTALL.md`, section Platform). Without it the hook in `settings.json` fails on every Bash command. If rtk is not available on your OS, Claude removes that hook during the install.
- **Platform:** this package is tested on macOS. On Linux and Windows the scripts use the same bash, but they have not been run there yet. On Windows use WSL (recommended) or Git Bash, not PowerShell or CMD.
- **Project-specific rules** (document locations, report language, PR flow) are not in this package. Write them in each repo's `AGENTS.md`. When they conflict with a global rule, the project rule wins.
- This package contains no credentials, conversation history, or memory.
