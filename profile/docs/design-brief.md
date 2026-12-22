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
8. **Mockups:** real HTML/CSS for every screen that changes, with its states (empty, loading, error, success)
9. **Negative scenarios:** edge case table with expected behavior
10. **Open questions and next steps:** every question that needs an answer is an interactive control, see "Open questions the reader can answer" below
11. **Decisions the agent made:** every choice taken without asking the user (mandatory under `/goal` and auto mode, and whenever there is one): the decision, why, the alternative rejected, how to reverse it. In the template each one is a control the reader answers with "Agree" or "Change", feeding the same copyable prompt
12. **Decision and change history:** every decision and every change to the brief, with date and who decided. Never optional, updated in the same edit as the change

The header always shows status, date, owner, tasks, and the **branch** the feature lives on.

Add when relevant (the template has an example of each, sections A to D):
- **Success measure and out of scope**, inside the summary: how we know it worked, and what is deliberately not built
- **API contract:** method, path, auth, request, success and error responses, when an endpoint is added or changed
- **States and transitions:** Mermaid `stateDiagram-v2`, when a record has a lifecycle
- **Permission matrix:** role by action, when roles differ; enforced on the server
- **Rollout and rollback:** migration, feature flag, existing data, how to undo

Technical: single self-contained `index.html`, Mermaid via CDN (`mermaid@11`), inline CSS, no build step. **Verify it renders** (no Mermaid parse errors; avoid raw `&` and `>` in node labels). Language: the project's rule; with none, the language the user prompts in. Translate the template's headings and labels too and set `<html lang>` (`id`, `en`); technical terms stay in English.

### Template (start here, never from a blank page)

**Copy `__CONFIG_DIR__/templates/design-brief.html`** even when the repo already holds briefs in another style (those are older; do not copy them), unless the user asked otherwise in this session or the project's `AGENTS.md` names another template by path. Copy it to `docs/<feature>/index.html` and replace its example content. It carries the standard look: sticky table of contents, status chips, decision cards, the three Mermaid diagram types, phone and desktop mockup frames, and the negative scenario table. A brief of black text on a white page with no CSS is a defect. Cards stay plain: no coloured stripe on a card edge (`border-top`, `border-left`). To mark a card red or green (before vs after, bad vs good), colour its `.label` pill, as the template does. If the repo already has briefs with their own style, follow those instead. The user may ask to change the template: edit the template file, so the next brief inherits it.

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
<section id="mockups">    .phone / .desktop frames with real HTML/CSS, one per state</section>
<section id="negative">   table: # | scenario | trigger | expected behavior</section>
<section id="next">       interactive questions + generated prompt with a copy button, next steps</section>
<section id="history">    table: date | decision or change | decided by</section>
<!-- when relevant: #api contract table, #states stateDiagram-v2, #permissions matrix, #rollout -->
```

## Open questions the reader can answer

A question buried in a paragraph gets no answer. In the brief, every open question is a control the reader can use, and the page turns the answers into one prompt to paste back into the agent.

| Kind of question | Control |
|---|---|
| Pick one of several options | Radio buttons, the recommended option first, pre-selected, labelled "(Recommended)" |
| Pick any number | Checkboxes, recommended ones pre-ticked |
| Yes or no, approve or not | One checkbox, or two radios when "no" needs to be explicit |
| A value or an explanation | Free-text field with a placeholder showing the expected shape |

Every question also gets an optional note field. Under the questions sits a read-only box holding the generated prompt (question ID, question, answer, note) and a **Copy prompt** button. The prompt updates as the reader answers. The template implements this with `data-q` blocks and a small script: copy that block, do not rewrite it.

Before reporting the brief done, open it, press Copy prompt once, and confirm the button turns to "Copied". No button means the block was rewritten: copy it back from the template.

After writing the brief, tell the user: answer in the page, press Copy prompt, paste here.
