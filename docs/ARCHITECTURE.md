# Architecture

## Scope and boundaries

The app is an offline-first Flutter application targeting Android 12+ (API 31+). The local encrypted database is authoritative. Network access is limited to user-controlled currency-rate queries; there is no login, analytics, cloud backup, or operational cloud sync.

## Layers (rebuilt 2026-12)

```text
lib/
  app/        root widget, router (go_router), Riverpod providers, theme, bootstrap
  features/   home, calendar, stats, assets, me, entry, transactions, onboarding
  shared/     money formatting, dates, category icons/palette, charts, common widgets
  data/       BookStore application facade, fictional sample data (web preview only)
  core/       FinancialDatabase (SQLCipher schema + migrations + queries), exact money,
              calculator expression, domain view models, crypto/FX/report POCs
  l10n/       ARB sources (en, zh) and generated AppLocalizations
```

- **Single financial engine.** Every screen reads through `FinancialDatabase` query methods (`listEntries`, `dailyTotals`, `periodTotals`, `monthlyTotals`, `categoryTotals`) and writes through `BookStore`, which generates ids/local dates and calls the core's atomic commands. No widget does money arithmetic beyond display formatting.
- **Same engine on Web.** The browser preview runs the identical `FinancialDatabase` on SQLite compiled to WebAssembly (`web/sqlite3.wasm`, IndexedDB storage). Only the connection differs: Android opens an SQLCipher file keyed from secure storage. The former hand-written web backend was removed because it could diverge from Android.
- **Reactivity.** `BookStore` bumps `revisionProvider` after each committed change; `booksProvider` (a notifier that always notifies) makes every dependent read model recompute. Queries are synchronous, bounded and index-backed.
- **Local dates.** All UI aggregation groups by the stored local transaction date (`YYYY-MM-DD`), so totals never shift with time zones.

## Persistence model

Migration 001 creates the relational financial schema; migration 004 adds ledger secondary currencies and per-event FX fields (`base_amount_minor`, which every report sums; `entered_amount_minor`/`entered_currency`, the amount as typed; `fx_rate`; and `fx_pending`); migration 003 adds `import_batch` and `financial_event.import_batch_id` for import provenance and undo; migration 002 adds `financial_event.note`, `financial_event.superseded_by`, `account.sort_order`, the `ui_preference` table and a `(ledger_id, local_date)` index. Migrations run one version per transaction. A transaction is a typed economic event and signed postings are the balance authority; balance queries ignore postings of soft-deleted events.

- **Delete** = tombstone (`deleted_at`) plus `change_log` entry. Deleting any transfer leg reverses the whole group. Expenses with active refunds/reimbursements cannot be deleted or revised until those are removed.
- **Edit** of an income/expense = the old event is tombstoned with `superseded_by` and a new event is written with `revision + 1` (policy E1). Transfers are edited by atomic reverse-and-recreate.
- **FX** (`lib/data/fx/fx_service.dart`):
  - `FxService.quote` returns the live rate for today and the day's rate for past dates. Fetched rates are kept in `fx_rate`. When offline it returns the last known rate, marked stale, or null if none exists.
  - `FxService.settle` fills missing base amounts and recomputes pending entries through `FinancialDatabase.revalueEvent`, which updates the event, posting and splits atomically and writes an audited `revalue` change-log row. It runs on app start/resume and after foreign saves.
  - `FxMath` does exact BigInt conversion.
  - The HTTP client is `fxClientProvider`, so tests use `MockClient`.
- **Import/export** (`lib/data/exchange/`): `TableCodec` (CSV/XLSX), `EntryExporter` (reads `listEntries`), `ImportPlanner` (validates a whole file without writing) and `BookStore.commitImport` (one transaction). File dialogs sit behind the `FileIo` provider so tests use a fake. See `docs/IMPORT_FORMAT.md`.
- **Liabilities.** Money moving into a credit card or loan is routed to `recordCardRepayment` / `recordDebtMovement`, never a plain transfer, so paying a card reduces what is owed and never counts as an expense.

Read models use indexed SQL aggregation. Heavy import/report work will run outside the UI isolate when those features land.

## Interfaces reserved for later phases

- `FxRateRepository`: primary, fallback, cache, and manual provenance.
- `SyncGateway`: no implementation in this release.
- `ChangeTracker`: append revisions/tombstones and create explicit conflicts.
- `BackupRepository`: versioned manifest, authenticated encryption, staged restore.
- `ReportEngine`: one typed result model for every presentation/export channel.

## Error and consistency policy

Financial commands return typed failures and never partially commit. Missing FX produces an incomplete aggregate, not a guessed value. Import, restore, and transfer operations are idempotent and transactional. UI placeholders are not domain data.
