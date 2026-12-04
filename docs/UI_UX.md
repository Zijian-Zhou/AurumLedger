# UI and UX direction

## Design tokens

- Base dark background `#111214`, elevated surface `#1A1C1F`, restrained gold accent `#D6AE5D`.
- Income `#4DBA87`, expense `#E17B73`, warning `#E6A23C`; labels/icons accompany color so meaning is not color-only.
- **Selection:** never the platform drop-down. A filled field opens a bottom sheet (current choice highlighted and checked; search for long lists such as currencies). Implemented by `SelectField` / `CurrencyField` in `lib/shared/select_field.dart`.
- **App icon:** a gold coin with an open ledger on charcoal. The source is `assets/branding/icon.mjs`; regenerate every size with `node scripts/render_icons.mjs` (headless Chrome).
- Material 3, rounded 20 dp cards, minimum 48 dp interactive targets, dynamic type, system safe areas, and semantic labels.
- System, light, dark and pure-black (AMOLED) themes are implemented; custom accent is not.

## Navigation

```text
┌──────────────────────────────┐
│ Ledger ▾            👁  🔍   │
│  hero card (month summary)   │
│  date-grouped entries        │
├──────────────( + )───────────┤
│ Home Calendar Stats Assets Me│
└──────────────────────────────┘
```

The gold `+` appears on Home only, floats above the bar and opens full-screen quick entry; it never replaces a destination. Other tabs use their own add actions (calendar "New entry" for the selected day, assets "Add account"). At ≥ 840 dp width the bar becomes a navigation rail, with the `+` at its top while Home is selected. Bottom sheets open on the root navigator so the `+` never covers their buttons.

## Screens (0.4.0)

- **Welcome / onboarding:** language, ledger name + currency, first account + opening balance. Web adds "Try with sample data".
- **Quick entry:** expense / income / transfer tabs; 5-column category icon grid; amount display with live expression; account, date and note chips; calculator keypad (+ − × ÷, long-press ⌫ clears); primary button shows "=" while an operator is pending. Transfer shows from/to account cards, swap, received amount for different currencies and an optional fee. Hardware keyboard works.
- **Home:** ledger switcher, hide-amounts toggle, search; hero card with month expense, income, net, daily average and per-day bars; recent entries grouped by day with day totals.
- **Entry detail sheet:** amount, date/time, accounts, note; delete (with confirmation), copy, edit.
- **Calendar:** month pages with expense / income / net heat-map; tapping a day lists its entries and offers "New entry" on that date.
- **Stats:** expense/income, week/month/year/custom range (system date-range picker; tap the label to change it); tappable donut, category ranking with share bars, trend bars (daily ≤ 62 days, monthly ≤ 36 months, else yearly) with average line; refunds shown separately; share icon exports the shown range.
- **Assets:** net worth, assets vs. liabilities; account detail with balance, entries, adjust balance (reconcile), edit and archive.
- **Entry, multi-currency:**
  - A currency button sits left of the amount.
  - A conversion line shows "≈ converted · 1 X = rate Y": gold when it uses the last known rate, "manual" when typed; tapping it overrides the rate.
  - A category with subcategories has a gold dot; selecting it shows a chip strip of "Parent (all)" and its subcategories.
- **Home card:** a "By currency" switch appears for multi-currency ledgers and replaces the spark bars with a per-currency expense/income table.
- **Me:** ledgers (currency button: main currency and other currencies), categories (reorder, subcategories, colour, icon picker with 11 group tabs), import & export, theme, language, hide amounts.
- **Import & export:** range chips plus CSV/Excel export, plaintext warning; import entry point; full backup export/restore (destructive confirm); import history with undo.
- **Import preview:** status chips (ready/duplicate/not supported/error), editable column mapping (primary fields plus "More columns"), day/month toggle when dates are ambiguous, chips for accounts/categories that will be created, problem rows listed first with their reason, one primary "Import N entries" button.

Movements between your own accounts (transfers, card repayments, loans) are shown neutral, never as income or expense.

## Responsive behavior

Phones use bottom navigation and lazy vertical content. Landscape/foldable layouts move optional details into a second pane when width permits. Keyboard/insets never obscure the amount editor. Reduced-motion disables nonessential transitions; haptics remain separately configurable.

## Empty/error/privacy states

Every dashboard distinguishes no data, true zero, stale FX, incomplete FX, loading, and error. Sensitive amounts can be masked. Protected views request Android secure-window behavior in the security phase; exports warn when the chosen output is plaintext.
