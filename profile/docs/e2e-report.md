# E2E report: test plan, recording, report, regression suite

Detail for the E2E rule in `AGENTS.md`.

## Concept first: the test plan comes before any recording

The plan is what makes one pass enough. Recording without it means re-recording for every forgotten case.

1. **Collect the acceptance criteria.** Work from ClickUp, Jira, Flownest or another tracker: read the task through its tool, then list every task (ID, title, link) and quote each AC as written. No tracker: derive the criteria from the request and the design brief, and say so.
2. **Write the scenario table** before touching the recorder: ID, type, task and AC covered, preconditions and test data, steps, expected result.
   - **Positive** scenarios: the golden path of every AC.
   - **Negative** scenarios are mandatory, not optional: invalid input, missing required field, no session, wrong role or someone else's record, duplicate submit, expired or already-used state, upstream failure. A report with only positive cases is incomplete.
   - **Edge** scenarios: empty data, limits, long text, reload mid-flow, 375px width.
   - Every AC maps to at least one positive scenario, and to a negative one wherever a failure mode exists. An AC with no scenario is written down as a gap, never left out.
3. **Show the scenario table to the user** in chat (or in the brief) before recording when the feature is large; in auto mode, continue without waiting.
4. **Find real selectors** by walking the flow once through DevTools (see "UI verification order" in `verification.md`).

## Recording: one run gives video, screenshots, and results

Use the recorder at `__CONFIG_DIR__/e2e/recorder.mjs` (Playwright as the camera). One scenario file per feature area; each `step()` produces, in the same run:

- a **video** (`.webm`) of the whole scenario, with a caption bar naming the current step, a visible cursor dot, and an outline on the element being used
- a **screenshot** per step, taken with the caption hidden
- a **result row**: title, expected, actual, pass or fail, timestamp in the video, the task and AC it proves
- every console error and every 4xx/5xx response; a negative step that expects a 4xx declares it, anything else is listed as a problem

Scenario files and raw output live beside the report in `docs/reports/<FEATURE_FOLDER>/scripts/` while recording. Read test accounts from a local file at run time and never print credentials. Usage and API: `__CONFIG_DIR__/e2e/README.md`.

A failed step is reported as failed with its real message. Never re-record until green and hide the failures: fix the product, then record again, and keep the bug in the regression catalog.

## Report shape and contents

A verified report, not a tutorial. **Location (fixed):** `<repo-root>/docs/reports/<FEATURE_FOLDER>/` with `index.html` plus `media/` (videos and screenshots). Not `docs/<feature>/`, that is the brief. Build it with `node __CONFIG_DIR__/e2e/build-report.mjs <report-folder>`, which turns the recorder's results into the standard interactive page (example of the output: `__CONFIG_DIR__/templates/e2e-report-example/index.html`). The user may ask to change the look: edit `build-report.mjs`.

The report is the final record of the feature: what leadership reads to decide on a release. So it carries more than test results.

0. **Branch pills under the title and subtitle**, never above the title: every branch the feature lives on, with its role and a colour per role (`feat/wallet`, `wallet-devv2`, `wallet-staging`). No branch recorded is shown as a gap
1. **Summary** plus verification status: environment, date, build or commit, counts of passed, failed, skipped, entity/order ID used as evidence
2. **Needs attention (tech lead, VP, CTO, stakeholders):** mandatory section. One row per item someone above the team must know or decide: unproven AC, a production index to create, a risk accepted, a config or secret to set, a migration to run, a scope cut, a cost. Each row names who it is for, the level (blocker, decision, info), why it matters, and the action needed. Nothing to raise: the section says so
3. **Decisions the agent made:** mandatory under `/goal` and auto mode, and whenever the agent chose something without asking: the decision, why, the alternative rejected, its impact, how to reverse it, and what the reader should do (nothing, confirm, or decide)
3b. **Database indexes:** mandatory whenever the work adds or changes a query. Per index: table or collection, fields, the query it serves, its state in each environment (exists, requested, needed, checked not guessed), and who creates it. Links to `docs/db-index/<feature>.md`. No index involved: the section says so
4. **Tasks and AC coverage matrix:** every task and AC, the scenarios that prove it, and its status. Multi-variant features test **every variant**
5. **Every scenario** (positive, negative, edge) with its **video player and chapters**: clicking a step seeks the video to that step
6. **Step table per scenario:** action, expected, actual, pass or fail, screenshot, how verified (UI, query, log)
7. **Problems found:** console errors and failed requests captured during the run
8. **Regression catalog:** every fixed bug mapped to a scenario (trigger, symptom, root cause, expected behavior, repro)

**Verify the report before calling it done:** it opens with no console error, every video has a duration above zero and seeks from a chapter click, every screenshot loads. Media never goes into git: see "Where the media lives" below.

## Where the media lives: out of git, in object storage

A report carries videos and dozens of screenshots. Committed, they bloat the repository forever and ride along to production with every merge.

1. **Ignore before the first commit.** Add to the repo's `.gitignore`, and check with `git status` that nothing under `media/` is staged:
   ```
   docs/reports/**/media/
   *.webm
   *.mp4
   ```
   Media already tracked is not removed by `.gitignore`: untrack it with `git rm -r --cached <path>` in its own change.
2. **What stays in git:** `index.html`, `report.json`, `results/*.json`, and the scenario scripts. They are small and are the record.
3. **Store the media in object storage.** Use what the project already has: S3 or an S3-compatible bucket, or another platform that serves files by URL (the team's cloud storage, the tracker's attachments). The project's `AGENTS.md` names the bucket and prefix; if it names none, ask once and suggest writing the answer there.
4. **Uploading is publishing: get the user's go-ahead** the first time, naming the destination. Never create a bucket, change its access policy, or make objects public on your own. Before uploading, look through the screenshots and videos for credentials, tokens, and personal data; test accounts use `@yopmail.com` for this reason.
5. **Point the report at it.** Set `mediaBaseUrl` in `report.json` to the uploaded folder's URL and rebuild: every video and screenshot in `index.html` then loads from storage. Open the rebuilt report and confirm the videos play and the images load from the new URL.
6. **Another team needs the report: zip it and send it by hand**, rather than giving them repository or bucket access:
   ```bash
   cd docs/reports && zip -r <FEATURE_FOLDER>-e2e-report.zip <FEATURE_FOLDER> -x '*/scripts/.raw-video/*'
   ```
   Build that copy without `mediaBaseUrl`, so it opens offline from the zip.

No storage available and nobody to ask (an unattended run): keep the media local and ignored, say so in the report, and list the upload as a "Needs attention" item.

## Which browser tool for which job

| Job | Tool | Why |
|---|---|---|
| Tracing an error, reading console and network, inspecting a live page | `chrome-devtools` MCP | It sees the real page the user sees |
| Anything that needs the user's logged-in session: smoke test on a dev server, staging, or production | `chrome-devtools` MCP | It works in the user's Chrome, already logged in. Never type the user's credentials |
| Local testing where the test creates its own accounts and data | Playwright | Clean isolated browser, repeatable, no leftovers in the user's session |
| E2E recording with video | Playwright (the recorder) | Against local, with accounts the scenario creates (`@yopmail.com`) |

Priority when both could do it: DevTools first, then Playwright. Smoke tests on shared environments are read-mostly: no destructive action on staging or production without the user's go-ahead.

## Keep the scenarios as a regression suite

After an E2E or smoke run the selectors, buttons, test data and scenarios are known. Throwing that away means rediscovering it next time. So after the run, ask once (recommended option first):

1. **Keep the scenarios as an automated regression suite (Recommended)**
2. Keep them only as report evidence

When kept:

- Move the scenario files to the project's test folder (its convention; none: `e2e/<feature>.e2e.mjs`), importing the recorder from `__CONFIG_DIR__/e2e/recorder.mjs`.
- Each file exits non-zero when a step fails, so `for f in e2e/*.e2e.mjs; do node "$f" /tmp/e2e-run || exit 1; done` works locally and in CI.
- Scenarios create their own accounts and data and clean up after themselves. No credentials in the files: read them from a local, ignored file or from environment variables.
- Keep the suite small: the golden path of each AC plus the negative cases that guard money, permissions, and data loss. A suite nobody can keep green is worse than none.
- A later change that breaks a scenario: fix the code or update the scenario in the same change, and say which.
- Write down how to run it in the project's `AGENTS.md` (one line).

Only scenarios that run against local with self-made accounts become automation. Smoke checks that depend on the user's logged-in session stay manual, through DevTools.
