# Import, export and backup formats

## Entry table (CSV / XLSX), implemented in 0.5.0

Export writes one row per entry of the selected ledger and date range, oldest first, through the same `listEntries` query the screens use, so the numbers match the app. A transfer is one row: its fee and its received amount are folded in.

| Column | Content |
|---|---|
| `id` | Event UUID (used for deduplication on re-import) |
| `date` | Local transaction date `YYYY-MM-DD` |
| `time` | Local time `HH:mm:ss` |
| `type` | `expense`, `income`, `transfer`, `card_repayment`, `debt_repayment`, `debt_borrowing`, `refund`, `reimbursement`, `adjustment` |
| `amount` | Positive plain decimal in the source currency (no grouping) |
| `currency` | ISO 4217 code |
| `account`, `account_type` | Source account name and type |
| `to_account`, `to_account_type` | Destination of a movement |
| `to_amount`, `to_currency` | Received side of a transfer |
| `fee` | Transfer fee, in the source currency |
| `category`, `parent_category` | Category and its parent, if any |
| `note` | Free text |
| `ledger` | Ledger name (informational) |

- **CSV:** UTF-8 with BOM, CRLF line ends, and RFC 4180 quoting. Text cells beginning with `= + - @` or a control character are prefixed with `'`, so spreadsheet software shows them as text instead of running them.
- **XLSX:** one sheet. `amount`, `to_amount` and `fee` are numeric cells; every other cell is text.
- **Lossy by design:** refunds, reimbursements and reconciliation adjustments are exported for reading, but they cannot be re-imported from a table. Use the full backup for a faithful copy.

### Import

1. **Read the file:** `.csv`/`.txt`/`.tsv` (UTF-8, BOM optional; `,` `;` or tab detected) or `.xlsx` (first non-empty sheet, display values only, formulas ignored). The limit is 20 MB.
2. **Suggest the column mapping:** from English/Chinese header aliases (`日期`, `收支类型`, `金额`, `分类`, `账户`, `备注`…). The user can remap every field on the preview screen. Only date and amount are required.
3. **Read dates:**
   - Year-first formats: `2026-03-05`, `2026/3/5`, `2026年3月5日` and `20260305`.
   - Day/month formats: `05/03/2026` is read day-first or month-first, detected from values above 12 and switchable on the preview screen.
   - Excel serial day numbers.
   - An optional time, either in the date cell or in a separate column.
4. **Read amounts:** amounts become exact minor units from text, never through floating point. Grouping (`1,234.50`, `1.234,50`, `1'234`), currency symbols and codes, `−`/`-` signs and `(12.30)` are accepted. Extra decimal places are an error unless they are zeros. Without a type column, negative amounts are expenses and positive amounts are income.
5. **Validate rows:** each row is checked against the target ledger and gets one status:
   - **ready**;
   - **duplicate**;
   - **not supported:** refund, reimbursement or adjustment rows;
   - **error:** the reason is shown, for example a bad date or amount, a missing account, an invalid currency code, a cross-currency transfer without a received amount, or an unsupported card or loan movement.
6. **Preview what will be created:** accounts that don't exist yet get a type from `account_type` or a guess from the name (cash/现金, credit/信用, loan/贷, wallet/微信/支付宝). A new account takes its main currency from the first row that uses it; further currencies in its rows become its other currencies. An existing account gains any currency its rows use that it does not hold yet; the preview lists these additions. Categories that don't exist yet are created, under `parent_category` when given. Rows without a category go to the ledger's "Other" category.
7. **Commit:** all ready rows are written in one SQLite transaction. Any failure rolls back everything. The run is recorded as an `import_batch` with the file name, the file SHA-256 and the counts.

### Deduplication and undo

- **Duplicates are found by content, never by id.** A row is a duplicate when the target ledger already holds a live entry with the same date, type, amount, currency, account and note (account and note ignore case; category is not compared, because an import may remap it). Any movement between accounts (transfer, card repayment, loan) matches any other.
- Identical rows are counted: if the ledger holds two identical entries for a day and the file has three, the third imports. Re-importing the same file therefore finds only duplicates, while two same-day purchases stay distinct.
- Only entries still in the books count: a deleted entry (or one in a deleted ledger) no longer blocks the row; an edited entry is compared with its current content. Other ledgers are not checked.
- Ids are still recorded with each imported entry (`financial_event(source_provider, source_original_id)`, UNIQUE): UUIDs from this app's export use the provider `aurum`, other `id` columns `source-id`, rows without an id a fingerprint `v1`. The newest import of an id takes it over.
- **Undo** soft-deletes every entry of a batch atomically. Undo is refused (`ImportUndoConflict`) when an imported entry was edited or linked afterwards. Undo releases the source identities, so the file can be imported again.

## Full backup (native snapshot)

`aurum-native-json`, format version 1, carries every table (schema versions 1–3 accepted):

- ledgers, accounts, categories and entries;
- transfers, links, reconciliations and FX rates;
- the change log, import batches and preferences.

- **Export:** plaintext JSON. The app warns that it is unencrypted.
- **Restore:** the whole snapshot is validated first (format, version, known tables and columns). All rows are then replaced in a single transaction, and foreign keys are checked before commit. An invalid file leaves the current data untouched.

Still planned for the encrypted user backup: password-protected Argon2id + AES-256-GCM packaging (the crypto exists in `core/security`), ZIP with attachments and manifest, and a safety backup before restore.
