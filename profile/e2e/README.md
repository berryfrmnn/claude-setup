# E2E recorder

One run of a scenario file gives three things at once: a **video**, a **screenshot per step**, and a **results file**. Screenshots only (much faster, no video): run with `E2E_VIDEO=0` or set `video: false` in the spec; the report then shows the step table without a player. `build-report.mjs` turns them into the interactive HTML report.

Playwright is only the camera here. Find real selectors first by walking the flow in DevTools.

## Setup (once)

```bash
cd __CONFIG_DIR__/e2e && npm install
```

It uses the Google Chrome already installed (`channel: 'chrome'`), so no browser download is needed. Works on macOS, Linux and Windows.

On Windows, import the recorder as a URL: `file:///C:/Users/<name>/.claude/e2e/recorder.mjs`. Node does not accept a bare `C:/...` path in `import`.

## Try the example

```bash
cd __CONFIG_DIR__/e2e
node example/invite.e2e.mjs /tmp/e2e-example    # records 4 scenarios against a bundled demo app
node build-report.mjs /tmp/e2e-example          # writes /tmp/e2e-example/index.html
```

## Report folder layout

```
docs/reports/<FEATURE_FOLDER>/
  report.json          meta, tasks with their AC, regressions (you write this)
  scripts/*.e2e.mjs    scenario files (you write these)
  results/*.json       one per scenario (recorder output)
  media/*.webm *.jpg   videos and screenshots (recorder output)
  index.html           the report (build-report.mjs output)
```

## Scenario file

```js
import { runScenario } from '__CONFIG_DIR__/e2e/recorder.mjs';

await runScenario({
  id: '02', slug: 'invite-invalid-email', title: 'Reject an invalid email',
  type: 'negative',                       // positive | negative | edge
  out: '/abs/path/docs/reports/TEAM_INVITE',
  baseURL: 'http://localhost:3000',
  // optional: viewport {width,height}, slowMo, headless, timeout, channel
}, async (S) => {
  await S.step('Send the form with a malformed email', {
    expected: 'The API answers 422 and the page shows a validation error.',
    ac: ['TASK-101#AC3'],                 // "<task id>#AC<number>", matches report.json
    expectStatus: [422],                  // statuses this step expects; others are logged as problems
    verifiedBy: 'UI',                     // UI | API | DB query | log
  }, async () => {
    await S.page.goto('/team');
    await S.act(S.page.getByLabel('Email'), 'type', 'not-an-email');
    await S.act(S.page.getByRole('button', { name: 'Send invite' }));
    return (await S.page.getByRole('alert').innerText()).trim();   // becomes "actual"; throw = failed
  });
});
```

| `S.` | Does |
|---|---|
| `step(title, opts, fn)` | One audited step: caption in the video, screenshot, pass or fail. A failed step stops the scenario unless `opts.soft` is true |
| `act(locator, kind, value)` | Visible action with cursor and outline. `kind`: `click` (default), `fill`, `type`, `select`, `check` |
| `until(fn, what, ms)` | Poll until `fn` returns a truthy value |
| `skip(title, opts, reason)` | Record a step that could not run. Counted as skipped, never as passed |
| `caption(text)` | Show a caption without recording a step |
| `page`, `ctx` | The Playwright page and context |

## report.json

```json
{
  "title": "Team invite",
  "lang": "en",
  "summary": "One sentence on what was verified.",
  "environment": "staging", "date": "2026-01-15", "build": "commit abc1234", "tester": "agent",
  "evidence": "invitation id 8f2c...",
  "tasks": [
    { "id": "TASK-101", "title": "Invite member by email", "url": "https://tracker/TASK-101",
      "ac": ["AC1 text as written in the tracker", "AC2 text", "AC3 text"] }
  ],
  "mediaBaseUrl": "https://<bucket-or-cdn>/e2e/<feature>/",
  "branches": [
    { "role": "feature", "name": "feat/wallet" },
    { "role": "dev", "name": "wallet-devv2" },
    { "role": "staging", "name": "wallet-staging" }
  ],
  "attention": [
    { "audience": "Tech lead | VP | CTO | Stakeholder", "level": "blocker | decision | info",
      "title": "", "detail": "why it matters", "action": "what they need to do" }
  ],
  "agentDecisions": [
    { "title": "what was decided without asking", "reason": "", "alternative": "what was rejected",
      "impact": "", "reverse": "how to undo it", "action": "none | confirm | decide" }
  ],
  "indexes": [
    { "table": "", "index": "(field_a, field_b)", "query": "what it serves",
      "dev": "exists | requested | needed", "staging": "exists", "production": "needed", "owner": "who creates it" }
  ],
  "indexDoc": "docs/db-index/<feature>.md",
  "regressions": [
    { "title": "", "trigger": "", "symptom": "", "rootCause": "", "expected": "", "scenario": "02" }
  ]
}
```

An AC that no step references shows up in the report as **NO SCENARIO**. That is intended: a gap must be visible.

## Rules

- Read test accounts from a local file at run time. Never hardcode or print credentials.
- Dummy users use `@yopmail.com`.
- A failed step stays failed in the report. Fix the product, record again, and add the bug to `regressions`.
- `media/` never goes into git. Add `docs/reports/**/media/` to `.gitignore`, upload the folder to the project's object storage, set `mediaBaseUrl` in `report.json`, and rebuild. Leave `mediaBaseUrl` out to keep the report reading local files.
- Smaller files: `ffmpeg -i in.webm -c:v libvpx-vp9 -crf 40 -b:v 0 -r 20 -an out.webm`.
