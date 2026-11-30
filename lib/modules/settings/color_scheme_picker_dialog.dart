import 'package:collection/collection.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:shadcn_flutter/shadcn_flutter_extension.dart';
import 'package:spotube/collections/spotube_plus_theme.dart';
import 'package:spotube/extensions/context.dart';

import 'package:spotube/provider/user_preferences/user_preferences_provider.dart';

class SpotubeColor extends Color {
  final String name;

  const SpotubeColor(super.color, {required this.name});

  const SpotubeColor.from(super.value, {required this.name});

  factory SpotubeColor.fromString(String string) {
    final slices = string.split(":");
    return SpotubeColor(int.parse(slices.last), name: slices.first);
  }

  @override
  String toString() {
    return "$name:${toARGB32()}";
  }
}

final List<SpotubeColor> colorsMap = [
  SpotubeColor(Colors.slate.toARGB32(), name: "slate"),
  SpotubeColor(Colors.gray.toARGB32(), name: "gray"),
  SpotubeColor(Colors.zinc.toARGB32(), name: "zinc"),
  SpotubeColor(Colors.neutral.toARGB32(), name: "neutral"),
  SpotubeColor(Colors.stone.toARGB32(), name: "stone"),
  SpotubeColor(Colors.red.toARGB32(), name: "red"),
  SpotubeColor(Colors.orange.toARGB32(), name: "orange"),
  SpotubeColor(Colors.yellow.toARGB32(), name: "yellow"),
  SpotubeColor(Colors.green.toARGB32(), name: "green"),
  SpotubeColor(Colors.blue.toARGB32(), name: "blue"),
  SpotubeColor(Colors.violet.toARGB32(), name: "violet"),
  SpotubeColor(Colors.rose.toARGB32(), name: "rose"),
  SpotubeColor(SpotubePlusTheme.emeraldAccent.toARGB32(), name: "emerald"),
];

final colorSchemeMap = {
  "slate": LegacyColorSchemes.slate,
  "gray": LegacyColorSchemes.gray,
  "zinc": LegacyColorSchemes.zinc,
  "neutral": LegacyColorSchemes.neutral,
  "stone": LegacyColorSchemes.stone,
  "red": LegacyColorSchemes.red,
  "orange": LegacyColorSchemes.orange,
  "yellow": LegacyColorSchemes.yellow,
  "green": LegacyColorSchemes.green,
  "blue": LegacyColorSchemes.blue,
  "violet": LegacyColorSchemes.violet,
  "rose": LegacyColorSchemes.rose,
  "emerald": SpotubePlusTheme.emeraldColorScheme,
};

class ColorSchemePickerDialog extends HookConsumerWidget {
  const ColorSchemePickerDialog({super.key});

  @override
  Widget build(BuildContext context, ref) {
    final preferences = ref.watch(userPreferencesProvider);
    final preferencesNotifier = ref.watch(userPreferencesProvider.notifier);

    final scheme = preferences.accentColorScheme;
    final active = useState(
      colorsMap.firstWhereOrNull(
            (element) =>
                scheme.name.toLowerCase() == element.name.toLowerCase(),
          ) ??
          scheme,
    );
    final isDark = Theme.of(context).colorScheme.brightness == Brightness.dark;
    final previewBase = colorSchemeMap[active.value.name.toLowerCase()]
            ?.call(isDark ? ThemeMode.dark : ThemeMode.light) ??
        (isDark
            ? LegacyColorSchemes.darkSlate()
            : LegacyColorSchemes.lightSlate());
    final previewScheme = SpotubePlusTheme.colorSchemeFor(
      previewBase,
      isDark ? ThemeMode.dark : ThemeMode.light,
    );

    return AlertDialog(
      title: Text(
        context.l10n.pick_color_scheme,
        style: TextStyle(color: context.theme.colorScheme.foreground),
      ).large(),
      actions: [
        Button.outline(
          child: Text(context.l10n.cancel),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        Button.primary(
          onPressed: () async {
            await preferencesNotifier.setAccentColorScheme(active.value);
            if (!context.mounted) return;
            Navigator.pop(context);
          },
          child: Text(context.l10n.save),
        ),
      ],
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: colorsMap
                  .map(
                    (color) => ColorChip(
                      name: color.name,
                      color: color,
                      isActive: color.name.toLowerCase() ==
                          active.value.name.toLowerCase(),
                      onPressed: () => active.value = color,
                    ),
                  )
                  .toList(),
            ),
            const Gap(20),
            _AccentPreview(
              color: active.value,
              scheme: previewScheme,
            ),
          ],
        ),
      ),
    );
  }
}

class _AccentPreview extends StatelessWidget {
  final SpotubeColor color;
  final ColorScheme scheme;

  const _AccentPreview({required this.color, required this.scheme});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.background,
        border: Border.all(color: scheme.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  color.name,
                  style: TextStyle(
                    color: scheme.foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  context.l10n.accent_color,
                  style: TextStyle(color: scheme.mutedForeground),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              context.l10n.play,
              style: TextStyle(color: scheme.primaryForeground),
            ),
          ),
        ],
      ),
    );
  }
}

class ColorChip extends StatelessWidget {
  final String name;
  final Color color;
  final bool isActive;
  final VoidCallback onPressed;
  const ColorChip({
    super.key,
    required this.name,
    required this.color,
    required this.isActive,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Chip(
      leading: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      onPressed: onPressed,
      style: isActive ? ButtonVariance.primary : ButtonVariance.outline,
      child: Text(name),
    );
  }
}
