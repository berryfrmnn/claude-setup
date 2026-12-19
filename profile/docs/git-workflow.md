# Git workflow: worktrees and the push guard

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
