# Task T1-example-feature: "Saved items" list on the account page
Role: frontend   Model: auto
Goal: A signed-in user sees the items they saved, newest first, and can remove one, on desktop and phone.
Time cap: 90
Shared brief: none

Done when:
  1. `/account/saved` lists the signed-in user's saved items (title, saved date) newest first, from the database (no hard-coded data).
  2. Empty state: a short sentence and a link to browse items, when the user has none.
  3. "Remove" deletes the item after a confirm step; the server checks the item belongs to the session user (another user's id → 404).
  4. Signed out → redirect to sign-in with a return path.
  5. Unit test for the ownership check; E2E `tests/e2e/saved-items.spec.ts` covers list, empty, remove, signed out.
  6. Page check (desktop + 360px phone) has no accessibility violations or horizontal overflow.

Context files to read: src/app/account/page.tsx, src/db/schema/saved-items.ts, src/lib/server/session.ts, src/app/account/orders/page.tsx (pattern to copy)
Allowed to change: src/app/account/saved/**, src/features/saved-items/**, src/lib/saved-items.ts, src/lib/saved-items.test.ts, tests/e2e/saved-items.spec.ts
Must not touch: src/db/migrations/**, infra/**, any other feature
Acceptance: verifier defaults
Out of scope: saving items (exists), sharing, pagination beyond 50 items
Facts: none: use no numbers in copy
