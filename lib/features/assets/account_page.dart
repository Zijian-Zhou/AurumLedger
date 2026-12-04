import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/features/assets/account_editor.dart';
import 'package:accounting_app/features/transactions/entry_detail_sheet.dart';
import 'package:accounting_app/shared/category_style.dart';
import 'package:accounting_app/shared/money_format.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

enum _Action { edit, adjust, archive }

/// One account: balance, actions, and its entries across all time.
class AccountPage extends ConsumerWidget {
  const AccountPage({required this.accountId, super.key});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final account = ref
        .watch(allAccountsProvider)
        .where((a) => a.id == accountId)
        .firstOrNull;
    if (account == null) {
      return Scaffold(appBar: AppBar());
    }
    final entries = ref
        .watch(booksProvider)
        .listEntries(
          ledgerIds: ref.watch(ledgersProvider).map((l) => l.id).toList(),
          accountId: accountId,
          limit: 500,
        );
    final shown = account.type.isLiability
        ? -account.balanceMinor
        : account.balanceMinor;
    return Scaffold(
      appBar: AppBar(
        title: Text(account.name),
        actions: <Widget>[
          PopupMenuButton<_Action>(
            onSelected: (action) => switch (action) {
              _Action.edit => showAccountEditor(context, account: account),
              _Action.adjust => _adjust(context, ref, account),
              _Action.archive => _archive(context, ref, account),
            },
            itemBuilder: (context) => <PopupMenuEntry<_Action>>[
              PopupMenuItem(value: _Action.edit, child: Text(l10n.edit)),
              PopupMenuItem(
                value: _Action.adjust,
                child: Text(l10n.adjustBalance),
              ),
              PopupMenuItem(
                value: _Action.archive,
                child: Text(l10n.archiveAccount),
              ),
            ],
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: <Widget>[
                      CategoryAvatar(
                        icon: accountIcon(account.type),
                        color: account.type.isLiability
                            ? palette.expense
                            : palette.gold,
                        size: 52,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${accountTypeLabel(l10n, account.type)} · ${account.currency}',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: palette.muted,
                              ),
                            ),
                            Amount(
                              shown,
                              account.currency,
                              key: const Key('account-balance'),
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: l10n.adjustBalance,
                        onPressed: () => _adjust(context, ref, account),
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (entries.isEmpty)
            SliverToBoxAdapter(child: EmptyState(title: l10n.noEntriesTitle))
          else
            EntryGroupsSliver(
              entries: entries,
              currency: account.currency,
              onTap: (entry) => showEntryDetail(context, entry),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  Future<void> _adjust(
    BuildContext context,
    WidgetRef ref,
    AccountView account,
  ) async {
    final l10n = context.l10n;
    final current = account.type.isLiability
        ? -account.balanceMinor
        : account.balanceMinor;
    final controller = TextEditingController(
      text: MoneyFormat.plain(current, account.currency),
    );
    final result = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.adjustBalance),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.adjustBalanceHint),
            const SizedBox(height: 16),
            TextField(
              key: const Key('adjust-balance'),
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.newBalance,
                prefixText: MoneyFormat.symbol(account.currency),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              final value = parseMinor(controller.text, account.currency);
              if (value != null) Navigator.of(context).pop(value);
            },
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    // Not disposed here: the dialog's field may still be animating out.
    if (result == null || !context.mounted) return;
    try {
      ref
          .read(storeProvider)
          .reconcile(
            accountId: account.id,
            currency: account.currency,
            // Liabilities are displayed as negative amounts owed.
            balanceMinor: account.type.isLiability ? -result : result,
          );
      showToast(context, l10n.saved);
    } on Object catch (error) {
      showError(context, error);
    }
  }

  Future<void> _archive(
    BuildContext context,
    WidgetRef ref,
    AccountView account,
  ) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.archiveAccount),
        content: Text(l10n.archiveAccountBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    ref.read(storeProvider).archiveAccount(account.id);
    context.pop();
  }
}
