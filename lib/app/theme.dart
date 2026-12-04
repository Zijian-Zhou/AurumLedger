import 'package:flutter/material.dart';

/// Semantic colors beyond Material's scheme. Money semantics (income/expense)
/// are deliberately separate from the gold brand accent.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.gold,
    required this.goldSoft,
    required this.income,
    required this.expense,
    required this.transfer,
    required this.card,
    required this.cardHigh,
    required this.hairline,
    required this.muted,
    required this.heroGradient,
  });

  final Color gold;
  final Color goldSoft;
  final Color income;
  final Color expense;
  final Color transfer;
  final Color card;
  final Color cardHigh;
  final Color hairline;
  final Color muted;
  final List<Color> heroGradient;

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>()!;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) => t < 0.5 ? this : (other ?? this);
}

abstract final class AppTheme {
  static const _gold = Color(0xFFD6AE5D);

  static ThemeData dark({bool amoled = false}) {
    final background = amoled ? Colors.black : const Color(0xFF0E0F11);
    final palette = Palette(
      gold: _gold,
      goldSoft: _gold.withValues(alpha: 0.16),
      income: const Color(0xFF5BC79A),
      expense: const Color(0xFFEF8A7E),
      transfer: const Color(0xFF8DB0E8),
      card: amoled ? const Color(0xFF0C0C0D) : const Color(0xFF17191C),
      cardHigh: amoled ? const Color(0xFF161618) : const Color(0xFF202327),
      hairline: amoled ? const Color(0xFF1E1F22) : const Color(0xFF2A2D32),
      muted: const Color(0xFF9497A0),
      heroGradient: amoled
          ? const <Color>[Color(0xFF15130E), Color(0xFF0A0A0A)]
          : const <Color>[Color(0xFF2A251A), Color(0xFF17181B)],
    );
    return _build(
      brightness: Brightness.dark,
      background: background,
      onBackground: const Color(0xFFF2EFE8),
      palette: palette,
    );
  }

  static ThemeData light() {
    const palette = Palette(
      gold: Color(0xFF9C7526),
      goldSoft: Color(0x1F9C7526),
      income: Color(0xFF1F8A5B),
      expense: Color(0xFFC8473B),
      transfer: Color(0xFF3F6DB8),
      card: Colors.white,
      cardHigh: Color(0xFFF1EEE7),
      hairline: Color(0xFFE6E1D6),
      muted: Color(0xFF6E6A62),
      heroGradient: <Color>[Color(0xFF2B2619), Color(0xFF1A1A1C)],
    );
    return _build(
      brightness: Brightness.light,
      background: const Color(0xFFF6F4EF),
      onBackground: const Color(0xFF1B1A17),
      palette: palette,
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color onBackground,
    required Palette palette,
  }) {
    final scheme =
        ColorScheme.fromSeed(seedColor: _gold, brightness: brightness).copyWith(
          primary: palette.gold,
          onPrimary: brightness == Brightness.dark
              ? const Color(0xFF1C1608)
              : Colors.white,
          surface: background,
          onSurface: onBackground,
          surfaceContainerLowest: background,
          surfaceContainerLow: palette.card,
          surfaceContainer: palette.card,
          surfaceContainerHigh: palette.cardHigh,
          surfaceContainerHighest: palette.cardHigh,
          outline: palette.muted,
          outlineVariant: palette.hairline,
          error: palette.expense,
        );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      extensions: <ThemeExtension<dynamic>>[palette],
      splashFactory: InkSparkle.splashFactory,
    );
    final text = base.textTheme.apply(
      bodyColor: onBackground,
      displayColor: onBackground,
    );
    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        color: palette.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dividerTheme: DividerThemeData(color: palette.hairline, space: 1),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.cardHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.gold, width: 1.4),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.cardHigh,
        selectedColor: palette.goldSoft,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: text.labelLarge,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? palette.goldSoft
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? palette.gold
                : onBackground,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: palette.hairline)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: palette.goldSoft,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelSmall?.copyWith(
            color: states.contains(WidgetState.selected)
                ? palette.gold
                : palette.muted,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? palette.gold
                : palette.muted,
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: palette.muted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// Tabular figures keep amounts aligned in lists and while typing.
const tabularFigures = <FontFeature>[FontFeature.tabularFigures()];
