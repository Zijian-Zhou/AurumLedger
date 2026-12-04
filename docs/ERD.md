# Proposed ERD and schema direction

Status: migration 001 implemented in `lib/core/database/financial_database.dart`. The diagram includes later-phase entities beyond the currently instantiated core tables.

```mermaid
erDiagram
  LEDGER ||--o{ ACCOUNT : owns
  LEDGER ||--o{ CATEGORY : configures
  LEDGER ||--o{ TRANSACTION : contains
  TRANSACTION ||--|{ ACCOUNT_POSTING : produces
  ACCOUNT ||--o{ ACCOUNT_POSTING : receives
  TRANSACTION ||--o{ TRANSACTION_SPLIT : classifies
  CATEGORY ||--o{ TRANSACTION_SPLIT : labels
  TRANSACTION }o--o{ TAG : tagged_by
  TRANSFER_GROUP ||--|| TRANSACTION : source_event
  TRANSFER_GROUP ||--|| TRANSACTION : destination_event
  TRANSACTION ||--o{ REFUND_LINK : original
  TRANSACTION ||--o{ REFUND_LINK : refund
  TRANSACTION ||--o{ REIMBURSEMENT_LINK : original
  TRANSACTION ||--o{ REIMBURSEMENT_LINK : reimbursement
  ACCOUNT ||--o{ RECONCILIATION : reconciles
  LEDGER ||--o{ BUDGET : budgets
  TRANSACTION ||--o{ ATTACHMENT : has
  IMPORT_BATCH ||--o{ IMPORT_ROW : includes
  REPORT_TEMPLATE ||--o{ REPORT_SNAPSHOT : generates
  TRANSACTION ||--o{ CHANGE_LOG : revisions
```

## Mandatory columns and constraints

Every persisted aggregate uses UUID text IDs, UTC `created_at`/`updated_at`, integer `revision`, and nullable tombstone time where relevant. Money postings store `amount_minor INTEGER NOT NULL`, ISO currency, and posting role. FX rates are exact decimal strings with provider/effective/retrieval timestamps. Local transaction date, original timezone identifier, and UTC occurrence time are all retained.

Key constraints planned for migration 001:

- `account.ledger_id`, `transaction.ledger_id`, and `account_posting.ledger_id` are non-null foreign keys.
- Posting account and transaction ledger must match except the explicitly validated paired cross-ledger transfer workflow.
- Category depth is at most two and parent/type cycles are forbidden.
- Split allocation sum equals the classifiable component exactly.
- One transfer group owns exactly one source and destination event; both are committed, revised, or reversed together.
- Unique import identity uses provider + source ID when present and a separately stored canonical fingerprint fallback.
- Indexes cover ledger/time, account/time, category/kind, transfer/refund links, source IDs, occurrence keys, and tag joins.

## Migration and recovery policy

Each migration is a numbered Dart/SQL unit with upgrade tests from supported prior versions. Before destructive migration or restore, create and verify a safety backup. Downgrades never delete the database; an older app refuses an unsupported newer schema. Native backup manifests declare the minimum/maximum compatible schema and migration path.

Migration 001 currently creates ledgers, accounts, categories, tags, transfer groups, typed financial events, signed account postings, splits, tag links, refund/reimbursement links, reconciliation records, debt contracts, FX history and change logs. `PRAGMA user_version=1` is set only inside the successful migration transaction. A database newer than the supported schema is refused without modification.
