# GitHub accounts: pinning identity

Detail for Code Work Rule 5 in `AGENTS.md`.

## The active account flips underneath you: pin it per command

If git's credential helper is `gh auth git-credential` (`git config --get-all credential.https://github.com.helper`), **any network git operation can reset gh's active account** to the stored credential's owner. Verified: a successful switch was undone by one `git pull`. So switch → `git push` → `gh pr create` can run as the WRONG account. Pin identity on the command (the token never prints):

```bash
GH_TOKEN=$(gh auth token --user <correct-account>) gh pr create ...
GH_TOKEN=$(gh auth token --user <correct-account>) gh pr merge <n> --squash
```

**Verify the PR author before merging:**

```bash
GH_TOKEN=$(gh auth token --user <correct-account>) gh pr view <n> --json author --jq .author.login
```

Why it matters beyond attribution: a squash merge takes its author from the PR author, not local `git config user.email`. One wrong-account PR puts a main-branch commit under that account; if the deploy platform only accepts known authors, it silently doesn't deploy ("deployment was blocked") while the merge looks green.

## No file and multiple accounts

Don't guess or use the active one. Ask the user, create the file, ensure it's in `.gitignore`. Correct account not logged in: **don't substitute**; ask the user to `gh auth login` and wait.

