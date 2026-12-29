# Design brief: brainstorming, contents, template

Detail for the design brief rule in `AGENTS.md`.

## Brainstorming: dig before concluding

Use the `superpowers:brainstorming` skill when available, so the session follows a structured flow. Always ask back before locking a direction; agreeing with the first idea is echoing. Ask in stages, only as needed, and dig again when an answer shifts direction. Stop when answers no longer change the plan. If the user knows exactly what they want and says no discussion is needed, move on. Worth asking:

- The real problem, not the user's pre-chosen solution
- Who uses it and their workflow today
- What happens if it isn't built ("nothing much" = maybe not yet)
- Constraints: deadlines, backward compatibility, legacy data, affected teams
- How success is measured
- Awkward cases: empty data, denied access, concurrent edits, half-failed state

## Brief shape and contents

HTML, not markdown, at `docs/<feature>/index.html`. Written after architecture decisions are locked, before or alongside the implementation plan; it complements brainstorming → spec → plan.

**One brief per feature or discussion (MANDATORY).** All aspects of the same feature (mobile, desktop, pages, flows) go into ONE file as sections (TOC with anchors if long). Wrong: `docs/x-mobile/`, `docs/x-desktop/`. Right: `docs/x/index.html`. New folder only for a genuinely different feature.

Required contents (drop one only when it truly does not apply, and say why in the brief):
1. **Summary:** what and why (problem, before vs after)
2. **Tasks and acceptance criteria:** when the work comes from ClickUp, Jira, Flownest or another tracker, name every task (ID, title, link) and quote each AC as written
3. **Build and architecture decisions:** every fork plus reasoning (repo/target, reuse vs new, status/enum...)
4. **Flow diagram:** Mermaid flowchart per main flow (trigger, decision, outcome)
5. **Sequence diagram:** Mermaid `sequenceDiagram` when more than one system or actor exchanges calls
6. **Data model (ERD):** Mermaid `erDiagram` when data is added or changed; new fields marked
7. **System and actor map:** high-level plan picture, no paths or line numbers (those belong in `docs/maps/`)
8. **Screens and prototype:** every screen that changes, with its states (empty, loading, error, success), on desktop and mobile, plus the component table. See "The prototype" below
9. **Test cases:** positive, negative and edge cases (PC, NC, EC) with expected behavior. Read `test-cases.md` in this folder first: at least 1 PC, 2 NC and 2 EC per AC
10. **Answered questions and next steps:** a record of every question asked in the CLI and the answer chosen, see "Questions are asked in the CLI" below
11. **Decisions the agent made:** every choice taken without asking the user (mandatory under `/goal` and auto mode, and whenever there is one): the decision, why, the alternative rejected, how to reverse it. A read-only table; the user reverses one by naming its ID in the chat
12. **Decision and change history:** every decision and every change to the brief, with date and who decided. Never optional, updated in the same edit as the change. Includes the table **Different after the build**: planned, built, why, who decided

The header always shows status, date, owner, tasks, and the **branch** the feature lives on.

Add when relevant (the template has an example of each, sections A to E):
- **Success measure and out of scope**, inside the summary: how we know it worked, and what is deliberately not built
- **API contract:** method, path, auth, request, success and error responses, when an endpoint is added or changed
- **States and transitions:** Mermaid `stateDiagram-v2`, when a record has a lifecycle
- **Permission matrix:** role by action, when roles differ; enforced on the server
- **Rollout and rollback:** migration, feature flag, existing data, how to undo
- **Event tracking:** event, when it fires, properties, screen, the question it answers. When the success measure needs data, or the app already tracks this area. Read the app's existing events first and follow their naming; no personal data in properties
- **Anything else the feature needs** (section F and after): notification and email copy, plan limits, a comparison of concepts, third-party costs. Only what changes how it is built or approved

Technical: `index.html`, plus `prototype.html` when there is a UI, Mermaid via CDN (`mermaid@11`), inline CSS, no build step. **Verify it renders** (no Mermaid parse errors; avoid raw `&` and `>` in node labels). Language: the project's rule; with none, the language the user prompts in. Translate the template's headings and labels too and set `<html lang>` (`id`, `en`); technical terms stay in English.

### Template (start here, never from a blank page)

**Copy the folder `__CONFIG_DIR__/templates/design-brief/`** even when the repo already holds briefs in another style (those are older; do not copy them), unless the user asked otherwise in this session or the project's `AGENTS.md` names another template by path. Copy it to `docs/<feature>/` and replace its example content. It carries the standard look: sticky table of contents, status chips, decision cards, the three Mermaid diagram types, live phone and desktop frames, and the negative scenario table. A brief of black text on a white page with no CSS is a defect. Cards stay plain: no coloured stripe on a card edge (`border-top`, `border-left`). To mark a card red or green (before vs after, bad vs good), colour its `.label` pill, as the template does. If the repo already has briefs with their own style, follow those instead. The user may ask to change the template: edit the template files, so the next brief inherits it.

### The prototype (every feature with a UI)

`prototype.html` is where the screens live. The brief loads them in frames, so a screen is written once and both always match.

- **The app's design system, not a lookalike.** Find the app's tokens and component CSS first, paste or link them in the `design-system` style, and use the real class names. An app that is not web (Flutter, native): turn its theme into CSS variables with the same names, and put the widget names in the component table.
- **New CSS is kept apart** in the `new-components` style. Each new component is a row marked "New" in section 8.2, reused ones carry their name in the app. This is the build list for whoever implements it.
- **One `<section data-state="S1">` per state**, and the same code is the `id` of that screen in the brief. Notes under each screen: route, event, the AC or scenario it covers.
- **It can be clicked through:** `data-go="S2"` moves between states; the main flow works from the first screen to the last.
- **Every screen is reachable without the picker:** the `‹` and `›` buttons and the left and right arrow keys step through all states in order. Keep the engine script and the bar as they are in the template.
- **Never a dead end.** Keep the top bar: "Back to design brief" returns to the screen being viewed. Every page added to the brief needs the same way back.
- **Check before reporting done:** brief to prototype and back from two screens, every state in the picker, 1280px and 375px, no console error.

Skeleton of the template, for harnesses that cannot open the file:

```html
<nav class="toc">…anchors to every section…</nav>
<header><h1>Feature name</h1><p class="lede">one-sentence purpose</p><div class="chips">status · date · owner · tasks · branch</div></header>
<section id="summary">    problem, before vs after (two columns)</section>
<section id="tasks">      table: task ID + link | AC quoted | where the brief covers it</section>
<section id="decisions">  one card per fork: options, choice, reason</section>
<section id="flow">       <pre class="mermaid">flowchart TD …</pre></section>
<section id="sequence">   <pre class="mermaid">sequenceDiagram …</pre></section>
<section id="erd">        <pre class="mermaid">erDiagram …</pre></section>
<section id="actors">     system and actor map</section>
<section id="mockups">    one block per state (id S1, S2...): notes, link to prototype.html#S1, frames of prototype.html?embed#S1; component table</section>
<section id="negative">   table: ID (PC, NC, EC) | scenario | trigger | expected behavior | AC</section>
<section id="next">       table: ID | question | options offered | answer chosen | decided by; agent decisions; next steps</section>
<section id="history">    table: date | decision or change | decided by; table: planned | built | why | decided by</section>
<!-- when relevant: #api contract table, #states stateDiagram-v2, #permissions matrix, #rollout, #events table -->
```

## Questions are asked in the CLI, the brief records the answers

A question that sits in the brief makes the user leave the terminal, answer on a page, and paste the result back. Ask it where the user already is.

1. **Before writing the brief:** ask every open decision with the question tool (`AskUserQuestion`), recommended option first and labelled "(Recommended)", each option with its consequence in one sentence. The tool takes up to 4 questions per call: group related ones, and make another call for the rest. No such tool: a short numbered list in the chat, then wait.
2. **A question that appears while writing:** ask it then, in the CLI. Do not park it in the brief.
3. **A question about a mockup or diagram:** open the brief in the browser first, then ask in the CLI.
4. **Approval is the last question:** "Approved, start the build (Recommended)" or "Revise first".
5. **Record each answer in the same turn:** a row in section 10 (question, options offered, answer, who, date), and update the sections the answer changes. An architecture fork also gets its card in section 3.

The user cannot answer because someone else decides (PM, infra): record the row as **Waiting for <who>**, name it in the chat message, and ask again before building the part that depends on it.

**Auto mode and `/goal`:** no questions. Decide, record it under "Decisions the agent made", and list the ones worth reviewing with their IDs in the final chat message. The status chip and the OK row say **"Auto mode, not reviewed by the user"**, never approved, until the user approves.

### After the build

Compare the result with the brief. Every difference gets a row in **Different after the build** (planned, built, why, who decided), and the section it affects is corrected. No difference: the table says so. In an interactive session, a difference that changes scope, behavior or data is asked in the CLI **before** it is built, not explained afterwards.

An old brief that still has the answer form and Copy prompt button: when you update it, replace the form with the recorded answers.
