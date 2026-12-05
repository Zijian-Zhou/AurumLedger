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

    // Balances per currency; the headline figures convert every currency
    // into the ledger's main currency at the latest known rates.
    final assetsBy = <String, int>{};
    final liabilitiesBy = <String, int>{};
    final otherCurrencies = <String, int>{};
    for (final account in accounts) {
      for (final MapEntry(key: code, value: balance)
          in account.balances.entries) {
        if (balance == 0) continue;
        final into = account.type.isLiability ? liabilitiesBy : assetsBy;
        into[code] = (into[code] ?? 0) + balance;
        if (code != base) {
          otherCurrencies[code] =
              (otherCurrencies[code] ?? 0) +
              (account.type.isLiability ? -balance : balance);
        }
      }
    }
    final netBy = <String, int>{
      for (final code in <String>{...assetsBy.keys, ...liabilitiesBy.keys})
        code: (assetsBy[code] ?? 0) - (liabilitiesBy[code] ?? 0),
    };
    // Exact when only the main currency is involved; otherwise converted, or
    // null while a rate is unknown (then only the main currency is shown).
    (int, bool) total(Map<String, int> byCurrency) {
      final exact = byCurrency[base] ?? 0;
      if (byCurrency.keys.every((code) => code == base)) return (exact, false);
      final approx = ref.watch(
        approxTotalProvider(approxTotalKey(base, byCurrency)),
      );
      return switch (approx) {
        AsyncData(:final value?) => (value, true),
        _ => (exact, false),
      };
    }

    final (net, netApprox) = total(netBy);
    final (assets, _) = total(assetsBy);
    final (liabilities, _) = total(liabilitiesBy);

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
                    ),
                    _HeroFigure(
                      label: l10n.liabilities,
                      minor: liabilities,
                      currency: base,
                    ),
                  ],
                ),
                if (otherCurrencies.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    l10n.otherCurrencies,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0x9EF4EFE3),
                    ),
                  ),
                  Wrap(
                    spacing: 12,
                    children: <Widget>[
                      for (final entry in otherCurrencies.entries)
                        Amount(
                          entry.value,
                          entry.key,
                          color: const Color(0xFFF4EFE3),
                          style: theme.textTheme.bodyMedium,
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
  });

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
            color: const Color(0xFFF4EFE3),
            style: theme.textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}
