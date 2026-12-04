# Financial rules

Status: normative. Financial decisions A1/B1/C1(7 days)/D1/E1/F1 were approved by the user on 2026-10-16.

- Stored and summed money uses integer minor units. Binary floating point is forbidden for money and rates.
- Currency metadata defines 0/2/3-decimal exponents. Conversion uses exact decimal/rational arithmetic and half-even rounding only at a declared boundary.
- Account balance is opening posting plus ordered signed postings.
- Ordinary income and expense are derived from typed external economic events, not from arbitrary positive/negative postings.
- Transfers, credit-card repayments, debt principal, and balance adjustments are not ordinary income/expense. Separately typed fees and interest are expenses.
- A credit purchase records expense once and increases liability; repayment reduces liability without duplicating expense.
- Refund and reimbursement remain distinct linked event kinds. Cumulative refund cannot exceed the eligible original amount.
- Split allocations must sum exactly to the classifiable component; no residual unit is silently discarded.
- Missing conversion rates make totals incomplete and visible. Historical original amount, currency, agreed rate, and provenance are immutable.
- Reports use `[start, end)` and retain the transaction local date/timezone to avoid DST/travel day shifts.
- Zero comparison denominator produces N/A, never infinity.
- Saved report snapshots are immutable and declare range, ledger selection, currency, FX policy, rate dates, refund policy, dataset revision, and warnings.
- Refunds and reimbursements affect the actual settlement period by default. A separately labelled analytical view may restate the original period; saved historical reports are never silently rewritten.
- A transfer crossing the selected-ledger boundary is shown as a boundary cash-flow movement, never ordinary income/expense. Its fee remains an expense in the charged ledger.
- Historical FX selection prefers transaction-specific/manual rates, otherwise the latest quote not later than the transaction time. Primary wins over fallback at equal effective time. Quotes older than seven calendar days require an incomplete-rate warning and explicit confirmation.
- Recurring occurrence identity is `(rule_id, scheduled_local_time)`. Unattended recovery creates at most the latest due occurrence; older misses require confirmation.
- Linked transfers update atomically. Reconciled transfers are corrected by reversal plus replacement; deletion creates an audited reversal/tombstone.
- Typed economic events plus immutable signed `account_posting` rows are authoritative. Category splits classify but do not determine balances.

The FIN-001 through FIN-010 examples in the specification are the minimum Phase 01/04 executable acceptance set.
