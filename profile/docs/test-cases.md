# Test cases: positive, negative, edge (PC, NC, EC)

Read this before writing the scenario table of a design brief, an E2E plan, or manual QA cases. The goal: QA finds nothing the brief did not already answer. A case found by QA after the build costs a revision; the same case in the brief costs one table row.

## How many

| Type | Minimum per AC | What it proves |
|---|---|---|
| **PC**, positive | 1, plus one per role, mode, or variant that behaves differently | The AC works |
| **NC**, negative | 2 | A wrong input, actor, state, or a failure is refused cleanly, and nothing is half saved |
| **EC**, edge | 2 | Unusual but valid use still works |

- The minimum is a floor. Walk the whole list below for every feature; each line gives a case or the words "not applicable" with the reason.
- A change to an existing feature also gets one PC for each neighbouring flow it could break.
- Trivial work (copy change, one-line fix) is exempt.
- Do not pad: two rows that fail for the same reason are one case.

## Walk this list

| Area | Ask |
|---|---|
| Input | Empty, only spaces, wrong format, one below and one above the limit, longest text, emoji and non-Latin, pasted text, zero and negative numbers, decimal comma or point |
| Permission | Signed out, session expires halfway, wrong role, someone else's record, the role changes while the screen is open |
| State | Already done, cancelled, expired, deleted by someone else, opened from an old link or notification |
| Repeat and order | Double tap, back button, reload halfway, two tabs or devices, two people at the same moment, steps in another order |
| Network and services | Offline, slow, lost right after sending, server error, third-party service down, retry does not duplicate |
| Data | None yet, exactly one, very many, missing optional fields, broken or missing image, old records from before this change |
| Time | Midnight, end of month, time zone, clock of the device is wrong, schedule runs twice or not at all |
| Money and counts | Rounding, zero, refund, quota exactly used up, total equals the sum of its rows |
| Screen | 375px, largest font size, dark and light, long names, keyboard covers the field, landscape when supported |
| Device | Low-end phone, permission denied, app in the background, screen off, call or other app interrupts |
| Version | Old app with new server, new app with old data, the feature switched off |
| After the action | List, counter, notification, email, history, and export all show the same result |

## Writing one

- IDs: `PC1`, `NC1`, `EC1`. The same ID is used in the brief, the E2E report, and the QA sheet, so nobody writes the case twice.
- Columns: ID, scenario, trigger, expected behavior, AC. The expected behavior can be judged right or wrong: the exact message, status, or number, and what must **not** change. "Works normally" is not an expected result.
- Every NC says what the user sees and what they can do next.

## When

1. **In the brief, before code.** An unclear expected behavior is a question for the user now, not a finding for QA later.
2. **Before saying the build is done:** go through every row and mark it passed, failed, or not tested with the reason.
3. **QA or the user still finds one:** add it to the table, fix it, and check whether the same area has more like it.
