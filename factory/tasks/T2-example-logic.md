# Task T2-example-logic: Invoice number formatter
Role: backend   Model: auto
Goal: `formatInvoiceNumber(year, seq)` returns "INV-<year>-<seq padded to 5>" and rejects bad input; used by the invoice email.
Time cap: 45
Shared brief: none

Done when:
  1. `src/lib/invoice-number.ts` exports `formatInvoiceNumber(year: number, seq: number): string` → `INV-2026-00042` for (2026, 42).
  2. Throws a typed error for a non-integer, negative or > 99999 seq, and for a year outside 2000-2100.
  3. `src/lib/invoice-number.test.ts` covers the happy path, every rejection, and the 99999 boundary.
  4. The invoice email template uses it instead of its inline string building.

Context files to read: src/lib/email-templates.ts, src/lib/money.ts (style of typed errors)
Allowed to change: src/lib/invoice-number.ts, src/lib/invoice-number.test.ts, src/lib/email-templates.ts
Must not touch: everything else
Acceptance: verifier defaults
Out of scope: database sequences
Facts: none
