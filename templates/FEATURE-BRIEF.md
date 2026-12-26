# <FEATURE> shared brief (read by every phase spec of this feature)
<!-- Write one of these when a feature is split into several phase specs (A: schema + logic + unit tests, B: UI, C: E2E).
     The superboss writes the contracts FIRST (types, function signatures, server actions), commits them, then queues the phases.
     Parallel workers that share written contracts produce code that fits together; workers that invent their own do not. -->

## Product
<Who uses this, on what device, what they must never experience (lost work, unclear save state, accidental deletes). Tone: tool or marketing.>

## Contracts (owner-written, DO NOT EDIT; if one is missing something, write it under "Needs from owner" in your results file and work around it)
- Server handlers: `<path>`, signature `<shape>`, return type `<ok/error union>`.
- Reads: `<path>` (`getX`, `getY`): they check permission and return null when the viewer may not see the thing → 404.
- Validation and field names: `<path>` (`parseXForm` defines the exact `name=` of every input; limits/enums).
- UI kit: `<path>`: the form field components to use for EVERY field; do not hand-roll inputs.

## Patterns to copy (read these files)
- Page shell, loading skeleton, auth check: `<path of a similar finished page>`.
- Button with pending + error state: `<path>`.
- Look and feel: `<brand guide path>`. Container / heading / card classes: `<exact classes>`. No raw colours, no new tokens.

## Quality bar (the owner rejects work that misses any of these)
1. Exactly one `<h1>` per page; headings in order; landmarks.
2. Every control has a visible label or an accessible name that includes the item ("Edit <name>", never just "Edit").
3. Status is words, not colour alone.
4. Destructive actions need an explicit second step in the page ("Delete <name>? This can't be undone." / "Yes, delete" / "Cancel").
5. Pending states: buttons disable and change text while an action runs; errors are shown and focused.
6. Works at 360px wide with no horizontal scroll; touch targets at least 36px.
7. Copy: short and plain; no invented facts.
8. Small, readable components; no dead/commented-out code, no TODOs, no `any`, no lint suppressions.
9. No new dependencies, no files outside "Allowed to change", no edits to the contracts above.

## Done for every phase
CI green (real output in the results file), the checklist ticked with evidence, page checks on desktop + phone, "Needs from owner" (or "none").
