# Verification rules

Detail for the verification rule in `AGENTS.md`. These apply to every task, not only auto mode.

## A tool that fails is NOT a clean result

A scanner, linter, or audit that errors produces no findings, which reads like no problems. Never write "clean" or stay silent when a tool didn't complete: name the tool, the exact error, and mark the area **unverified**. Then find why; usually it's a **version mismatch** between the machine and the project's pinned toolchain (`packageManager`, `.tool-versions`, engines, lockfile version). Run the pinned one. Real case: an audit dismissed as "registry error" was a three-major-version package manager gap; the pinned version found **three critical advisories including unauthenticated RCE in the production framework**.

## What counts as a measurement

**A measurement reads the rendered artifact; anything else is a calculation, and calling it a measurement is a false report.** Rendered color: read the pixel. Computed size/spacing: `getComputedStyle`, `getBoundingClientRect`, not the stylesheet. Downscaled screenshots hide subtle differences: crop 1:1 or read pixels. Know what a metric is built for: if a number won't move as input changes, suspect the instrument first.

## Verify against a codebase that is holding still

Don't conclude from a running app while another agent edits it, or while a server serves a build older than the source. Both happened in one session and produced two false "findings".

- No hot reload (typical for compiled languages): restart before verifying; compare source mtime with process start time.
- Another agent editing the same files: wait, then verify once on a still tree.
- Results from a moving target are **inconclusive, not negative**; re-run.

## Live path vs reloaded path

A feature can work live and break after refresh, unseen by tests (real case: correct live, but reloading from stored state took another path that dropped data). For anything produced live and persisted, **check once live and once after a full reload**, including views reached later from a history or list.

## One copy of a security check, never two

Duplicated validation drifts and the weaker copy becomes the hole; the strict copy passing review hides it (real case: a string-matching redirect validator accepted an external origin while a URL-parsing twin existed).

- Security-critical validation (redirect targets, path/origin checks, authorization predicates, sanitizers): **one implementation**, imported everywhere.
- **Validate at point of use, not only at storage**; "checked before save" holds only while one writer remembers.
- Found a second copy: delete it, don't fix it in place.

## Every path you write in a document must be one you opened

Paths are easy to infer wrongly with confidence (real case: six plausible paths, none existed: singular vs plural dir, wrong suffix, wrong migration extension, a type living inside another file). **Open or list each path before writing it**; a path to a nonexistent file invites someone to create a duplicate. Same for asserted behavior: verify or mark unverified, or a reviewer may fail a correct implementation.

## UI verification order: DevTools first, Playwright last

**Mandatory order.** Writing Playwright first means guessing selectors in a loop; real selectors come only from a running page.

1. Start the app
2. Open the page via `chrome-devtools` MCP; manually walk the golden path, click real buttons, fill real forms
3. Accessibility snapshot: record each element's role, name, level exactly
4. Attributes not in the snapshot (type, name, id): read via script evaluation, don't infer
5. Console clean, no 4xx/5xx, layout holds on desktop and 375px with no horizontal scroll
6. Screenshot each important step (reused as E2E evidence)
7. **Only then** write the Playwright script with those exact roles and names: the E2E recording (see Feature E2E Test Report), or an automated test if the user wants one (Code Work Rules #7)
8. Run until green

Selectors: label/role first (survive visual changes, test accessibility); CSS/id only as last resort. Backend: call the endpoint for real; check success **and** failures (no token, expired token, insufficient permission, nonexistent ID).

## Weak foundation found: fix it now

Fix it in the same session, or if too big, record it as separate work and tell the user plainly. Counts as a weak foundation:

- CI not running lint, type check, tests, or build, or not running on PRs
- No lint in a repo with product code (missing tests: suggest, don't add unasked, see Code Work Rules #7)
- Warnings piling up while lint passes (trains people to ignore output)
- A linter autofix that breaks formatting: disable the rule, write why in the config
- Config that should match across repos but drifted
- Rule documents that don't match the repo (a lying doc is worse than none)
- Hardcoded secrets, tracked `.env`, test output missing from `.gitignore`
- Tests guessing selectors instead of using a real page scan

Small and same-area fixes ride along; large or everyone-affecting ones (rule docs, tooling config) get their own change.

