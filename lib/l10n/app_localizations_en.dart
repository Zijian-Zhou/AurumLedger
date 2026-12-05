// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Aurum Ledger';

  @override
  String get navHome => 'Home';

  @override
  String get navCalendar => 'Calendar';

  @override
  String get navStats => 'Stats';

  @override
  String get navAssets => 'Assets';

  @override
  String get navMe => 'Me';

  @override
  String get addEntry => 'New entry';

  @override
  String get editEntry => 'Edit entry';

  @override
  String get expense => 'Expense';

  @override
  String get income => 'Income';

  @override
  String get transfer => 'Transfer';

  @override
  String get net => 'Net';

  @override
  String get balance => 'Balance';

  @override
  String get refund => 'Refund';

  @override
  String get reimbursement => 'Reimbursement';

  @override
  String get adjustment => 'Balance adjustment';

  @override
  String get cardRepayment => 'Card repayment';

  @override
  String get debtBorrowing => 'Borrowed';

  @override
  String get debtRepayment => 'Loan repayment';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get recent => 'Recent';

  @override
  String get seeAll => 'See all';

  @override
  String get noEntriesTitle => 'Nothing recorded yet';

  @override
  String get noEntriesBody => 'Tap + to record your first entry.';

  @override
  String get noResults => 'No matching entries';

  @override
  String get searchHint => 'Search notes, categories, accounts';

  @override
  String get all => 'All';

  @override
  String get dailyAverage => 'Daily avg.';

  @override
  String get account => 'Account';

  @override
  String get category => 'Category';

  @override
  String get date => 'Date';

  @override
  String get note => 'Note';

  @override
  String get notePlaceholder => 'Add a note…';

  @override
  String get from => 'From';

  @override
  String get to => 'To';

  @override
  String get fee => 'Fee';

  @override
  String get received => 'Received';

  @override
  String get save => 'Save';

  @override
  String get done => 'Done';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get duplicate => 'Copy';

  @override
  String get confirm => 'Confirm';

  @override
  String get deleteEntryTitle => 'Delete this entry?';

  @override
  String get deleteEntryBody =>
      'Balances update immediately. An audit record is kept.';

  @override
  String get deleted => 'Deleted';

  @override
  String get saved => 'Saved';

  @override
  String get duplicated => 'Recorded again for today';

  @override
  String get enterAmount => 'Enter an amount';

  @override
  String get invalidExpression => 'That calculation isn\'t valid';

  @override
  String get chooseCategory => 'Pick a category';

  @override
  String get needAccount => 'Add an account first';

  @override
  String get sameAccount => 'Choose two different accounts';

  @override
  String get enterReceived => 'Enter the received amount';

  @override
  String get manage => 'Manage';

  @override
  String get noEntriesOnDay => 'No entries on this day';

  @override
  String get week => 'Week';

  @override
  String get month => 'Month';

  @override
  String get year => 'Year';

  @override
  String get total => 'Total';

  @override
  String get topCategories => 'By category';

  @override
  String get trend => 'Trend';

  @override
  String get noData => 'No data for this period';

  @override
  String get average => 'Average';

  @override
  String get netWorth => 'Net worth';

  @override
  String get assetsTotal => 'Assets';

  @override
  String get liabilities => 'Liabilities';

  @override
  String get addAccount => 'Add account';

  @override
  String get editAccount => 'Edit account';

  @override
  String get accounts => 'Accounts';

  @override
  String get accountName => 'Account name';

  @override
  String get accountType => 'Type';

  @override
  String get currency => 'Currency';

  @override
  String get openingBalance => 'Opening balance';

  @override
  String get currentBalance => 'Current balance';

  @override
  String get adjustBalance => 'Adjust balance';

  @override
  String get adjustBalanceHint =>
      'Records an audited reconciliation adjustment for the difference.';

  @override
  String get newBalance => 'Actual balance';

  @override
  String get archiveAccount => 'Archive account';

  @override
  String get archiveAccountBody =>
      'The account is hidden from lists and pickers. Its history is kept.';

  @override
  String get typeCash => 'Cash';

  @override
  String get typeBank => 'Bank account';

  @override
  String get typeDebit => 'Debit card';

  @override
  String get typeCredit => 'Credit card';

  @override
  String get typeEWallet => 'E-wallet';

  @override
  String get typeStoredValue => 'Stored value';

  @override
  String get typeDebt => 'Loan / debt';

  @override
  String get otherCurrencies => 'Other currencies';

  @override
  String get netWorthRateMissing =>
      'Exchange rates unavailable: other currencies are not included yet. Tap to retry.';

  @override
  String get noAccounts => 'No accounts yet';

  @override
  String get ledgers => 'Ledgers';

  @override
  String get newLedger => 'New ledger';

  @override
  String get ledgerName => 'Ledger name';

  @override
  String get rename => 'Rename';

  @override
  String get categories => 'Categories';

  @override
  String get newCategory => 'New category';

  @override
  String get editCategory => 'Edit category';

  @override
  String get categoryName => 'Name';

  @override
  String get icon => 'Icon';

  @override
  String get color => 'Color';

  @override
  String get archiveCategory => 'Archive category';

  @override
  String get archiveCategoryBody =>
      'It disappears from the entry panel. Past entries keep it.';

  @override
  String get appearance => 'Appearance';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeAmoled => 'Pure black';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get hideAmounts => 'Hide amounts';

  @override
  String get hideAmountsBody => 'Mask balances and totals on screen';

  @override
  String get security => 'Data & security';

  @override
  String get securityBody =>
      'Everything stays on this device in an SQLCipher-encrypted database. Nothing is uploaded.';

  @override
  String get webPreviewNote =>
      'Browser preview: data is kept in this browser only and is not encrypted. Use test data.';

  @override
  String get about => 'About';

  @override
  String get version => 'Version';

  @override
  String get welcomeTitle => 'Every coin, accounted for.';

  @override
  String get welcomeBody =>
      'A private, offline ledger with exact-to-the-cent arithmetic.';

  @override
  String get getStarted => 'Get started';

  @override
  String get setupLedgerTitle => 'Create your ledger';

  @override
  String get setupAccountTitle => 'Add your first account';

  @override
  String get setupAccountBody =>
      'You can add cards, wallets and loans later in Assets.';

  @override
  String get defaultLedgerName => 'Everyday';

  @override
  String get defaultAccountName => 'Current account';

  @override
  String get next => 'Next';

  @override
  String get finish => 'Start bookkeeping';

  @override
  String get baseCurrency => 'Main currency';

  @override
  String get baseCurrencyHint =>
      'Everything is shown and totalled in this currency. You can change it later under Ledgers.';

  @override
  String get edited => 'Edited';

  @override
  String get switchLedger => 'Switch ledger';

  @override
  String get thisMonth => 'This month';

  @override
  String get transactions => 'Transactions';

  @override
  String get calculator => 'Calculator';

  @override
  String get cannotDelete => 'Can\'t delete';

  @override
  String get required => 'Required';

  @override
  String entriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
      zero: 'No entries',
    );
    return '$_temp0';
  }

  @override
  String otherCurrencyNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count entries are waiting for an exchange rate and aren\'t included',
      one: '1 entry is waiting for an exchange rate and isn\'t included',
    );
    return '$_temp0';
  }

  @override
  String feeAmount(String amount) {
    return 'Fee $amount';
  }

  @override
  String errorGeneric(String message) {
    return 'Couldn\'t complete that: $message';
  }

  @override
  String expenseOfPeriod(String period) {
    return '$period expense';
  }

  @override
  String incomeOfPeriod(String period) {
    return '$period income';
  }

  @override
  String shareOfTotal(String percent) {
    return '$percent of total';
  }

  @override
  String get trySample => 'Try with sample data';

  @override
  String get custom => 'Custom';

  @override
  String get dataSection => 'Data';

  @override
  String get dataTitle => 'Import & export';

  @override
  String get dataTitleBody => 'Spreadsheets and full backups';

  @override
  String get exportEntries => 'Export entries';

  @override
  String get allTime => 'All time';

  @override
  String get thisYear => 'This year';

  @override
  String get exportCsv => 'CSV';

  @override
  String get exportExcel => 'Excel';

  @override
  String get plaintextWarning =>
      'Exported files are not encrypted. Keep them somewhere safe.';

  @override
  String get importEntries => 'Import entries';

  @override
  String get importEntriesBody =>
      'CSV or Excel into the current ledger. Columns are detected automatically, and an export from this app works as a template.';

  @override
  String get fullBackup => 'Full backup';

  @override
  String get exportBackup => 'Export backup';

  @override
  String get exportBackupBody =>
      'Every ledger, account, category, entry and setting in one JSON file.';

  @override
  String get restoreBackup => 'Restore from backup';

  @override
  String get restoreBackupBody => 'Replaces all data in the app.';

  @override
  String get restoreConfirmTitle => 'Replace all data?';

  @override
  String restoreConfirmBody(int ledgers, int entries) {
    return 'The backup holds $ledgers ledgers and $entries records. Everything currently in the app will be replaced, and this cannot be undone.';
  }

  @override
  String get restore => 'Restore';

  @override
  String get restored => 'Backup restored';

  @override
  String savedFile(String name) {
    return 'Saved $name';
  }

  @override
  String get importHistory => 'Import history';

  @override
  String importSummary(int imported, int skipped) {
    return '$imported imported · $skipped skipped';
  }

  @override
  String get undo => 'Undo';

  @override
  String get undone => 'Undone';

  @override
  String get undoImportTitle => 'Undo this import?';

  @override
  String get undoImportBody => 'Every entry this import added will be removed.';

  @override
  String get importUndoConflict =>
      'Some imported entries were edited or linked afterwards. Delete or revert them by hand first.';

  @override
  String get importTitle => 'Import preview';

  @override
  String rowsInFile(int count) {
    return '$count rows';
  }

  @override
  String get statusReady => 'Ready';

  @override
  String get statusDuplicate => 'Duplicate';

  @override
  String get statusUnsupported => 'Not supported';

  @override
  String get statusError => 'Error';

  @override
  String get columns => 'Columns';

  @override
  String get notUsed => 'Not used';

  @override
  String get fieldId => 'Source ID';

  @override
  String get fieldTime => 'Time';

  @override
  String get fieldType => 'Type';

  @override
  String get fieldAmount => 'Amount';

  @override
  String get fieldToAccountType => 'To account type';

  @override
  String get fieldToAccount => 'To account';

  @override
  String get fieldToAmount => 'Received amount';

  @override
  String get fieldParentCategory => 'Parent category';

  @override
  String get dateOrder => 'Date format';

  @override
  String get dateOrderYmd => 'Year first';

  @override
  String get dateOrderDmy => 'Day/Month';

  @override
  String get dateOrderMdy => 'Month/Day';

  @override
  String get dateOrderHint =>
      'Dates like 05/03 fit both day-first and month-first. Check a few rows below.';

  @override
  String get willCreate => 'Will be created';

  @override
  String importCommit(int count) {
    return 'Import $count entries';
  }

  @override
  String importDone(int count) {
    return 'Imported $count entries';
  }

  @override
  String get importMappingMissing => 'Choose the date and amount columns.';

  @override
  String get importNothing => 'Nothing new to import.';

  @override
  String get fileUnreadable =>
      'This file could not be read. Use UTF-8 CSV or .xlsx.';

  @override
  String get backupInvalid => 'This is not a valid Aurum Ledger backup.';

  @override
  String get fileTooLarge => 'The file is too large (max 20 MB).';

  @override
  String moreRows(int count) {
    return '…and $count more rows';
  }

  @override
  String get exportThisRange => 'Export this range';

  @override
  String get issueMissingDate => 'Missing date';

  @override
  String get issueBadDate => 'Date not recognised';

  @override
  String get issueMissingAmount => 'Missing amount';

  @override
  String get issueBadAmount => 'Amount not recognised';

  @override
  String get issueZeroAmount => 'Amount is zero';

  @override
  String get issueUnknownType => 'Type not recognised';

  @override
  String get issueUnsupportedType =>
      'Refunds, reimbursements and adjustments cannot come from a table. Use a full backup.';

  @override
  String get issueMissingAccount => 'Missing account';

  @override
  String get issueMissingToAccount => 'Missing target account';

  @override
  String get issueSameAccount => 'Same account on both sides';

  @override
  String get issueCurrencyMismatch => 'Currency does not match the account';

  @override
  String get issueMissingToAmount =>
      'Different currencies need a received amount';

  @override
  String get issueBadFee => 'Fee not recognised';

  @override
  String get issueUnsupportedMovement =>
      'This card or loan movement is not supported';

  @override
  String get moreColumns => 'More columns';

  @override
  String get addSubcategory => 'Subcategory';

  @override
  String subcategoryOf(String name) {
    return 'Subcategory of $name';
  }

  @override
  String wholeCategory(String name) {
    return '$name (all)';
  }

  @override
  String get fxRateTitle => 'Exchange rate';

  @override
  String get fxUnavailableBody =>
      'No rate is available for this currency yet (offline). Enter the rate to use; it is kept as typed.';

  @override
  String get fxLoading => 'Getting the rate…';

  @override
  String get fxUnavailable => 'No rate yet — tap to enter one';

  @override
  String get fxManual => 'manual';

  @override
  String get fxLastKnown => 'last known rate, updates when online';

  @override
  String get otherCurrenciesHint =>
      'Optional. You can record in these; everything is shown in the main currency.';

  @override
  String get ledgerCurrencies => 'Currencies';

  @override
  String baseChangeNote(String from, String to) {
    return '$from becomes an other currency. All entries are re-converted to $to at their own dates\' rates.';
  }

  @override
  String get byCurrency => 'By currency';

  @override
  String get enteredAmount => 'Entered as';

  @override
  String get baseAmount => 'In main currency';

  @override
  String get fxOldRateTitle => 'Old exchange rate';

  @override
  String fxOldRateBody(String date) {
    return 'Offline: the only rate available is from $date, more than seven days old. Save anyway? It is recomputed with the day\'s rate once online.';
  }

  @override
  String get moreCurrencies => 'More currencies';

  @override
  String get iconGroupFood => 'Food';

  @override
  String get iconGroupTransport => 'Transport';

  @override
  String get iconGroupShopping => 'Shopping';

  @override
  String get iconGroupHome => 'Home';

  @override
  String get iconGroupFun => 'Leisure';

  @override
  String get iconGroupTravel => 'Travel';

  @override
  String get iconGroupHealth => 'Health';

  @override
  String get iconGroupFamily => 'Family';

  @override
  String get iconGroupLearning => 'Study & work';

  @override
  String get iconGroupFinance => 'Money';

  @override
  String get iconGroupOther => 'Other';

  @override
  String get deleteLedgerTitle => 'Delete ledger?';

  @override
  String deleteLedgerBody(String name) {
    return '“$name” and all its entries, accounts and categories will be deleted. This cannot be undone.';
  }

  @override
  String get ledgerDeleted => 'Ledger deleted';

  @override
  String get accountCurrenciesHint =>
      'Optional. Entries in these currencies go straight into their own balance, without conversion.';

  @override
  String accountMainChangeNote(String from) {
    return '$from stays as an other currency. Past entries keep their own currency.';
  }

  @override
  String accountCurrencyInUse(String currencies) {
    return '$currencies still has entries in this account and can\'t be removed.';
  }

  @override
  String get balanceInCurrency => 'Balance in';

  @override
  String importAddsCurrencies(String account, String currencies) {
    return '$account: add $currencies';
  }
}
