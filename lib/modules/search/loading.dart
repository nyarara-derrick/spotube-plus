import 'package:flutter_undraw/flutter_undraw.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:shadcn_flutter/shadcn_flutter_extension.dart';
import 'package:spotube/collections/spotube_plus_theme.dart';
import 'package:spotube/extensions/constrains.dart';
import 'package:spotube/extensions/context.dart';
import 'package:spotube/pages/search/search.dart';

class SearchPlaceholder extends HookConsumerWidget {
  final AsyncValue snapshot;
  final Widget child;
  const SearchPlaceholder({
    super.key,
    required this.child,
    required this.snapshot,
  });

  @override
  Widget build(BuildContext context, ref) {
    final theme = context.theme;
    final mediaQuery = MediaQuery.sizeOf(context);
    final densityScale = SpotubePlusDensityScope.cardScaleOf(context);
    final spacingScale = SpotubePlusDensityScope.spacingScaleOf(context);

    final searchTerm = ref.watch(searchTermStateProvider);

    return switch ((searchTerm.isEmpty, snapshot.isLoading)) {
      (true, false) => Column(
          children: [
            SizedBox(
              height: mediaQuery.height * 0.2,
            ),
            Undraw(
              illustration: UndrawIllustration.explore,
              color: theme.colorScheme.primary,
              height: 200 * theme.scaling * densityScale,
            ),
            SizedBox(height: SpotubePlusTheme.sectionGap * spacingScale),
            Text(context.l10n.search_to_get_results).large(),
          ],
        ),
      (false, true) => Container(
          constraints: BoxConstraints(
            maxWidth:
                mediaQuery.lgAndUp ? mediaQuery.width * 0.5 : mediaQuery.width,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: SpotubePlusTheme.pageGutter * spacingScale,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                context.l10n.crunching_results,
                style: TextStyle(
                  fontSize: 20 * densityScale,
                  fontWeight: FontWeight.w900,
                  color: theme.colorScheme.foreground.withValues(alpha: 0.7),
                ),
              ),
              SizedBox(height: SpotubePlusTheme.sectionGap * spacingScale),
              const LinearProgressIndicator(),
            ],
          ),
        ),
      _ => child,
    };
  }
}
