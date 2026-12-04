import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// Five destinations; on Home a prominent + floats above (never covering)
/// the navigation bar. Wide layouts switch to a navigation rail.
class AppShell extends StatelessWidget {
  const AppShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  void _select(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final items = <(IconData, IconData, String)>[
      (Icons.home_outlined, Icons.home_rounded, l10n.navHome),
      (
        Icons.calendar_month_outlined,
        Icons.calendar_month_rounded,
        l10n.navCalendar,
      ),
      (Icons.donut_large_outlined, Icons.donut_large_rounded, l10n.navStats),
      (
        Icons.account_balance_wallet_outlined,
        Icons.account_balance_wallet_rounded,
        l10n.navAssets,
      ),
      (Icons.person_outline_rounded, Icons.person_rounded, l10n.navMe),
    ];
    final add = FloatingActionButton(
      key: const Key('quick-entry-button'),
      tooltip: l10n.addEntry,
      backgroundColor: palette.gold,
      foregroundColor: Theme.of(context).colorScheme.onPrimary,
      elevation: 4,
      shape: const CircleBorder(),
      onPressed: () {
        HapticFeedback.lightImpact();
        context.push('/entry');
      },
      child: const Icon(Icons.add_rounded, size: 32),
    );

    // Quick entry lives on Home only; other tabs keep their own actions.
    final onHome = shell.currentIndex == 0;
    final wide = MediaQuery.sizeOf(context).width >= 840;
    if (wide) {
      return Scaffold(
        body: Row(
          children: <Widget>[
            NavigationRail(
              backgroundColor: palette.card,
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _select,
              labelType: NavigationRailLabelType.all,
              indicatorColor: palette.goldSoft,
              selectedIconTheme: IconThemeData(color: palette.gold),
              leading: onHome
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: add,
                    )
                  : null,
              destinations: <NavigationRailDestination>[
                for (final (icon, selected, label) in items)
                  NavigationRailDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(selected),
                    label: Text(label),
                  ),
              ],
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: shell,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      body: shell,
      floatingActionButton: onHome ? add : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _select,
        destinations: <NavigationDestination>[
          for (final (icon, selected, label) in items)
            NavigationDestination(
              icon: Icon(icon),
              selectedIcon: Icon(selected),
              label: label,
            ),
        ],
      ),
    );
  }
}
