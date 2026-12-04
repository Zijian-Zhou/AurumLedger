import 'package:accounting_app/app/providers.dart';
import 'package:accounting_app/app/theme.dart';
import 'package:accounting_app/shared/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const appVersion = '0.6.1';

class MePage extends ConsumerWidget {
  const MePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = Palette.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final ledger = ref.watch(currentLedgerProvider);
    final ledgers = ref.watch(ledgersProvider);

    Widget section(String title, List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 22, 8, 8),
          child: Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(color: palette.muted),
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navMe)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(colors: palette.heroGradient),
              border: Border.all(color: palette.gold.withValues(alpha: 0.22)),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.gold,
                  ),
                  child: const Icon(
                    Icons.auto_stories_rounded,
                    color: Color(0xFF1C1608),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.appName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: const Color(0xFFF4EFE3),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${ledger?.name ?? ''} · ${ledger?.baseCurrency ?? ''}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0x9EF4EFE3),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          section(l10n.ledgers, <Widget>[
            ListTile(
              leading: const Icon(Icons.auto_stories_rounded),
              title: Text(l10n.ledgers),
              trailing: Text(
                '${ledgers.length}',
                style: TextStyle(color: palette.muted),
              ),
              onTap: () => context.push('/ledgers'),
            ),
            ListTile(
              key: const Key('open-categories'),
              leading: const Icon(Icons.category_rounded),
              title: Text(l10n.categories),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/categories'),
            ),
          ]),
          section(l10n.dataSection, <Widget>[
            ListTile(
              key: const Key('open-data'),
              leading: const Icon(Icons.import_export_rounded),
              title: Text(l10n.dataTitle),
              subtitle: Text(l10n.dataTitleBody),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/data'),
            ),
          ]),
          section(l10n.appearance, <Widget>[
            ListTile(
              leading: const Icon(Icons.palette_rounded),
              title: Text(l10n.theme),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final mode in AppThemeMode.values)
                      ChoiceChip(
                        key: Key('theme-${mode.name}'),
                        showCheckmark: false,
                        // Same metrics fix as LanguageChips: CJK fallback
                        // fonts otherwise clip inside list-tile subtitles.
                        labelPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        label: Text(
                          switch (mode) {
                            AppThemeMode.system => l10n.themeSystem,
                            AppThemeMode.light => l10n.themeLight,
                            AppThemeMode.dark => l10n.themeDark,
                            AppThemeMode.amoled => l10n.themeAmoled,
                          },
                          textHeightBehavior: const TextHeightBehavior(
                            applyHeightToFirstAscent: false,
                            applyHeightToLastDescent: false,
                          ),
                        ),
                        selected: settings.theme == mode,
                        onSelected: (_) => notifier.setTheme(mode),
                      ),
                  ],
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.translate_rounded),
              title: Text(l10n.language),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: LanguageChips(
                  selected: settings.locale,
                  onSelected: notifier.setLocale,
                ),
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.visibility_off_rounded),
              title: Text(l10n.hideAmounts),
              subtitle: Text(l10n.hideAmountsBody),
              value: settings.hideAmounts,
              onChanged: notifier.setHideAmounts,
            ),
          ]),
          section(l10n.security, <Widget>[
            ListTile(
              leading: Icon(
                kIsWeb ? Icons.public_rounded : Icons.lock_rounded,
                color: kIsWeb ? palette.expense : palette.income,
              ),
              title: Text(l10n.security),
              subtitle: Text(kIsWeb ? l10n.webPreviewNote : l10n.securityBody),
            ),
          ]),
          section(l10n.about, <Widget>[
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: Text(l10n.appName),
              trailing: Text(
                '${l10n.version} $appVersion',
                style: TextStyle(color: palette.muted),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
