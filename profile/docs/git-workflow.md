# Git workflow: malware scan, worktrees, and the push guard

Detail for the git rules in `AGENTS.md`. The rule that comes first is there: no commit, push, or PR unless the user asked for it in the current session.

## Worktrees: only for parallel work, removed right after merge

Each worktree is a full checkout plus its own build output and caches (several GB each). Forgotten worktrees filled the disk until builds failed with "No space left on device" (2026-10-30: 14 stale worktrees, about 8 GB).

- **No worktree when the main checkout is free.** Sequential work, or an agent working alone, runs in the main checkout on a branch. A worktree is only for two or more parties changing files in the same repo at the same time.
- **Remove it as soon as its branch is merged**, in the same session: `git worktree remove <path>` (keeps the branch), then `git worktree prune`. Never leave one "for later".
- Before removing: `git -C <path> status --porcelain` must be empty; uncommitted work goes to the user first.
- At the start and end of a session, `git worktree list` in the repo you touched; anything merged or abandoned goes.

## A local hook backs the protected-branch rule

`hooks/guard-git-push.sh` runs before every Bash command and rejects force pushes, pushes to protected branches, and deleting a protected branch on the remote. It only protects this machine: a collaborator without the hook can still force push. Server-side branch protection is the real layer; on a private repo it needs a paid GitHub plan, so do not assume it exists; check before relying on it.

If the hook blocks a push you truly need, do not work around it: tell the user what was blocked and why, and let them run it.

## Malware scan on every commit, push, and pull

Infected developer machines push poisoned commits under their owner's name: editor tasks that run on folder open (`.vscode/tasks.json` with `"runOn": "folderOpen"`), payloads disguised as fonts, JS configs with code pushed off-screen behind thousands of spaces, `package.json` scripts rewritten to `node init && vite`, and Python modules that fetch their next command from a blockchain transaction and run it when the server starts. These layers stop them from spreading:

| Layer | Covers | Where |
|---|---|---|
| `hooks/ioc-scan.sh` | The scanner. Reads git blobs only, never checks out or runs repo code, so it is safe on a poisoned commit. Exit 0 clean, 1 hit, 2 unreadable | `__CONFIG_DIR__/hooks/ioc-scan.sh` |
| Global git `pre-commit` | Every commit on the machine. Scans only the staged files (milliseconds when little is staged), then runs the repo's own `.git/hooks/pre-commit` |
| Global git `pre-push` | Every push on the machine, typed by a person, an IDE, or an agent. Scans the full tree of each pushed commit, then runs the repo's own `.git/hooks/pre-push` | `git config --global core.hooksPath __CONFIG_DIR__/git-hooks` |
| Global git `reference-transaction` and `pre-rebase` | Every `git pull`, `git merge`, and plain `git rebase`. Git has no pre-pull hook, so the scan runs after the fetch and before the first file changes; a hit leaves HEAD and the working tree as they were. Only files that differ from HEAD are scanned, so an old flagged file does not block every pull. `git fetch` alone is never blocked, it runs nothing | Same `core.hooksPath` folder |
| Global git `post-checkout` | `git clone`, `checkout`, `switch`, `worktree add`, `rebase --onto`, submodule updates. Git calls it after the files are written, so it **warns, it cannot block**: do not open the folder or run anything in it | Same `core.hooksPath` folder |
| Claude Code `PreToolUse` | Agent pushes, including `--no-verify`, which would skip the git hook | `hooks/guard-ioc-push.sh` in `settings.json` |

Scan by hand first where no hook can block: everything in the `post-checkout` row, plus commands no hook sees: `git reset --hard origin/<branch>`, `git cherry-pick`, `git am`, the first pull into an empty `git init` repo, and any pull in a repo with its own `core.hooksPath`. For a new repo, use `git clone --no-checkout`, scan `HEAD`, then `git checkout`.

```bash
git fetch origin
bash __CONFIG_DIR__/hooks/ioc-scan.sh "$PWD" origin/<branch> HEAD --worktree
```

Platforms:

- **Needs** git 2.29+ (older git runs no hook on a plain pull; Ubuntu 20.04 ships 2.25) and `python3` or `jq` to read `package.json`. With neither, a repo that has a `package.json` is blocked with a message naming what to install.
- **Windows:** the hooks run in the bash that ships with Git for Windows, whether git is called from Git Bash, PowerShell, CMD, or an editor. WSL has its own git and its own config: install there too when both are used.
- **Check a machine:** `bash tests/git-hooks.sh ~/.claude/git-hooks` from the setup package runs clean and poisoned commits, pushes and pulls in throwaway repositories.

Limits, said plainly:

- **A repo with its own `core.hooksPath`** (husky, a committed `.githooks/`) overrides the global one, so the git layer does not run there; the Claude layer still does. The Claude layer covers pushes only, so scan by hand before a pull there. Add the scan to that repo's own `pre-push`, or call `__CONFIG_DIR__/git-hooks/pre-push` from it.
- **`git commit --no-verify` or `git push --no-verify` by a person skips the git layer.** Local hooks are a guard, not enforcement: the real barrier is a server-side check (a CI job running the scanner on every push and PR, plus branch protection).
- **A hit on a commit you did not write**: do not "fix" it by re-pushing. Find the last clean commit and follow the project's incident recipe.
- **A false positive** (a legitimate file the scanner flags): show the user the HIT line; never weaken the scanner or bypass it on your own.
