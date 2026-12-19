---
name: nng-ux-heuristics
description: Jakob Nielsen's 10 usability heuristics as a practical checklist for web and mobile screens, with the 0-4 severity scale and a finding format. Use when designing or changing a screen a user sees, reviewing a UI, or writing error messages and empty states.
---

# Usability heuristics: checklist and severity

Nielsen's 10 heuristics are rules of thumb for spotting usability problems. They are not laws and they carry no numbers: a heuristic says where to look, the real screen and the real user say whether it is a problem.

Three rules for using this skill:

1. **The project's design system and existing patterns come first.** A heuristic never justifies a component, colour, or flow that breaks the product's own conventions. Conflict: report it, do not resolve it yourself.
2. **Judge the rendered screen, not the code.** Open the page, use it, then write the finding.
3. **No invented evidence.** Never attach a percentage, a multiplier, or "studies show" to a finding unless you can cite the source. Describe what the user sees and what goes wrong.

## The 10 heuristics, with what to check

| # | Heuristic | Check on the screen |
|---|---|---|
| H1 | **Visibility of system status** | Does every action give feedback (loading, saved, failed)? Does a slow step say what it is doing? Can the user tell where they are? |
| H2 | **Match between system and the real world** | Are labels in the user's words, not internal or database terms? Is information in the order the user thinks about it? |
| H3 | **User control and freedom** | Can the user back out, cancel, close, undo? Is the exit visible? Does a mistake cost a full restart? |
| H4 | **Consistency and standards** | Does the same word, icon, colour, and position mean the same thing everywhere in the product? Does it follow platform conventions? |
| H5 | **Error prevention** | Are impossible or dangerous inputs prevented (constraints, sensible defaults, disabled states with a reason)? Is an irreversible action clearly marked? |
| H6 | **Recognition rather than recall** | Is what the user needs visible on this screen, or must they remember it from another one? Are options shown instead of typed from memory? |
| H7 | **Flexibility and efficiency of use** | Is the common path short? Are there shortcuts or bulk actions where users repeat work, without getting in a beginner's way? |
| H8 | **Aesthetic and minimalist design** | Does every element on the screen serve the task? Is the primary action obvious? Is rarely needed information out of the way? |
| H9 | **Help users recognize, diagnose, and recover from errors** | Does the error say, in plain language, what happened and what to do next? Is it shown next to the field or action that caused it? |
| H10 | **Help and documentation** | Where the screen is not self-explanatory, is there short help in context (hint text, empty state guidance)? |

## States every screen must be checked in

A screen reviewed only with ideal data is not reviewed. Check each state that can occur:

- **Empty:** no data yet. Says what belongs here and how to add the first item.
- **Loading:** shows that something is happening; layout does not jump when data arrives.
- **Error:** request failed, validation failed, permission denied. Message is specific and recoverable.
- **Partial and extreme:** one item, hundreds of items, very long text, missing optional fields.
- **Success:** the user can tell the action worked and what to do next.

## Trade-offs, not absolutes

Heuristics pull against each other. Name the trade-off instead of applying one blindly:

- **Confirmation vs undo (H3, H5):** a confirmation dialog on every action trains users to click through. Prefer undo for reversible actions; keep confirmation for what cannot be undone.
- **Validation timing (H5, H9):** validating while the user is still typing shows errors too early. Validate when the user leaves the field or submits, and clear the error as soon as it is fixed.
- **Status vs minimalism (H1, H8):** show status that changes what the user does; drop status that is only decoration.
- **Consistency vs a better local solution (H4):** a one-off improvement that breaks the pattern usually costs more than it gives. Raise it as a product-wide change.

## Severity scale (0 to 4)

| Rating | Meaning | Action |
|---|---|---|
| 0 | Not a usability problem | None |
| 1 | Cosmetic: noticed, does not slow anyone down | Fix when convenient |
| 2 | Minor: causes hesitation or a small detour | Fix in normal priority |
| 3 | Major: users get stuck, make errors, or need help | Fix before release |
| 4 | Catastrophe: the task cannot be completed, or data or money is lost | Blocks release |

Rate by three questions: how many users hit it, how much it costs them each time, and whether they can get past it on their own. When unsure between two ratings, pick the lower one and say why.

## Finding format

```
ID:           UX-<n>
Where:        <screen> > <section> > <component>, state: <empty|loading|error|...>
Heuristic:    H<n> <name>
Severity:     <0-4>, <one-line reason>
What happens: <what the user sees and does, in behavioural terms>
Why it hurts: <what the user expected, and what it costs them>
Evidence:     <screenshot or exact steps to reproduce>
Suggestion:   <the outcome wanted; name an existing component or pattern if one fits>
```

Describe the problem before the fix, and write from the user's side: "the user cannot tell which filter is active", not "the chip lacks a selected style".

## Limits of a heuristic review

A heuristic review by one evaluator finds likely problems, not all problems, and it produces opinions, not measurements. It does not replace watching real users or reading real analytics. Say so in the report instead of overstating confidence.

Source: Jakob Nielsen, "10 Usability Heuristics for User Interface Design" (Nielsen Norman Group), and Nielsen's severity ratings for usability problems.
