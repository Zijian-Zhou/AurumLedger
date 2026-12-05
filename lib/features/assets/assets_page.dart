import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/features/assets/account_editor.dart';
import 'package:accounting_app/shared/category_style.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class AssetsPage extends ConsumerWidget {
  const AssetsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final ledger = ref.watch(currentLedgerProvider)!;
    final accounts = ref.watch(accountsProvider);
    final base = ledger.baseCurrency;

    // Each currency is added up on its own across all accounts. Assets and
    // liabilities are the main currency's, exactly; every other currency is
    // converted once and listed with its value in brackets, so that
    // net worth = assets - liabilities + the bracketed values.
    final assetsBy = <String, int>{};
    final liabilitiesBy = <String, int>{};
    for (final account in accounts) {
      final into = account.type.isLiability ? liabilitiesBy : assetsBy;
      for (final MapEntry(key: code, value: balance)
          in account.balances.entries) {
        if (balance != 0) into[code] = (into[code] ?? 0) + balance;
      }
    }
    final netBy = <String, int>{
      for (final code in <String>{...assetsBy.keys, ...liabilitiesBy.keys})
        code: (assetsBy[code] ?? 0) - (liabilitiesBy[code] ?? 0),
    }..removeWhere((code, value) => value == 0 && code != base);
    var missingRate = false;
    // [minor] of [code] in the main currency; null while no rate is known.
    int? toBase(String code, int minor) {
      if (code == base || minor == 0) return minor;
      final value = ref
          .watch(approxTotalProvider(approxTotalKey(base, {code: minor})))
          .value;
      if (value == null) missingRate = true;
      return value;
    }

    final assets = assetsBy[base] ?? 0;
    final liabilities = liabilitiesBy[base] ?? 0;
    final others = <String>[
      for (final code in netBy.keys)
        if (code != base) code,
    ]..sort();
    final netInBase = <String, int?>{
      for (final code in others) code: toBase(code, netBy[code]!),
    };
    final net =
        assets -
        liabilities +
        netInBase.values.fold<int>(0, (total, v) => total + (v ?? 0));
    final netApprox = others.isNotEmpty && !missingRate;

    final groups = <(String, List<AccountView>)>[
      (l10n.assetsTotal, accounts.where((a) => !a.type.isLiability).toList()),
      (l10n.liabilities, accounts.where((a) => a.type.isLiability).toList()),
    ].where((group) => group.$2.isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navAssets),
        actions: <Widget>[
          IconButton(
            key: const Key('add-account'),
            tooltip: l10n.addAccount,
            onPressed: () => showAccountEditor(context),
            icon: const Icon(Icons.add_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: palette.heroGradient,
              ),
              border: Border.all(color: palette.gold.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.netWorth,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: palette.gold,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (netApprox)
                        Text(
                          '≈ ',
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: const Color(0x9EF4EFE3),
                          ),
                        ),
                      Amount(
                        net,
                        base,
                        key: const Key('net-worth'),
                        color: const Color(0xFFF4EFE3),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    _HeroFigure(
                      label: l10n.assetsTotal,
                      minor: assets,
                      currency: base,
                      amountKey: const Key('hero-assets'),
                    ),
                    _HeroFigure(
                      label: l10n.liabilities,
                      minor: liabilities,
                      currency: base,
                    ),
                  ],
                ),
                if (missingRate) ...<Widget>[
                  const SizedBox(height: 6),
                  InkWell(
                    key: const Key('net-worth-retry'),
                    onTap: () => ref.invalidate(approxTotalProvider),
                    child: Text(
                      l10n.netWorthRateMissing,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: palette.gold,
                      ),
                    ),
                  ),
                ],
                if (others.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    l10n.otherCurrencies,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0x9EF4EFE3),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 14,
                    runSpacing: 2,
                    children: <Widget>[
                      for (final code in others)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Amount(
                              netBy[code]!,
                              code,
                              key: Key('net-by-$code'),
                              color: const Color(0xFFF4EFE3),
                              style: theme.textTheme.bodyMedium,
                            ),
                            if (netInBase[code] != null) ...<Widget>[
                              Text(
                                ' (≈ ',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: const Color(0x9EF4EFE3),
                                ),
                              ),
                              Amount(
                                netInBase[code]!,
                                base,
                                key: Key('net-by-$code-in-base'),
                                color: const Color(0x9EF4EFE3),
                                style: theme.textTheme.bodySmall,
                              ),
                              Text(
                                ')',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: const Color(0x9EF4EFE3),
                                ),
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (accounts.isEmpty)
            EmptyState(
              title: l10n.noAccounts,
              icon: Icons.account_balance_wallet_rounded,
            ),
          for (final (title, items) in groups) ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
              child: Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: <Widget>[
                  for (final account in items)
                    ListTile(
                      key: Key('account-${account.name}'),
                      minVerticalPadding: 14,
                      leading: CategoryAvatar(
                        icon: accountIcon(account.type),
                        color: account.type.isLiability
                            ? palette.expense
                            : palette.gold,
                      ),
                      title: Text(account.name),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${accountTypeLabel(l10n, account.type)} · ${account.currencies.join(' · ')}',
                            style: TextStyle(color: palette.muted),
                          ),
                          if (account.balances.length > 1)
                            AccountCurrencyBalances(account),
                        ],
                      ),
                      trailing: AccountBalance(
                        account,
                        breakdown: false,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () => context.push('/account/${account.id}'),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
            onPressed: () => showAccountEditor(context),
            icon: const Icon(Icons.add_rounded),
            label: Text(l10n.addAccount),
          ),
        ],
      ),
    );
  }
}

class _HeroFigure extends StatelessWidget {
  const _HeroFigure({
    required this.label,
    required this.minor,
    required this.currency,
    this.amountKey,
  });

  final Key? amountKey;

  final String label;
  final int minor;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: const Color(0x9EF4EFE3),
            ),
          ),
          Amount(
            minor,
            currency,
            key: amountKey,
            color: const Color(0xFFF4EFE3),
            style: theme.textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}
