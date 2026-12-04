import 'package:accounting_app/app/shell.dart';
import 'package:accounting_app/core/domain/bookkeeping_models.dart';
import 'package:accounting_app/data/exchange/entry_import.dart';
import 'package:accounting_app/features/assets/account_page.dart';
import 'package:accounting_app/features/assets/assets_page.dart';
import 'package:accounting_app/features/calendar/calendar_page.dart';
import 'package:accounting_app/features/data/data_page.dart';
import 'package:accounting_app/features/data/import_page.dart';
import 'package:accounting_app/features/entry/entry_page.dart';
import 'package:accounting_app/features/home/home_page.dart';
import 'package:accounting_app/features/me/categories_page.dart';
import 'package:accounting_app/features/me/ledgers_page.dart';
import 'package:accounting_app/features/me/me_page.dart';
import 'package:accounting_app/features/onboarding/onboarding_page.dart';
import 'package:accounting_app/features/stats/stats_page.dart';
import 'package:accounting_app/features/transactions/transactions_page.dart';
import 'package:accounting_app/shared/dates.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Builds the router. [hasLedger] is consulted on every navigation and
/// whenever [refresh] fires, sending first-run users to onboarding.
GoRouter buildRouter({
  required bool Function() hasLedger,
  required Listenable refresh,
}) {
  final root = GlobalKey<NavigatorState>();
  return GoRouter(
    navigatorKey: root,
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final onboarding = state.matchedLocation == '/welcome';
      if (!hasLedger()) return onboarding ? null : '/welcome';
      return onboarding ? '/home' : null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const OnboardingPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: <StatefulShellBranch>[
          _branch('/home', const HomePage()),
          _branch('/calendar', const CalendarPage()),
          _branch('/stats', const StatsPage()),
          _branch('/assets', const AssetsPage()),
          _branch('/me', const MePage()),
        ],
      ),
      GoRoute(
        path: '/entry',
        parentNavigatorKey: root,
        pageBuilder: (context, state) {
          final date = state.uri.queryParameters['date'];
          return _slideUp(
            state,
            EntryPage(
              entryId: state.uri.queryParameters['id'],
              initialDate: date == null ? null : Dates.parse(date),
            ),
          );
        },
      ),
      GoRoute(
        path: '/transactions',
        parentNavigatorKey: root,
        builder: (context, state) {
          final params = state.uri.queryParameters;
          final month = params['month'];
          final from = params['from'];
          final to = params['to'];
          return TransactionsPage(
            month: month == null ? null : Dates.parse(month),
            range: from == null || to == null
                ? null
                : DateRange(Dates.parse(from), Dates.parse(to)),
            categoryId: params['category'],
            accountId: params['account'],
            title: params['title'],
          );
        },
      ),
      GoRoute(
        path: '/data',
        parentNavigatorKey: root,
        builder: (context, state) {
          final from = state.uri.queryParameters['from'];
          final to = state.uri.queryParameters['to'];
          return DataPage(
            initialRange: from == null || to == null
                ? null
                : DateRange(Dates.parse(from), Dates.parse(to)),
          );
        },
      ),
      GoRoute(
        path: '/import',
        parentNavigatorKey: root,
        redirect: (context, state) =>
            state.extra is ImportSource ? null : '/data',
        builder: (context, state) =>
            ImportPage(source: state.extra! as ImportSource),
      ),
      GoRoute(
        path: '/account/:id',
        parentNavigatorKey: root,
        builder: (context, state) =>
            AccountPage(accountId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/categories',
        parentNavigatorKey: root,
        builder: (context, state) => CategoriesPage(
          initialKind: state.uri.queryParameters['kind'] == 'income'
              ? EventKind.income
              : EventKind.expense,
        ),
      ),
      GoRoute(
        path: '/ledgers',
        parentNavigatorKey: root,
        builder: (context, state) => const LedgersPage(),
      ),
    ],
  );
}

StatefulShellBranch _branch(String path, Widget page) => StatefulShellBranch(
  routes: <RouteBase>[GoRoute(path: path, builder: (context, state) => page)],
);

CustomTransitionPage<void> _slideUp(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, secondary, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}
