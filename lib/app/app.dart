import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/router.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class AurumApp extends ConsumerStatefulWidget {
  const AurumApp({super.key});

  @override
  ConsumerState<AurumApp> createState() => _AurumAppState();
}

class _AurumAppState extends ConsumerState<AurumApp>
    with WidgetsBindingObserver {
  final _ledgerSignal = ValueNotifier<int>(0);
  late final GoRouter _router = buildRouter(
    hasLedger: () => ref.read(ledgersProvider).isNotEmpty,
    refresh: _ledgerSignal,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settleFx();
  }

  /// Converts pending foreign-currency entries whenever the app starts or
  /// returns to the foreground (rates may be reachable again).
  void _settleFx() {
    Future<void>.microtask(() async {
      if (!mounted) return;
      try {
        await ref.read(fxServiceProvider).settle();
      } on Object {
        // Retried on the next start or resume.
      }
    });
  }

  bool? _categoriesChinese;

  /// Default category names follow the display language (also when it
  /// follows the system language).
  void _localizeCategories(Locale locale) {
    final chinese = locale.languageCode == 'zh';
    if (_categoriesChinese == chinese) return;
    _categoriesChinese = chinese;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(storeProvider).localizeDefaultCategories(chinese: chinese);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _settleFx();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    _ledgerSignal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Re-evaluate the onboarding redirect when ledgers appear or vanish.
    ref.listen(
      ledgersProvider.select((ledgers) => ledgers.isEmpty),
      (_, _) => _ledgerSignal.value++,
    );
    final settings = ref.watch(settingsProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(amoled: settings.theme == AppThemeMode.amoled),
      themeMode: switch (settings.theme) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark || AppThemeMode.amoled => ThemeMode.dark,
      },
      locale: settings.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      routerConfig: _router,
      builder: (context, child) {
        _localizeCategories(Localizations.localeOf(context));
        return child ?? const SizedBox.shrink();
      },
    );
  }
}
