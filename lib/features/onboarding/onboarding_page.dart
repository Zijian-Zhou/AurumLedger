import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/data/sample_data.dart';
import 'package:accounting_app/features/assets/account_editor.dart';
import 'package:accounting_app/shared/category_style.dart';
import 'package:accounting_app/shared/money_format.dart';
import 'package:accounting_app/shared/select_field.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Three short steps: welcome + language, ledger + currency, first account.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _pages = PageController();
  final _ledgerName = TextEditingController();
  final _accountName = TextEditingController();
  final _opening = TextEditingController();
  int _step = 0;
  String _currency = 'CNY';
  List<String> _extra = <String>[];
  AccountType _type = AccountType.bank;
  bool _namesSeeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = context.l10n;
    if (!_namesSeeded) {
      _currency = context.isChinese ? 'CNY' : 'GBP';
      _namesSeeded = true;
    }
    // Keep untouched defaults in the current language.
    if (_ledgerName.text.isEmpty || _isDefault(_ledgerName.text, 'ledger')) {
      _ledgerName.text = l10n.defaultLedgerName;
    }
    if (_accountName.text.isEmpty || _isDefault(_accountName.text, 'account')) {
      _accountName.text = l10n.defaultAccountName;
    }
  }

  bool _isDefault(String value, String which) => which == 'ledger'
      ? const <String>{'Everyday', '日常账本'}.contains(value)
      : const <String>{'Current account', '银行卡'}.contains(value);

  @override
  void dispose() {
    _pages.dispose();
    _ledgerName.dispose();
    _accountName.dispose();
    _opening.dispose();
    super.dispose();
  }

  void _go(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    _pages.animateToPage(
      step,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  /// Browser preview only: fill the app with fictional data in one tap.
  void _useSample() {
    final id = seedSampleData(
      ref.read(storeProvider),
      chinese: context.isChinese,
    );
    ref.read(settingsProvider.notifier).selectLedger(id);
  }

  @override
  void initState() {
    super.initState();
    if (kIsWeb && Uri.base.queryParameters['sample'] == '1') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _useSample();
      });
    }
  }

  void _finish() {
    final opening = parseMinor(_opening.text, _currency);
    if (opening == null || _ledgerName.text.trim().isEmpty) {
      showToast(context, context.l10n.invalidExpression);
      return;
    }
    try {
      final id = ref
          .read(storeProvider)
          .createLedger(
            name: _ledgerName.text,
            currency: _currency,
            extraCurrencies: _extra,
            chinese: context.isChinese,
            accountName: _accountName.text,
            accountType: _type,
            openingBalanceMinor: opening,
          );
      ref.read(settingsProvider.notifier).selectLedger(id);
    } on Object catch (error) {
      showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                  child: Row(
                    children: <Widget>[
                      for (var index = 0; index < 3; index++)
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            height: 4,
                            decoration: BoxDecoration(
                              color: index <= _step
                                  ? palette.gold
                                  : palette.hairline,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    physics: const NeverScrollableScrollPhysics(),
                    children: <Widget>[
                      _welcome(context),
                      _ledger(context),
                      _account(context),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepScaffold({
    required String title,
    String? body,
    required List<Widget> children,
    required Widget action,
    VoidCallback? onBack,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: ListView(
              children: <Widget>[
                Text(
                  title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (body != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    body,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Palette.of(context).muted,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                ...children,
              ],
            ),
          ),
          Row(
            children: <Widget>[
              if (onBack != null) ...<Widget>[
                IconButton.outlined(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(child: action),
            ],
          ),
        ],
      ),
    );
  }

  Widget _welcome(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Spacer(),
          Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: <Color>[
                  palette.gold,
                  palette.gold.withValues(alpha: 0.6),
                ],
              ),
            ),
            child: const Icon(
              Icons.auto_stories_rounded,
              size: 40,
              color: Color(0xFF1C1608),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            l10n.appName,
            style: theme.textTheme.labelLarge?.copyWith(
              color: palette.gold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.welcomeTitle,
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.welcomeBody,
            style: theme.textTheme.bodyLarge?.copyWith(color: palette.muted),
          ),
          const Spacer(),
          LanguageChips(
            keyPrefix: 'welcome-locale',
            selected: settings.locale,
            onSelected: ref.read(settingsProvider.notifier).setLocale,
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('onboarding-start'),
            onPressed: () => _go(1),
            child: Text(l10n.getStarted),
          ),
          if (kIsWeb) ...<Widget>[
            const SizedBox(height: 8),
            TextButton(onPressed: _useSample, child: Text(l10n.trySample)),
          ],
        ],
      ),
    );
  }

  Widget _ledger(BuildContext context) {
    final l10n = context.l10n;
    return _stepScaffold(
      title: l10n.setupLedgerTitle,
      body: l10n.baseCurrencyHint,
      onBack: () => _go(0),
      action: FilledButton(
        key: const Key('onboarding-next'),
        onPressed: () => _go(2),
        child: Text(l10n.next),
      ),
      children: <Widget>[
        TextField(
          key: const Key('onboarding-ledger-name'),
          controller: _ledgerName,
          decoration: InputDecoration(labelText: l10n.ledgerName),
        ),
        const SizedBox(height: 24),
        Text(l10n.baseCurrency, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final code in <String>{...MoneyFormat.common, _currency})
              ChoiceChip(
                key: Key('currency-$code'),
                showCheckmark: false,
                label: Text('$code ${MoneyFormat.symbol(code).trim()}'),
                selected: _currency == code,
                onSelected: (_) => setState(() {
                  _currency = code;
                  _extra = _extra.where((c) => c != code).toList();
                }),
              ),
            ActionChip(
              key: const Key('currency-more'),
              avatar: const Icon(Icons.search_rounded, size: 18),
              label: Text(l10n.moreCurrencies),
              onPressed: () async {
                final picked = await showSelectSheet<String>(
                  context,
                  title: l10n.baseCurrency,
                  searchable: true,
                  selected: _currency,
                  options: currencyOptions(context, MoneyFormat.all),
                );
                if (picked == null) return;
                setState(() {
                  _currency = picked.$1;
                  _extra = _extra.where((c) => c != _currency).toList();
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          l10n.otherCurrencies,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 4),
        Text(
          l10n.otherCurrenciesHint,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Palette.of(context).muted),
        ),
        const SizedBox(height: 10),
        ExtraCurrencyChips(
          base: _currency,
          selected: _extra,
          onChanged: (value) => setState(() => _extra = value),
        ),
      ],
    );
  }

  Widget _account(BuildContext context) {
    final l10n = context.l10n;
    return _stepScaffold(
      title: l10n.setupAccountTitle,
      body: l10n.setupAccountBody,
      onBack: () => _go(1),
      action: FilledButton(
        key: const Key('onboarding-finish'),
        onPressed: _finish,
        child: Text(l10n.finish),
      ),
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final type in const <AccountType>[
              AccountType.bank,
              AccountType.cash,
              AccountType.eWallet,
              AccountType.debit,
              AccountType.credit,
            ])
              ChoiceChip(
                avatar: Icon(accountIcon(type), size: 18),
                showCheckmark: false,
                label: Text(accountTypeLabel(l10n, type)),
                selected: _type == type,
                onSelected: (_) => setState(() => _type = type),
              ),
          ],
        ),
        const SizedBox(height: 20),
        TextField(
          key: const Key('onboarding-account-name'),
          controller: _accountName,
          decoration: InputDecoration(labelText: l10n.accountName),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('onboarding-opening'),
          controller: _opening,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.openingBalance,
            prefixText: MoneyFormat.symbol(_currency),
            hintText: '0',
          ),
        ),
      ],
    );
  }
}
