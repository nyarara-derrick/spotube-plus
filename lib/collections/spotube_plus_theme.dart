import 'package:shadcn_flutter/shadcn_flutter.dart';

enum InterfaceDensity {
  comfortable,
  compact,
}

class SpotubePlusDensityScope extends InheritedWidget {
  final InterfaceDensity density;

  const SpotubePlusDensityScope({
    super.key,
    required this.density,
    required super.child,
  });

  static InterfaceDensity of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<SpotubePlusDensityScope>()
            ?.density ??
        InterfaceDensity.comfortable;
  }

  static double cardScaleOf(BuildContext context) =>
      of(context) == InterfaceDensity.compact ? .9 : 1;

  static double spacingScaleOf(BuildContext context) =>
      of(context) == InterfaceDensity.compact ? .75 : 1;

  @override
  bool updateShouldNotify(SpotubePlusDensityScope oldWidget) =>
      density != oldWidget.density;
}

abstract final class SpotubePlusTheme {
  static const double cardRadius = 16;
  static const double mediaRadius = 12;
  static const double cardGap = 12;
  static const double tileGap = 8;
  static const double gridGap = 12;
  static const double pageGutter = 16;
  static const double sectionGap = 20;

  static const graphite = Color(0xFF090D0B);
  static const sidebar = Color(0xFF0D1310);
  static const lightSidebar = Color(0xFFFAFCFA);
  static const surface = Color(0xFF121A15);
  static const lightSurface = Color(0xFFFFFFFF);
  static const elevatedSurface = Color(0xFF17211B);
  static const border = Color(0xFF26362C);
  static const lightBorder = Color(0xFFD5E1D8);
  static const foreground = Color(0xFFEAF2EC);
  static const mutedForeground = Color(0xFF91A197);
  static const emeraldAccent = Color(0xFF20E38B);
  static const emeraldDeep = Color(0xFF0B9B5B);
  static const emeraldTint = Color(0xFF153323);
  static const emeraldLightTint = Color(0xFFDDF7E8);

  static Color accentFor(bool isDark) => isDark ? emeraldAccent : emeraldDeep;

  static Color selectedTintFor(bool isDark) =>
      isDark ? emeraldTint : emeraldLightTint;

  static Color sidebarFor(bool isDark) => isDark ? sidebar : lightSidebar;

  static Color surfaceFor(bool isDark) => isDark ? surface : lightSurface;

  static Color borderFor(bool isDark) => isDark ? border : lightBorder;

  static AbstractButtonStyle cardStyle(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ButtonVariance.card.copyWith(
      decoration: (context, states, value) {
        final decoration =
            ButtonVariance.card.decoration(context, states) as BoxDecoration;

        return decoration.copyWith(
          color: colorScheme.card,
          border: Border.all(color: colorScheme.border),
          borderRadius: BorderRadius.circular(cardRadius),
        );
      },
    );
  }

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [emeraldAccent, emeraldDeep],
  );

  static ColorScheme darkColorScheme(ColorScheme base) {
    return base.copyWith(
      background: () => graphite,
      foreground: () => foreground,
      card: () => surface,
      cardForeground: () => foreground,
      popover: () => elevatedSurface,
      popoverForeground: () => foreground,
      secondary: () => elevatedSurface,
      secondaryForeground: () => foreground,
      muted: () => elevatedSurface,
      mutedForeground: () => mutedForeground,
      accent: () => base.primary.withValues(alpha: .18),
      accentForeground: () => foreground,
      border: () => border,
      input: () => border,
      ring: () => base.primary,
    );
  }

  static ColorScheme lightColorScheme(ColorScheme base) {
    return base.copyWith(
      background: () => lightBackground,
      foreground: () => lightForeground,
      card: () => lightSurface,
      cardForeground: () => lightForeground,
      popover: () => lightSurface,
      popoverForeground: () => lightForeground,
      secondary: () => lightSecondary,
      secondaryForeground: () => lightForeground,
      muted: () => lightSecondary,
      mutedForeground: () => lightMutedForeground,
      accent: () => base.primary.withValues(alpha: .12),
      accentForeground: () => lightForeground,
      border: () => lightBorder,
      input: () => lightBorder,
      ring: () => base.primary,
    );
  }

  static const lightBackground = Color(0xFFF4F8F5);
  static const lightForeground = Color(0xFF17221B);
  static const lightSecondary = Color(0xFFE8F0EA);
  static const lightMutedForeground = Color(0xFF63746A);

  static ColorScheme emeraldColorScheme(ThemeMode mode) {
    final base = LegacyColorSchemes.green(mode);
    final scheme =
        mode == ThemeMode.dark ? darkColorScheme(base) : lightColorScheme(base);
    return scheme.copyWith(
      primary: () => emeraldAccent,
      primaryForeground: () => const Color(0xFF062415),
      ring: () => emeraldAccent,
    );
  }

  static ColorScheme colorSchemeFor(ColorScheme base, ThemeMode mode) =>
      mode == ThemeMode.dark ? darkColorScheme(base) : lightColorScheme(base);
}
