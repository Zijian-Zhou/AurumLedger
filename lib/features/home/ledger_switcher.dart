import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Title-bar ledger chip; opens a sheet to switch or manage ledgers.
class LedgerSwitcher extends ConsumerWidget {
  const LedgerSwitcher({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(currentLedgerProvider);
    final palette = Palette.of(context);
    return InkWell(
      key: const Key('ledger-switcher'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => _open(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.auto_stories_rounded, color: palette.gold, size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                ledger?.name ?? '',
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.expand_more_rounded, size: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext pageContext, WidgetRef ref) {
    return showModalBottomSheet<void>(
      useRootNavigator: true,
      context: pageContext,
      builder: (sheetContext) => Consumer(
        builder: (context, ref, _) {
          final ledgers = ref.watch(ledgersProvider);
          final current = ref.watch(currentLedgerProvider);
          final palette = Palette.of(context);
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      context.l10n.switchLedger,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                for (final ledger in ledgers)
                  ListTile(
                    leading: const Icon(Icons.auto_stories_rounded),
                    title: Text(ledger.name),
                    subtitle: Text(ledger.baseCurrency),
                    trailing: ledger.id == current?.id
                        ? Icon(Icons.check_rounded, color: palette.gold)
                        : null,
                    onTap: () {
                      ref
                          .read(settingsProvider.notifier)
                          .selectLedger(ledger.id);
                      Navigator.of(context).pop();
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.tune_rounded),
                  title: Text(context.l10n.ledgers),
                  onTap: () {
                    Navigator.of(context).pop();
                    pageContext.push('/ledgers');
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
  }
}
