import 'package:auto_route/auto_route.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import 'package:spotube/collections/side_bar_tiles.dart';
import 'package:spotube/collections/spotube_icons.dart';
import 'package:spotube/collections/spotube_plus_theme.dart';
import 'package:spotube/models/database/database.dart';
import 'package:spotube/extensions/constrains.dart';
import 'package:spotube/extensions/context.dart';
import 'package:spotube/modules/root/sidebar/sidebar_footer.dart';

import 'package:spotube/provider/user_preferences/user_preferences_provider.dart';

class Sidebar extends HookConsumerWidget {
  final Widget child;

  const Sidebar({
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mediaQuery = MediaQuery.sizeOf(context);
    final isDark = Theme.of(context).colorScheme.brightness == Brightness.dark;
    final accent = SpotubePlusTheme.accentFor(isDark);

    final layoutMode =
        ref.watch(userPreferencesProvider.select((s) => s.layoutMode));

    final sidebarTileList = useMemoized(
      () => getSidebarTileList(context.l10n),
      [context.l10n],
    );

    final sidebarLibraryTileList = useMemoized(
      () => getSidebarLibraryTileList(context.l10n),
      [context.l10n],
    );

    final tileList = [...sidebarTileList, ...sidebarLibraryTileList];

    final router = context.watchRouter;

    final selectedIndex = tileList.indexWhere(
      (e) => router.currentPath.startsWith(e.pathPrefix),
    );

    if (layoutMode == LayoutMode.compact ||
        (mediaQuery.smAndDown && layoutMode == LayoutMode.adaptive)) {
      return child;
    }

    NavigationButton buildNavigationButton(SideBarTiles tile) {
      final selected = router.currentPath.startsWith(tile.pathPrefix);

      return NavigationButton(
        style: selected ? const ButtonStyle.secondary() : null,
        label: mediaQuery.lgAndUp
            ? Text(
                tile.title,
                style: TextStyle(
                  color: selected ? accent : null,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              )
            : null,
        child: Tooltip(
          tooltip: TooltipContainer(child: Text(tile.title)).call,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: selected
                  ? SpotubePlusTheme.selectedTintFor(isDark)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(
              tile.icon,
              color: selected ? accent : null,
            ),
          ),
        ),
        onPressed: () => context.navigateTo(tile.route),
      );
    }

    final navigationButtons = [
      for (final tile in sidebarTileList) buildNavigationButton(tile),
      const NavigationDivider(),
      if (mediaQuery.lgAndUp)
        NavigationLabel(child: Text(context.l10n.library)),
      for (final tile in sidebarLibraryTileList) buildNavigationButton(tile),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: mediaQuery.lgAndUp ? 264 : 88,
          margin: const EdgeInsets.fromLTRB(14, 14, 0, 14),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: SpotubePlusTheme.sidebarFor(isDark),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: SpotubePlusTheme.borderFor(isDark)),
            boxShadow: [
              BoxShadow(
                color: SpotubePlusTheme.emeraldAccent.withValues(alpha: .035),
                blurRadius: 28,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Column(
            children: [
              _BrandHeader(expanded: mediaQuery.lgAndUp),
              const Gap(20),
              Expanded(
                child: mediaQuery.lgAndUp
                    ? NavigationSidebar(
                        backgroundColor: Colors.transparent,
                        index: selectedIndex,
                        onSelected: (index) {
                          final tile = tileList[index];
                          context.navigateTo(tile.route);
                        },
                        children: navigationButtons,
                      )
                    : NavigationRail(
                        alignment: NavigationRailAlignment.start,
                        index: selectedIndex,
                        onSelected: (index) {
                          final tile = tileList[index];
                          context.navigateTo(tile.route);
                        },
                        children: navigationButtons,
                      ),
              ),
              const Divider(),
              const SidebarFooter(),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

class _BrandHeader extends StatelessWidget {
  final bool expanded;

  const _BrandHeader({required this.expanded});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 0),
      decoration: BoxDecoration(
        gradient: SpotubePlusTheme.brandGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: SpotubePlusTheme.emeraldAccent.withValues(alpha: .16),
            blurRadius: 20,
            spreadRadius: -4,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment:
            expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: SpotubePlusTheme.graphite.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: const Icon(
              SpotubeIcons.music,
              color: SpotubePlusTheme.graphite,
              size: 20,
            ),
          ),
          if (expanded) ...[
            const Gap(10),
            const Text(
              "Spotube Plus",
              style: TextStyle(
                color: SpotubePlusTheme.graphite,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -.3,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
