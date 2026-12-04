# Engineering decisions

## Confirmed from the specification

- Flutter/Dart, Android 12+ (minSdk 31), offline-first, bilingual, no login/backend.
- Five persistent destinations plus a separate elevated quick-entry button.
- Encrypted local database and independently encrypted full backups.
- No real cloud sync; interfaces and conflict records only.

## Phase 00 low-impact assumptions

1. Working product name is **Aurum Ledger / 鎏金账本** and Android application ID is `com.zijianzhou.accounting_app`. Both can change before release without altering financial semantics.
2. Initial semantic version is `0.1.0+1`; version 1.0 is reserved for the global acceptance gate.
3. Material 3 is the baseline component system; custom drawing is reserved for charts and category art.
4. Riverpod and go_router are adopted consistently. Domain code remains framework-independent.
5. SQLCipher via `sqlite3` 3.x is the leading persistence primitive. A typed repository/query layer may use generated mapping later only if it preserves encryption hooks and query control.
6. PDF/XLSX libraries are compatibility POCs, not irreversible exporter commitments. Streaming and CJK font licensing are required before Phase 05.
7. CI may validate Linux/Android even when the local workstation lacks Android SDK/JDK. Local and CI evidence are reported separately.
8. The workspace-space native-hook bug is handled by a temporary drive mapping in Windows scripts; all mapped files remain physically inside the repository.

High-impact choices are summarized below and specified fully in `FINANCIAL_DECISIONS.md`.

## Approved high-impact financial choices

On 2026-10-16 the user approved `A1 B1 C1 (7 days) D1 E1 F1`. The full normative text is in `FINANCIAL_DECISIONS.md` and `FINANCIAL_RULES.md`.
