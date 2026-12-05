import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Aurum Ledger'**
  String get appName;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get navCalendar;

  /// No description provided for @navStats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get navStats;

  /// No description provided for @navAssets.
  ///
  /// In en, this message translates to:
  /// **'Assets'**
  String get navAssets;

  /// No description provided for @navMe.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get navMe;

  /// No description provided for @addEntry.
  ///
  /// In en, this message translates to:
  /// **'New entry'**
  String get addEntry;

  /// No description provided for @editEntry.
  ///
  /// In en, this message translates to:
  /// **'Edit entry'**
  String get editEntry;

  /// No description provided for @expense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense;

  /// No description provided for @income.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get income;

  /// No description provided for @transfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get transfer;

  /// No description provided for @net.
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get net;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @refund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get refund;

  /// No description provided for @reimbursement.
  ///
  /// In en, this message translates to:
  /// **'Reimbursement'**
  String get reimbursement;

  /// No description provided for @adjustment.
  ///
  /// In en, this message translates to:
  /// **'Balance adjustment'**
  String get adjustment;

  /// No description provided for @cardRepayment.
  ///
  /// In en, this message translates to:
  /// **'Card repayment'**
  String get cardRepayment;

  /// No description provided for @debtBorrowing.
  ///
  /// In en, this message translates to:
  /// **'Borrowed'**
  String get debtBorrowing;

  /// No description provided for @debtRepayment.
  ///
  /// In en, this message translates to:
  /// **'Loan repayment'**
  String get debtRepayment;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @recent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recent;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @noEntriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded yet'**
  String get noEntriesTitle;

  /// No description provided for @noEntriesBody.
  ///
  /// In en, this message translates to:
  /// **'Tap + to record your first entry.'**
  String get noEntriesBody;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No matching entries'**
  String get noResults;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search notes, categories, accounts'**
  String get searchHint;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @dailyAverage.
  ///
  /// In en, this message translates to:
  /// **'Daily avg.'**
  String get dailyAverage;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @notePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Add a note…'**
  String get notePlaceholder;

  /// No description provided for @from.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// No description provided for @to.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get to;

  /// No description provided for @fee.
  ///
  /// In en, this message translates to:
  /// **'Fee'**
  String get fee;

  /// No description provided for @received.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get received;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get duplicate;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @deleteEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this entry?'**
  String get deleteEntryTitle;

  /// No description provided for @deleteEntryBody.
  ///
  /// In en, this message translates to:
  /// **'Balances update immediately. An audit record is kept.'**
  String get deleteEntryBody;

  /// No description provided for @deleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get deleted;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @duplicated.
  ///
  /// In en, this message translates to:
  /// **'Recorded again for today'**
  String get duplicated;

  /// No description provided for @enterAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount'**
  String get enterAmount;

  /// No description provided for @invalidExpression.
  ///
  /// In en, this message translates to:
  /// **'That calculation isn\'t valid'**
  String get invalidExpression;

  /// No description provided for @chooseCategory.
  ///
  /// In en, this message translates to:
  /// **'Pick a category'**
  String get chooseCategory;

  /// No description provided for @needAccount.
  ///
  /// In en, this message translates to:
  /// **'Add an account first'**
  String get needAccount;

  /// No description provided for @sameAccount.
  ///
  /// In en, this message translates to:
  /// **'Choose two different accounts'**
  String get sameAccount;

  /// No description provided for @enterReceived.
  ///
  /// In en, this message translates to:
  /// **'Enter the received amount'**
  String get enterReceived;

  /// No description provided for @manage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get manage;

  /// No description provided for @noEntriesOnDay.
  ///
  /// In en, this message translates to:
  /// **'No entries on this day'**
  String get noEntriesOnDay;

  /// No description provided for @week.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get week;

  /// No description provided for @month.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get month;

  /// No description provided for @year.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get year;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @topCategories.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get topCategories;

  /// No description provided for @trend.
  ///
  /// In en, this message translates to:
  /// **'Trend'**
  String get trend;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'No data for this period'**
  String get noData;

  /// No description provided for @average.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get average;

  /// No description provided for @netWorth.
  ///
  /// In en, this message translates to:
  /// **'Net worth'**
  String get netWorth;

  /// No description provided for @assetsTotal.
  ///
  /// In en, this message translates to:
  /// **'Assets'**
  String get assetsTotal;

  /// No description provided for @liabilities.
  ///
  /// In en, this message translates to:
  /// **'Liabilities'**
  String get liabilities;

  /// No description provided for @addAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get addAccount;

  /// No description provided for @editAccount.
  ///
  /// In en, this message translates to:
  /// **'Edit account'**
  String get editAccount;

  /// No description provided for @accounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accounts;

  /// No description provided for @accountName.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get accountName;

  /// No description provided for @accountType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get accountType;

  /// No description provided for @currency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currency;

  /// No description provided for @openingBalance.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get openingBalance;

  /// No description provided for @currentBalance.
  ///
  /// In en, this message translates to:
  /// **'Current balance'**
  String get currentBalance;

  /// No description provided for @adjustBalance.
  ///
  /// In en, this message translates to:
  /// **'Adjust balance'**
  String get adjustBalance;

  /// No description provided for @adjustBalanceHint.
  ///
  /// In en, this message translates to:
  /// **'Records an audited reconciliation adjustment for the difference.'**
  String get adjustBalanceHint;

  /// No description provided for @newBalance.
  ///
  /// In en, this message translates to:
  /// **'Actual balance'**
  String get newBalance;

  /// No description provided for @archiveAccount.
  ///
  /// In en, this message translates to:
  /// **'Archive account'**
  String get archiveAccount;

  /// No description provided for @archiveAccountBody.
  ///
  /// In en, this message translates to:
  /// **'The account is hidden from lists and pickers. Its history is kept.'**
  String get archiveAccountBody;

  /// No description provided for @typeCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get typeCash;

  /// No description provided for @typeBank.
  ///
  /// In en, this message translates to:
  /// **'Bank account'**
  String get typeBank;

  /// No description provided for @typeDebit.
  ///
  /// In en, this message translates to:
  /// **'Debit card'**
  String get typeDebit;

  /// No description provided for @typeCredit.
  ///
  /// In en, this message translates to:
  /// **'Credit card'**
  String get typeCredit;

  /// No description provided for @typeEWallet.
  ///
  /// In en, this message translates to:
  /// **'E-wallet'**
  String get typeEWallet;

  /// No description provided for @typeStoredValue.
  ///
  /// In en, this message translates to:
  /// **'Stored value'**
  String get typeStoredValue;

  /// No description provided for @typeDebt.
  ///
  /// In en, this message translates to:
  /// **'Loan / debt'**
  String get typeDebt;

  /// No description provided for @otherCurrencies.
  ///
  /// In en, this message translates to:
  /// **'Other currencies'**
  String get otherCurrencies;

  /// No description provided for @netWorthRateMissing.
  ///
  /// In en, this message translates to:
  /// **'Exchange rates unavailable: other currencies are not included yet. Tap to retry.'**
  String get netWorthRateMissing;

  /// No description provided for @noAccounts.
  ///
  /// In en, this message translates to:
  /// **'No accounts yet'**
  String get noAccounts;

  /// No description provided for @ledgers.
  ///
  /// In en, this message translates to:
  /// **'Ledgers'**
  String get ledgers;

  /// No description provided for @newLedger.
  ///
  /// In en, this message translates to:
  /// **'New ledger'**
  String get newLedger;

  /// No description provided for @ledgerName.
  ///
  /// In en, this message translates to:
  /// **'Ledger name'**
  String get ledgerName;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @newCategory.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get newCategory;

  /// No description provided for @editCategory.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get editCategory;

  /// No description provided for @categoryName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get categoryName;

  /// No description provided for @icon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get icon;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @archiveCategory.
  ///
  /// In en, this message translates to:
  /// **'Archive category'**
  String get archiveCategory;

  /// No description provided for @archiveCategoryBody.
  ///
  /// In en, this message translates to:
  /// **'It disappears from the entry panel. Past entries keep it.'**
  String get archiveCategoryBody;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeAmoled.
  ///
  /// In en, this message translates to:
  /// **'Pure black'**
  String get themeAmoled;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @hideAmounts.
  ///
  /// In en, this message translates to:
  /// **'Hide amounts'**
  String get hideAmounts;

  /// No description provided for @hideAmountsBody.
  ///
  /// In en, this message translates to:
  /// **'Mask balances and totals on screen'**
  String get hideAmountsBody;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Data & security'**
  String get security;

  /// No description provided for @securityBody.
  ///
  /// In en, this message translates to:
  /// **'Everything stays on this device in an SQLCipher-encrypted database. Nothing is uploaded.'**
  String get securityBody;

  /// No description provided for @webPreviewNote.
  ///
  /// In en, this message translates to:
  /// **'Browser preview: data is kept in this browser only and is not encrypted. Use test data.'**
  String get webPreviewNote;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Every coin, accounted for.'**
  String get welcomeTitle;

  /// No description provided for @welcomeBody.
  ///
  /// In en, this message translates to:
  /// **'A private, offline ledger with exact-to-the-cent arithmetic.'**
  String get welcomeBody;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get getStarted;

  /// No description provided for @setupLedgerTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your ledger'**
  String get setupLedgerTitle;

  /// No description provided for @setupAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Add your first account'**
  String get setupAccountTitle;

  /// No description provided for @setupAccountBody.
  ///
  /// In en, this message translates to:
  /// **'You can add cards, wallets and loans later in Assets.'**
  String get setupAccountBody;

  /// No description provided for @defaultLedgerName.
  ///
  /// In en, this message translates to:
  /// **'Everyday'**
  String get defaultLedgerName;

  /// No description provided for @defaultAccountName.
  ///
  /// In en, this message translates to:
  /// **'Current account'**
  String get defaultAccountName;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @finish.
  ///
  /// In en, this message translates to:
  /// **'Start bookkeeping'**
  String get finish;

  /// No description provided for @baseCurrency.
  ///
  /// In en, this message translates to:
  /// **'Main currency'**
  String get baseCurrency;

  /// No description provided for @baseCurrencyHint.
  ///
  /// In en, this message translates to:
  /// **'Everything is shown and totalled in this currency. You can change it later under Ledgers.'**
  String get baseCurrencyHint;

  /// No description provided for @edited.
  ///
  /// In en, this message translates to:
  /// **'Edited'**
  String get edited;

  /// No description provided for @switchLedger.
  ///
  /// In en, this message translates to:
  /// **'Switch ledger'**
  String get switchLedger;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get thisMonth;

  /// No description provided for @transactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactions;

  /// No description provided for @calculator.
  ///
  /// In en, this message translates to:
  /// **'Calculator'**
  String get calculator;

  /// No description provided for @cannotDelete.
  ///
  /// In en, this message translates to:
  /// **'Can\'t delete'**
  String get cannotDelete;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @entriesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No entries} =1{1 entry} other{{count} entries}}'**
  String entriesCount(int count);

  /// No description provided for @otherCurrencyNote.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry is waiting for an exchange rate and isn\'t included} other{{count} entries are waiting for an exchange rate and aren\'t included}}'**
  String otherCurrencyNote(int count);

  /// No description provided for @feeAmount.
  ///
  /// In en, this message translates to:
  /// **'Fee {amount}'**
  String feeAmount(String amount);

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t complete that: {message}'**
  String errorGeneric(String message);

  /// No description provided for @expenseOfPeriod.
  ///
  /// In en, this message translates to:
  /// **'{period} expense'**
  String expenseOfPeriod(String period);

  /// No description provided for @incomeOfPeriod.
  ///
  /// In en, this message translates to:
  /// **'{period} income'**
  String incomeOfPeriod(String period);

  /// No description provided for @shareOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{percent} of total'**
  String shareOfTotal(String percent);

  /// No description provided for @trySample.
  ///
  /// In en, this message translates to:
  /// **'Try with sample data'**
  String get trySample;

  /// No description provided for @custom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get custom;

  /// No description provided for @dataSection.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get dataSection;

  /// No description provided for @dataTitle.
  ///
  /// In en, this message translates to:
  /// **'Import & export'**
  String get dataTitle;

  /// No description provided for @dataTitleBody.
  ///
  /// In en, this message translates to:
  /// **'Spreadsheets and full backups'**
  String get dataTitleBody;

  /// No description provided for @exportEntries.
  ///
  /// In en, this message translates to:
  /// **'Export entries'**
  String get exportEntries;

  /// No description provided for @allTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get allTime;

  /// No description provided for @thisYear.
  ///
  /// In en, this message translates to:
  /// **'This year'**
  String get thisYear;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'CSV'**
  String get exportCsv;

  /// No description provided for @exportExcel.
  ///
  /// In en, this message translates to:
  /// **'Excel'**
  String get exportExcel;

  /// No description provided for @plaintextWarning.
  ///
  /// In en, this message translates to:
  /// **'Exported files are not encrypted. Keep them somewhere safe.'**
  String get plaintextWarning;

  /// No description provided for @importEntries.
  ///
  /// In en, this message translates to:
  /// **'Import entries'**
  String get importEntries;

  /// No description provided for @importEntriesBody.
  ///
  /// In en, this message translates to:
  /// **'CSV or Excel into the current ledger. Columns are detected automatically, and an export from this app works as a template.'**
  String get importEntriesBody;

  /// No description provided for @fullBackup.
  ///
  /// In en, this message translates to:
  /// **'Full backup'**
  String get fullBackup;

  /// No description provided for @exportBackup.
  ///
  /// In en, this message translates to:
  /// **'Export backup'**
  String get exportBackup;

  /// No description provided for @exportBackupBody.
  ///
  /// In en, this message translates to:
  /// **'Every ledger, account, category, entry and setting in one JSON file.'**
  String get exportBackupBody;

  /// No description provided for @restoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup'**
  String get restoreBackup;

  /// No description provided for @restoreBackupBody.
  ///
  /// In en, this message translates to:
  /// **'Replaces all data in the app.'**
  String get restoreBackupBody;

  /// No description provided for @restoreConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace all data?'**
  String get restoreConfirmTitle;

  /// No description provided for @restoreConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The backup holds {ledgers} ledgers and {entries} records. Everything currently in the app will be replaced, and this cannot be undone.'**
  String restoreConfirmBody(int ledgers, int entries);

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @restored.
  ///
  /// In en, this message translates to:
  /// **'Backup restored'**
  String get restored;

  /// No description provided for @savedFile.
  ///
  /// In en, this message translates to:
  /// **'Saved {name}'**
  String savedFile(String name);

  /// No description provided for @importHistory.
  ///
  /// In en, this message translates to:
  /// **'Import history'**
  String get importHistory;

  /// No description provided for @importSummary.
  ///
  /// In en, this message translates to:
  /// **'{imported} imported · {skipped} skipped'**
  String importSummary(int imported, int skipped);

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @undone.
  ///
  /// In en, this message translates to:
  /// **'Undone'**
  String get undone;

  /// No description provided for @undoImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Undo this import?'**
  String get undoImportTitle;

  /// No description provided for @undoImportBody.
  ///
  /// In en, this message translates to:
  /// **'Every entry this import added will be removed.'**
  String get undoImportBody;

  /// No description provided for @importUndoConflict.
  ///
  /// In en, this message translates to:
  /// **'Some imported entries were edited or linked afterwards. Delete or revert them by hand first.'**
  String get importUndoConflict;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Import preview'**
  String get importTitle;

  /// No description provided for @rowsInFile.
  ///
  /// In en, this message translates to:
  /// **'{count} rows'**
  String rowsInFile(int count);

  /// No description provided for @statusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get statusReady;

  /// No description provided for @statusDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get statusDuplicate;

  /// No description provided for @statusUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Not supported'**
  String get statusUnsupported;

  /// No description provided for @statusError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get statusError;

  /// No description provided for @columns.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get columns;

  /// No description provided for @notUsed.
  ///
  /// In en, this message translates to:
  /// **'Not used'**
  String get notUsed;

  /// No description provided for @fieldId.
  ///
  /// In en, this message translates to:
  /// **'Source ID'**
  String get fieldId;

  /// No description provided for @fieldTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get fieldTime;

  /// No description provided for @fieldType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get fieldType;

  /// No description provided for @fieldAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get fieldAmount;

  /// No description provided for @fieldToAccountType.
  ///
  /// In en, this message translates to:
  /// **'To account type'**
  String get fieldToAccountType;

  /// No description provided for @fieldToAccount.
  ///
  /// In en, this message translates to:
  /// **'To account'**
  String get fieldToAccount;

  /// No description provided for @fieldToAmount.
  ///
  /// In en, this message translates to:
  /// **'Received amount'**
  String get fieldToAmount;

  /// No description provided for @fieldParentCategory.
  ///
  /// In en, this message translates to:
  /// **'Parent category'**
  String get fieldParentCategory;

  /// No description provided for @dateOrder.
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get dateOrder;

  /// No description provided for @dateOrderYmd.
  ///
  /// In en, this message translates to:
  /// **'Year first'**
  String get dateOrderYmd;

  /// No description provided for @dateOrderDmy.
  ///
  /// In en, this message translates to:
  /// **'Day/Month'**
  String get dateOrderDmy;

  /// No description provided for @dateOrderMdy.
  ///
  /// In en, this message translates to:
  /// **'Month/Day'**
  String get dateOrderMdy;

  /// No description provided for @dateOrderHint.
  ///
  /// In en, this message translates to:
  /// **'Dates like 05/03 fit both day-first and month-first. Check a few rows below.'**
  String get dateOrderHint;

  /// No description provided for @willCreate.
  ///
  /// In en, this message translates to:
  /// **'Will be created'**
  String get willCreate;

  /// No description provided for @importCommit.
  ///
  /// In en, this message translates to:
  /// **'Import {count} entries'**
  String importCommit(int count);

  /// No description provided for @importDone.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} entries'**
  String importDone(int count);

  /// No description provided for @importMappingMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the date and amount columns.'**
  String get importMappingMissing;

  /// No description provided for @importNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing new to import.'**
  String get importNothing;

  /// No description provided for @fileUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This file could not be read. Use UTF-8 CSV or .xlsx.'**
  String get fileUnreadable;

  /// No description provided for @backupInvalid.
  ///
  /// In en, this message translates to:
  /// **'This is not a valid Aurum Ledger backup.'**
  String get backupInvalid;

  /// No description provided for @fileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file is too large (max 20 MB).'**
  String get fileTooLarge;

  /// No description provided for @moreRows.
  ///
  /// In en, this message translates to:
  /// **'…and {count} more rows'**
  String moreRows(int count);

  /// No description provided for @exportThisRange.
  ///
  /// In en, this message translates to:
  /// **'Export this range'**
  String get exportThisRange;

  /// No description provided for @issueMissingDate.
  ///
  /// In en, this message translates to:
  /// **'Missing date'**
  String get issueMissingDate;

  /// No description provided for @issueBadDate.
  ///
  /// In en, this message translates to:
  /// **'Date not recognised'**
  String get issueBadDate;

  /// No description provided for @issueMissingAmount.
  ///
  /// In en, this message translates to:
  /// **'Missing amount'**
  String get issueMissingAmount;

  /// No description provided for @issueBadAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount not recognised'**
  String get issueBadAmount;

  /// No description provided for @issueZeroAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount is zero'**
  String get issueZeroAmount;

  /// No description provided for @issueUnknownType.
  ///
  /// In en, this message translates to:
  /// **'Type not recognised'**
  String get issueUnknownType;

  /// No description provided for @issueUnsupportedType.
  ///
  /// In en, this message translates to:
  /// **'Refunds, reimbursements and adjustments cannot come from a table. Use a full backup.'**
  String get issueUnsupportedType;

  /// No description provided for @issueMissingAccount.
  ///
  /// In en, this message translates to:
  /// **'Missing account'**
  String get issueMissingAccount;

  /// No description provided for @issueMissingToAccount.
  ///
  /// In en, this message translates to:
  /// **'Missing target account'**
  String get issueMissingToAccount;

  /// No description provided for @issueSameAccount.
  ///
  /// In en, this message translates to:
  /// **'Same account on both sides'**
  String get issueSameAccount;

  /// No description provided for @issueCurrencyMismatch.
  ///
  /// In en, this message translates to:
  /// **'Currency does not match the account'**
  String get issueCurrencyMismatch;

  /// No description provided for @issueMissingToAmount.
  ///
  /// In en, this message translates to:
  /// **'Different currencies need a received amount'**
  String get issueMissingToAmount;

  /// No description provided for @issueBadFee.
  ///
  /// In en, this message translates to:
  /// **'Fee not recognised'**
  String get issueBadFee;

  /// No description provided for @issueUnsupportedMovement.
  ///
  /// In en, this message translates to:
  /// **'This card or loan movement is not supported'**
  String get issueUnsupportedMovement;

  /// No description provided for @moreColumns.
  ///
  /// In en, this message translates to:
  /// **'More columns'**
  String get moreColumns;

  /// No description provided for @addSubcategory.
  ///
  /// In en, this message translates to:
  /// **'Subcategory'**
  String get addSubcategory;

  /// No description provided for @subcategoryOf.
  ///
  /// In en, this message translates to:
  /// **'Subcategory of {name}'**
  String subcategoryOf(String name);

  /// No description provided for @wholeCategory.
  ///
  /// In en, this message translates to:
  /// **'{name} (all)'**
  String wholeCategory(String name);

  /// No description provided for @fxRateTitle.
  ///
  /// In en, this message translates to:
  /// **'Exchange rate'**
  String get fxRateTitle;

  /// No description provided for @fxUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'No rate is available for this currency yet (offline). Enter the rate to use; it is kept as typed.'**
  String get fxUnavailableBody;

  /// No description provided for @fxLoading.
  ///
  /// In en, this message translates to:
  /// **'Getting the rate…'**
  String get fxLoading;

  /// No description provided for @fxUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No rate yet — tap to enter one'**
  String get fxUnavailable;

  /// No description provided for @fxManual.
  ///
  /// In en, this message translates to:
  /// **'manual'**
  String get fxManual;

  /// No description provided for @fxLastKnown.
  ///
  /// In en, this message translates to:
  /// **'last known rate, updates when online'**
  String get fxLastKnown;

  /// No description provided for @otherCurrenciesHint.
  ///
  /// In en, this message translates to:
  /// **'Optional. You can record in these; everything is shown in the main currency.'**
  String get otherCurrenciesHint;

  /// No description provided for @ledgerCurrencies.
  ///
  /// In en, this message translates to:
  /// **'Currencies'**
  String get ledgerCurrencies;

  /// No description provided for @baseChangeNote.
  ///
  /// In en, this message translates to:
  /// **'{from} becomes an other currency. All entries are re-converted to {to} at their own dates\' rates.'**
  String baseChangeNote(String from, String to);

  /// No description provided for @byCurrency.
  ///
  /// In en, this message translates to:
  /// **'By currency'**
  String get byCurrency;

  /// No description provided for @enteredAmount.
  ///
  /// In en, this message translates to:
  /// **'Entered as'**
  String get enteredAmount;

  /// No description provided for @baseAmount.
  ///
  /// In en, this message translates to:
  /// **'In main currency'**
  String get baseAmount;

  /// No description provided for @fxOldRateTitle.
  ///
  /// In en, this message translates to:
  /// **'Old exchange rate'**
  String get fxOldRateTitle;

  /// No description provided for @fxOldRateBody.
  ///
  /// In en, this message translates to:
  /// **'Offline: the only rate available is from {date}, more than seven days old. Save anyway? It is recomputed with the day\'s rate once online.'**
  String fxOldRateBody(String date);

  /// No description provided for @moreCurrencies.
  ///
  /// In en, this message translates to:
  /// **'More currencies'**
  String get moreCurrencies;

  /// No description provided for @iconGroupFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get iconGroupFood;

  /// No description provided for @iconGroupTransport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get iconGroupTransport;

  /// No description provided for @iconGroupShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get iconGroupShopping;

  /// No description provided for @iconGroupHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get iconGroupHome;

  /// No description provided for @iconGroupFun.
  ///
  /// In en, this message translates to:
  /// **'Leisure'**
  String get iconGroupFun;

  /// No description provided for @iconGroupTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get iconGroupTravel;

  /// No description provided for @iconGroupHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get iconGroupHealth;

  /// No description provided for @iconGroupFamily.
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get iconGroupFamily;

  /// No description provided for @iconGroupLearning.
  ///
  /// In en, this message translates to:
  /// **'Study & work'**
  String get iconGroupLearning;

  /// No description provided for @iconGroupFinance.
  ///
  /// In en, this message translates to:
  /// **'Money'**
  String get iconGroupFinance;

  /// No description provided for @iconGroupOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get iconGroupOther;

  /// No description provided for @deleteLedgerTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete ledger?'**
  String get deleteLedgerTitle;

  /// No description provided for @deleteLedgerBody.
  ///
  /// In en, this message translates to:
  /// **'“{name}” and all its entries, accounts and categories will be deleted. This cannot be undone.'**
  String deleteLedgerBody(String name);

  /// No description provided for @ledgerDeleted.
  ///
  /// In en, this message translates to:
  /// **'Ledger deleted'**
  String get ledgerDeleted;

  /// No description provided for @accountCurrenciesHint.
  ///
  /// In en, this message translates to:
  /// **'Optional. Entries in these currencies go straight into their own balance, without conversion.'**
  String get accountCurrenciesHint;

  /// No description provided for @accountMainChangeNote.
  ///
  /// In en, this message translates to:
  /// **'{from} stays as an other currency. Past entries keep their own currency.'**
  String accountMainChangeNote(String from);

  /// No description provided for @accountCurrencyInUse.
  ///
  /// In en, this message translates to:
  /// **'{currencies} still has entries in this account and can\'t be removed.'**
  String accountCurrencyInUse(String currencies);

  /// No description provided for @balanceInCurrency.
  ///
  /// In en, this message translates to:
  /// **'Balance in'**
  String get balanceInCurrency;

  /// No description provided for @importAddsCurrencies.
  ///
  /// In en, this message translates to:
  /// **'{account}: add {currencies}'**
  String importAddsCurrencies(String account, String currencies);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
