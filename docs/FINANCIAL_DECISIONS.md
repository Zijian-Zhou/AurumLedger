# Financial decisions requiring approval

Status: **APPROVED 2026-10-16**.

User-approved selection: `A1 B1 C1 (7 calendar days) D1 E1 F1`.

## A — Refund and reimbursement period

- **A1 (approved):** report both in the actual settlement period; a refund reduces ordinary expense in that settlement period and carries an explicit link back to the original expense. Provide an optional “restated original period” analytical view, never silently rewrite a saved historical report.
- A2: always restate the original transaction period.

## B — Transfers across a selected-ledger boundary

- **B1 (approved):** never classify either transfer leg as ordinary income/expense. In a partial ledger selection, show the included leg in cash flow as a clearly labeled boundary transfer; fees remain expenses in the ledger/account charged.
- B2: another treatment supplied by the user.

## C — Historical FX rate selection

- **C1 (approved):** prefer a transaction-specific/manual agreed rate; otherwise select the latest provider quote whose `effective_at` is not later than the transaction timestamp, primary provider before fallback for the same effective time. Do not cross the approved maximum age of seven calendar days without an incomplete-rate warning and explicit confirmation. Never assume 1:1.
- C2: nearest quote in either time direction, with the same warnings.

Approved maximum historical-rate age: **seven calendar days**.

## D — Recurring transaction creation

- **D1 (approved):** each expected occurrence has a unique `(rule_id, scheduled_local_time)` key. Auto-create at most once. On missed schedules, create all missed occurrences only after user confirmation; default unattended behavior creates the latest due occurrence and reports older misses for review.
- D2: automatically create every missed occurrence.
- D3: never auto-create; reminders only.

## E — Editing and reversing linked transfers

- **E1 (approved):** save/update both legs and fees atomically. Before reconciliation, an edit appends an audit revision while replacing the active view. After either leg is reconciled, disallow destructive edits and create a linked reversal plus a new corrected transfer. Delete means audited reversal/tombstone, never orphaning one leg.
- E2: always reverse and recreate, even before reconciliation.

## F — Authoritative accounting model

- **F1 (approved):** a typed economic event (`transaction`) plus immutable, signed `account_posting` rows is authoritative for balances. Category splits classify income/expense components but never drive account balance. Transfers, card repayments, debt principal, refunds, fees, and adjustments have explicit posting roles. User edits create revisions/change-log entries; no general journal UI is exposed initially.
- F2: rigorous double-entry journal with balancing equity/expense/income accounts exposed internally.

## Consequence of approval

These answers are now normative rules in `docs/FINANCIAL_RULES.md` and must become executable FIN tests. Any later rule change that alters historical totals requires a numbered migration/derived-data rebuild plan and a report-version compatibility note.
