# Security audit: brief and tracking

Detail for Code Work Rule 1 in `AGENTS.md`. The audit runs only when the user picks it.

When picked, the audit covers the twelve areas in `agents/agent-security.md` (code, secrets in code and at rest, credential hardening, message integrity, trust boundaries and internal routes, abuse and business logic, outbound calls, output consumed by others, dependencies, config, operational readiness, regression coverage). Report exactly, including when clean, and say which areas were checked.

The audit brief names three things, because a diff-only audit once reported "no Critical or High" while a live test found one Critical and four High:
- **The paths the change runs through in existing code**, not only the diff (senders, signers, shared validators, payment step, auth guard).
- **The production branch** to compare against.
- **Which environments allow passive or bounded dynamic checks** (dev/local only, never production payloads).

**Every row of the audit's tracking table becomes a ticket or a named accept-risk decision.** A finding left as a note in a report counts as lost.

