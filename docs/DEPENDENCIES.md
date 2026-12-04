# Dependency audit

Audited on 2026-10-16 against Flutter 3.47.7 / Dart 3.13.5. `pubspec.lock` is authoritative for the full transitive graph.

The reproducible Android build toolchain is project-local under ignored `.tooling`: Temurin JDK 17.0.20.1, Android Platform/Build Tools 36, Platform Tools 37.0.1, NDK 28.2.13676358, and CMake 3.22.1. Run `scripts/setup_android_toolchain.ps1`; no global SDK installation is required.

| Package | Constraint / resolved intent | Role | Publisher/license note |
|---|---:|---|---|
| flutter_riverpod | ^3.4.3 | state and dependency boundaries | dash-overflow.net; MIT |
| go_router | ^18.1.0 | declarative/nested navigation | flutter.dev; BSD-3-Clause |
| sqlite3 | ^3.7.1, `source: sqlcipher` | direct DB binding and verified SQLCipher artifacts | simonbinder.eu; package BSD-style, SQLCipher community/OpenSSL notices apply |
| cryptography | ^2.9.0 | Argon2id and AES-256-GCM | dint.dev; Apache-2.0 |
| flutter_secure_storage | ^11.2.0 | Android-keystore-backed key wrapping | steenbakker.dev; BSD-3-Clause |
| local_auth | ^3.0.2 | biometric/device authentication | flutter.dev; BSD-3-Clause |
| path_provider | ^2.1.6 | private application-support database location | flutter.dev; BSD-3-Clause |
| http | ^1.6.0 | exchange-rate requests (`FxService`; the app's only network use) | dart.dev; BSD-3-Clause |
| pdf | **3.12.0 exact** | PDF generation POC | nfet.net; Apache-2.0 |
| excel | ^4.0.6 | XLSX entry export and import (text/number cells only; formulas never evaluated) | community package; MIT |
| file_picker | ^13.4.1 | user-directed open/save dialogs (Android Storage Access Framework, browser download); no storage permission | miguelruivo.com; MIT |
| crypto | ^3.0.7 | SHA-256 of imported files (import provenance) | dart.dev; BSD-3-Clause |
| intl | ^0.20.2 | locale/date/number support | dart.dev; BSD-3-Clause |
| uuid | ^4.6.0 | stable persisted IDs | yuli.dev; MIT |

`pdf` is fixed at 3.12.0 because 3.13.x requires `xml 7`, while `excel 4.0.6` requires `xml <7`. The resolver-confirmed compatible graph uses `xml 6.6.1`; no unsafe override is used. Re-evaluate the XLSX library before the large streaming report phase because `excel` is memory-oriented.

The retired `sqlcipher_flutter_libs` package is deliberately not used. `sqlite3` 3.x supplies SQLCipher through native build hooks, verifies release artifacts by SHA-256, and documents SLSA attestations. The selected SQLCipher/OpenSSL license notices must be bundled before release.

Charts are custom painters; the CSV parser is in-house (RFC 4180, `lib/data/exchange/table_codec.dart`). `file_picker` 13 was the first version compatible with `flutter_secure_storage` 11 (added 2026-12-04). No background scheduler or share-sheet dependency is used yet.
