<p align="center">
  <img src="assets/branding/app_icon_1024.png" alt="Aurum Ledger icon" width="120">
</p>

<h1 align="center">Aurum Ledger · 鎏金账本</h1>

<p align="center"><b>English</b> | <a href="README.zh-CN.md">简体中文</a></p>

<p align="center">
  Offline-first personal bookkeeping for Android, built with Flutter.<br>
  Exact money arithmetic, encrypted local storage, English and Simplified Chinese.
</p>

<p align="center">
  <img alt="Version" src="https://img.shields.io/badge/version-0.6.5-D4A853">
  <img alt="Platform" src="https://img.shields.io/badge/Android-12%2B-3DDC84">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.47-02569B">
  <img alt="License" src="https://img.shields.io/badge/license-MIT-lightgrey">
</p>

---

## Overview

Aurum Ledger records everyday income, expenses and transfers on the device. It needs no account and no cloud service. All data stays in a SQLCipher-encrypted database. The only network traffic is optional exchange-rate requests, which send a currency pair and a date, nothing else.

The project has two priorities: correctness, so every amount is an exact integer of minor units and never a binary float; and fast daily entry, so most entries take a few taps on a calculator keypad.

## Features

### Recording
- Expense, income and transfer entry with a calculator keypad (`+ − × ÷`) and a category grid.
- Two-level categories, with 158 built-in icons in 11 groups.
- Transfers between accounts with an optional fee and a received amount in another currency.
- Note suggestions: typing a note lists matching past entries; tap one to reuse its category, account and amount.
- Edit, duplicate and delete. Edits are kept as audited revisions.

### Multi-currency
- Each ledger has a main currency and any number of other currencies. Both can be changed later.
- Accounts can hold several currencies too, like a Wise or Revolut account: each currency keeps its own balance, entries in a currency the account holds are recorded as is, and the account shows an approximate total in its main currency. An account's currencies can be changed later; past entries keep theirs.
- Amounts typed in a currency the account doesn't hold are converted at that day's rate (European Central Bank reference rates via Frankfurter, with a fallback provider). The conversion uses exact integer arithmetic and rounds half to even.
- Offline, the last known rate is used and the entry is flagged. It is recomputed automatically once a rate is available. Rates can also be entered by hand.
- All totals are shown in the main currency. An optional view on Home breaks income and expense down by currency.

### Overview and analysis
- Home: monthly summary with daily spending bars and recent entries.
- Calendar heat-map with day details.
- Statistics:
  - expense or income by week, month, year or any custom range;
  - category donut and ranking, with drill-down to entries;
  - trend chart.
- Assets: accounts by type (cash, bank, e-wallet, credit card, loan), reconciliation and net worth.

### Data
- CSV and Excel export of any date range.
- CSV and Excel import:
  - automatic column detection (English and Chinese headers);
  - a preview of every row before anything is written;
  - duplicate detection and one-step undo.
- Full JSON backup and restore.

### Experience
- English and Simplified Chinese. System, light, dark and pure-black themes.
- A hide-amounts mode for use in public.

## Download

Signed APKs are attached to each [GitHub release](../../releases). Android 12 (API 31) or later is required.

> [!NOTE]
> Aurum Ledger is pre-1.0 software. Keep your own backups (Me → Import & export → Full backup) before upgrading.

## Building from source

### Requirements
- Flutter 3.47.7 and Dart 3.13.5.
- JDK 17 and an Android SDK for Flutter 3.47.
- An Android 12+ device or emulator for on-device testing.

`scripts/setup_android_toolchain.ps1` installs a project-local toolchain under `.tooling/`. On Windows, prefer the wrapper scripts: they also handle repository paths that contain spaces.

### Common commands

| Task | Windows | Unix |
|---|---|---|
| Format, analyze and test | `.\scripts\check.ps1` | `scripts/check.sh` |
| Debug APK | `.\scripts\build_apk.ps1 -Mode debug` | `scripts/build_apk.sh` |
| Release APK | `.\scripts\build_apk.ps1 -Mode release` | — |
| Web build | `.\scripts\build_web.ps1` | — |
| Web preview | `.\scripts\run_web_preview.ps1 -Port 7357` | — |
| Any Flutter command | `.\scripts\flutter.ps1 <args>` | `flutter <args>` |

### Release signing
Release builds are signed only when `android/key.properties` is present. It is never committed. It contains:

```properties
storeFile=../.secrets/aurum-release.jks
keyAlias=aurum
storePassword=…
keyPassword=…
```

Without it, the release APK is unsigned and must not be distributed.

### Web preview
The preview runs the same database and financial code as Android, compiled to WebAssembly. Data is stored unencrypted in the browser's IndexedDB, so use it only with fictional data. Open `http://127.0.0.1:7357/?sample=1` to load sample data.

## Architecture

```
lib/
  app/        routing, theme, Riverpod providers
  core/       database (SQLite/SQLCipher, migrations), exact money, domain models, security
  data/       BookStore facade, FX service, import/export
  features/   screens: home, entry, calendar, stats, assets, me, data, onboarding
  shared/     widgets, charts, formatting, selection sheets
```

- **Money:** all amounts are integers in the currency's minor unit and are converted with `BigInt` arithmetic.
- **Ledger:** every change goes through typed financial events and signed account postings, inside single transactions.
- **Migrations:** schema migrations are numbered and applied one per transaction.
- **Tests:** domain rules, migrations, import/export, FX and the main user flows are covered by automated tests.

More detail is in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`docs/ERD.md`](docs/ERD.md) and [`docs/FINANCIAL_RULES.md`](docs/FINANCIAL_RULES.md).

## Privacy and security

- **Encryption:** data is encrypted at rest with SQLCipher. The database key is held in Android secure storage.
- **No tracking:** there is no account, analytics, telemetry, advertising or cloud sync.
- **Network:** only exchange-rate lookups (currency codes and dates) are sent.
- **Exports and backups:** CSV, Excel and JSON backup files are plaintext, and the app warns about this before writing them.

See [`docs/SECURITY.md`](docs/SECURITY.md).

## Documentation

| Document | Contents |
|---|---|
| [`docs/UI_UX.md`](docs/UI_UX.md) | Interaction and visual design |
| [`docs/IMPORT_FORMAT.md`](docs/IMPORT_FORMAT.md) | Import, export and backup formats |
| [`docs/FINANCIAL_DECISIONS.md`](docs/FINANCIAL_DECISIONS.md) | Approved accounting policies |
| [`docs/DEPENDENCIES.md`](docs/DEPENDENCIES.md) | Third-party packages and licences |

## License

Released under the [MIT License](LICENSE). Third-party packages keep their own licences; see [`docs/DEPENDENCIES.md`](docs/DEPENDENCIES.md).
