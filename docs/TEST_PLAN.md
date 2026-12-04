# Test plan

## Test layers

- Domain unit/property tests: exact money, rounding, posting balance, splits, transfers, debt/card/refund rules, budget periods, FX selection.
- Database tests: foreign keys, atomicity, query plans, migrations N-2 to N, tombstones, revision audit.
- Import/backup tests: dedupe, undo conflict, malformed/cancelled input, tamper/wrong password, staged restore and safety-backup failure.
- Widget/golden/accessibility tests: five destinations, quick entry, both locales, themes, dynamic type, semantics, empty/error/incomplete states.
- Android integration tests: persistence across restart, biometric/PIN lifecycle, secure previews, attachments, notifications, storage picker, offline flow.
- Report consistency tests: one typed aggregate compared across screen, PDF, XLSX, CSV, PNG, and Markdown.
- Performance: deterministic fixtures at 0, 1, 100, 10k, 50k, and 200k+ rows with p50/p95, hardware, memory and APK size recorded.

## Phase 00 executable checks

- App shell renders five destinations and opens the separate quick-entry route.
- Argon2id + AES-GCM round trip succeeds and tampering is rejected.
- SQLCipher reports a cipher version, hides a sentinel in raw bytes, and rejects a wrong key.
- FX wrapper uses fallback, preserves the exact decimal string, then returns a visibly stale cached quote offline.
- PDF and XLSX generators produce valid container signatures.

## Phase 01 executable checks

- Migration 001 creation, foreign-key rejection and non-empty reopen.
- FIN-001 through FIN-009 core behavior: exact expense/balance, transfer atomicity and boundary flow, card repayment, settlement-period refund, exact split sum, historical FX immutability/age warning and currency exponent rounding.
- Separate reimbursement, debt principal and reconciliation adjustments remain outside ordinary income/expense.
- Native JSON snapshot preserves relational IDs, postings and balances; restoring over non-empty data rolls back.
- A deterministic 100-command sequence checks balance after every posting and verifies event/posting cardinality.

## Evidence policy

The scripts write raw logs to `build/logs/` (not committed). “Pass” requires an executed check. Device-only checks remain NOT RUN until an identified Android device/emulator is used.
