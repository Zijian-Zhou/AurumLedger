# Security

**English** | [简体中文](SECURITY.zh-CN.md)

Aurum Ledger keeps financial data on the device. This document describes what protects that data today, what is planned, and the limits you should know about.

## What is protected

- The ledger database: entries, accounts, categories, exchange rates and change history.
- The database encryption key.
- Files you create from the app: CSV and Excel exports, and JSON backups.

## Controls in place

| Area | Control |
|---|---|
| Database at rest | SQLCipher (AES-256) encrypts the whole database file, which is stored in the app's private directory. |
| Database key | A random 256-bit key is generated on first launch and kept in Android Keystore-backed secure storage (`flutter_secure_storage`). No key is hard-coded. |
| Android backup | `android:allowBackup="false"`: the system does not copy app data to cloud or device backups. |
| Permissions | Only `INTERNET` (exchange rates) and `USE_BIOMETRIC` (reserved for app lock). No storage permission: files are read and written through the system file picker. |
| Network | Only exchange-rate lookups over HTTPS to `api.frankfurter.dev`, with `open.er-api.com` as a fallback. Each request carries a currency pair and a date, nothing else. Requests time out after 8 seconds. |
| Tracking | No account, analytics, telemetry, advertising or cloud sync. |
| Exports | The app warns that CSV, Excel and JSON backup files are **not encrypted** before writing them. |
| Restore | A backup is fully validated before any data is replaced. A malformed or unsupported file leaves the current data unchanged. |

## Planned

These items are designed but not yet available in the app:

- An app lock with PIN and biometrics.
- Password-protected backups (Argon2id + AES-256-GCM).
- Hiding app content in the recent-apps screen and blocking screenshots.

## Limits and recovery

- **Plaintext files:** exports and backups are plaintext. Store them somewhere you trust and delete copies you no longer need.
- **Uninstall:** uninstalling the app, clearing its data or resetting the Android keystore makes the database unrecoverable. A JSON backup is the only way to recover. Make one regularly from Me → Import & export → Full backup.
- **Web preview:** the browser preview stores data unencrypted in IndexedDB. Use it only with fictional data.
- **Verification:** on-device testing has been limited so far. Encryption and restore are covered by automated tests, but keystore behaviour across reinstalls and OS updates has not been verified on a wide range of devices.

## Release integrity

Release APKs are signed with the project's release key. The SHA-256 of each APK and of the signing certificate is listed in the release notes. Verify them before installing:

```
apksigner verify --print-certs aurum-ledger-<version>.apk
```

## Reporting a vulnerability

Please report security problems privately through GitHub's **Security → Report a vulnerability** on this repository rather than in a public issue.
