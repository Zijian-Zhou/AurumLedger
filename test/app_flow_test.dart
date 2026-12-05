import 'package:accounting_app/app/app.dart';
import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/core/database/financial_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Drives the real app (router, screens, store, SQLite) through the everyday
/// flow: onboarding → record → see totals → edit → delete → persistence.
void main() {
  late FinancialDatabase db;

  setUp(() => db = FinancialDatabase.fromConnection(sqlite3.openInMemory()));
  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const AurumApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> onboard(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('welcome-locale-en')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('currency-GBP')));
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('onboarding-opening')), '1000');
    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();
  }

  Future<void> keys(WidgetTester tester, String sequence) async {
    for (final key in sequence.split(' ')) {
      await tester.tap(find.byKey(Key('key-$key')));
      await tester.pump();
    }
  }

  String text(WidgetTester tester, Key key) => tester
      .widget<Text>(
        find.descendant(of: find.byKey(key), matching: find.byType(Text)),
      )
      .data!;

  testWidgets('onboarding, keypad entry, edit and delete', (tester) async {
    await pumpApp(tester);
    expect(find.text('Every coin, accounted for.'), findsOneWidget);
    await onboard(tester);

    // Home with an empty month.
    expect(find.text('Nothing recorded yet'), findsOneWidget);
    expect(text(tester, const Key('home-month-expense')), '£0.00');

    // Record £12.50 + £3 = £15.50 for Dining with the calculator keypad.
    await tester.tap(find.byKey(const Key('quick-entry-button')));
    await tester.pumpAndSettle();
    await keys(tester, '1 2 . 5 + 3');
    expect(
      tester.widget<Text>(find.byKey(const Key('entry-amount-display'))).data,
      '£15.50',
    );
    await tester.tap(find.byKey(const Key('entry-save'))); // "=" collapses
    await tester.pump();
    await tester.tap(find.byKey(const Key('category-Dining')));
    await tester.enterText(find.byKey(const Key('entry-note')), 'Team lunch');
    await tester.tap(find.byKey(const Key('entry-save')));
    await tester.pumpAndSettle();

    expect(text(tester, const Key('home-month-expense')), '£15.50');
    expect(text(tester, const Key('home-month-net')), '−£15.50');
    expect(find.text('Dining'), findsOneWidget);
    expect(find.textContaining('Team lunch'), findsOneWidget);

    // Edit to £20 via the detail sheet.
    await tester.tap(find.text('Dining'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('entry-edit')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const Key('key-⌫')));
    await keys(tester, '2 0');
    await tester.tap(find.byKey(const Key('entry-save')));
    await tester.pumpAndSettle();
    expect(text(tester, const Key('home-month-expense')), '£20.00');

    // The account balance reflects exactly one (revised) entry.
    final account = db
        .listLedgers()
        .expand((l) => db.listAccounts(l.id))
        .single;
    expect(account.balanceMinor, 100000 - 2000);

    // Delete it.
    await tester.tap(find.text('Dining'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('entry-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    expect(text(tester, const Key('home-month-expense')), '£0.00');
    expect(db.accountBalanceMinor(account.id), 100000);
  });

  testWidgets('typing a note offers past entries to reuse', (tester) async {
    await pumpApp(tester);
    await onboard(tester);

    // First time: Dining £15.50 "Team lunch".
    await tester.tap(find.byKey(const Key('quick-entry-button')));
    await tester.pumpAndSettle();
    await keys(tester, '1 5 . 5');
    await tester.tap(find.byKey(const Key('category-Dining')));
    await tester.enterText(find.byKey(const Key('entry-note')), 'Team lunch');
    await tester.tap(find.byKey(const Key('entry-save')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3)); // let the toast go

    // Second time: type part of the note and reuse the suggestion.
    await tester.tap(find.byKey(const Key('quick-entry-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('entry-note-suggestions')), findsNothing);
    await tester.tap(find.byKey(const Key('entry-note')));
    await tester.enterText(find.byKey(const Key('entry-note')), 'team');
    await tester.pump();
    expect(find.byKey(const Key('entry-note-suggestions')), findsOneWidget);
    await tester.tap(find.byKey(const Key('note-suggestion-0')));
    await tester.pump();
    expect(find.byKey(const Key('entry-note-suggestions')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('entry-amount-display'))).data,
      '£15.50',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('entry-note')))
          .controller!
          .text,
      'Team lunch',
    );
    await tester.tap(find.byKey(const Key('entry-save')));
    await tester.pumpAndSettle();

    expect(text(tester, const Key('home-month-expense')), '£31.00');
    final entries = db.listEntries(
      ledgerIds: <String>[db.listLedgers().single.id],
    );
    expect(entries, hasLength(2));
    expect(entries.map((e) => e.categoryName).toSet(), <String>{'Dining'});
    expect(entries.map((e) => e.note).toSet(), <String>{'Team lunch'});
  });

  testWidgets('transfer between accounts and assets net worth', (tester) async {
    await pumpApp(tester);
    await onboard(tester);

    // Add a cash account from Assets.
    await tester.tap(find.text('Assets'));
    await tester.pumpAndSettle();
    expect(text(tester, const Key('net-worth')), '£1,000.00');
    await tester.tap(find.byKey(const Key('add-account')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('account-name')), 'Wallet');
    await tester.tap(find.text('Cash').last);
    await tester.ensureVisible(find.byKey(const Key('account-save')));
    await tester.tap(find.byKey(const Key('account-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-Wallet')), findsOneWidget);

    // The + is a Home-only action.
    expect(find.byKey(const Key('quick-entry-button')), findsNothing);

    // Transfer £40 with a £1 fee from the bank account to the wallet.
    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick-entry-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('kind-transfer_out')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('To'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wallet').last);
    await tester.pumpAndSettle();
    await keys(tester, '4 0');
    await tester.tap(find.byKey(const Key('transfer-fee')));
    await tester.pump();
    await keys(tester, '1');
    await tester.tap(find.byKey(const Key('entry-save')));
    await tester.pumpAndSettle();

    // Net worth drops only by the fee; the wallet received £40.
    await tester.tap(find.text('Assets').last);
    await tester.pumpAndSettle();
    expect(text(tester, const Key('net-worth')), '£999.00');
    await tester.tap(find.byKey(const Key('account-Wallet')));
    await tester.pumpAndSettle();
    expect(text(tester, const Key('account-balance')), '£40.00');
    expect(find.text('Fee £1.00'), findsOneWidget);
  });

  testWidgets('language switch and persisted preferences', (tester) async {
    await pumpApp(tester);
    await onboard(tester);
    await tester.tap(find.text('Me'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('locale-zh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('locale-zh')));
    await tester.pumpAndSettle();
    expect(find.text('我的'), findsWidgets);
    expect(db.readPreferences()['locale'], 'zh');
  });
}
