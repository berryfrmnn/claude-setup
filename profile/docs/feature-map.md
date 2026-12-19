# Feature Map: contents, skeleton, anchors

Detail for the Feature Map rule in `AGENTS.md`. A Feature Map is a verified map of a feature's code at `docs/maps/<feature-name>.md`.

## Required contents

1. **Provenance:** trace date, re-verify date, confidence, **commit SHA traced against**
2. **What it does:** 1 or 2 plain-language paragraphs from the user's view
3. **Depends on / Depended on by:** `[[other-map-name]]` links
4. **Entry points:** routes, methods, auth, handler
5. **Key files:** symbol anchors plus one sentence each on why
6. **Data:** model, branching fields, naming traps
7. **Flows:** one per main scenario, down to the functions called
8. **Known bugs / smells:** recorded, not fixed; open or not at last verification
9. **Gotchas:** traps for the next person (often the most valuable part)
10. **Scope, not traced:** mandatory, so a gap isn't read as a finding

## Skeleton

Drop sections that don't apply and say why.

```markdown
# Feature: <Feature Name> (<actions covered>)

**Status:** traced <YYYY-MM-DD> · **Confidence:** verified | partial | inferred
**Traced against:** <commit-sha> (<branch>, <YYYY-MM-DD>)
**Anchors:** symbol-first (`` `path` → `symbol()` :line ``)
**Traced during:** <context, e.g. standalone, or alongside change X>

## What it does
## Depends on
- [[other-map]]: <why>
- <untraced system>: **Not traced** (see §Scope)
## Depended on by
## Entry points
| Route | Method | Auth | Handler |
|---|---|---|---|
## Key files
- `path/to/file` → `symbol()` :line : <why it matters>
## Data
## Flows
### <flow name>
## Known bugs / smells
**Recorded, not fixed.**
1. **<title>** (`path` → `symbol()` :line): <symptom, impact, direction>
## Gotchas
1. **<trap>**: <why dangerous>
## Scope: not traced
- **<area>**: <how far known, what was not read>
```

Maps are written in **English** (readers are agents and engineers), an exception to Document Writing Style for maps only.

## Anchor rules

Format: symbol first, line second: `` `path/file.py` → `function_name()` :136 `` or `` `templates/page.html` → `"marker text"` :278-293 ``. **The symbol is authoritative; the line is a hint.**

- Always re-resolve the symbol before acting; never trust the line number alone.
- **An unchanged file does not prove the anchor is correct**: a wrong original trace stays wrong forever.
- **Never certify anchors from `git diff` alone**: it answers "changed?", not "correct?".
- Wrong anchor found: fix it and report the map was previously incorrect.
- Run the project's anchor checker if one exists. If none and maps are growing, build one.

## Honesty

State confidence and lower it when you haven't read everything. "Route confirmed, body not read" is a valid sentence. Record bugs, don't fix them mid-trace (a fix is its own reviewed work). Mark conclusions drawn from patterns rather than code.

