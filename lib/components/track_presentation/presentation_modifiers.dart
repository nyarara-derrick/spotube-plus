import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:shadcn_flutter/shadcn_flutter_extension.dart';
import 'package:spotube/collections/spotube_icons.dart';
import 'package:spotube/collections/spotube_plus_theme.dart';
import 'package:spotube/components/track_presentation/sort_tracks_dropdown.dart';
import 'package:spotube/components/track_presentation/presentation_actions.dart';
import 'package:spotube/components/track_presentation/presentation_props.dart';
import 'package:spotube/components/track_presentation/presentation_state.dart';
import 'package:spotube/extensions/constrains.dart';
import 'package:spotube/extensions/context.dart';
import 'package:spotube/hooks/controllers/use_shadcn_text_editing_controller.dart';

class TrackPresentationModifiersSection extends HookConsumerWidget {
  final FocusNode? focusNode;
  const TrackPresentationModifiersSection({
    super.key,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context, ref) {
    final options = TrackPresentationOptions.of(context);
    final state = ref.watch(presentationStateProvider(options.collection));
    final notifier = ref.watch(
      presentationStateProvider(options.collection).notifier,
    );

    final controller = useShadcnTextEditingController();
    final scale = context.theme.scaling;
    final densityScale = SpotubePlusDensityScope.cardScaleOf(context);
    final spacingScale = SpotubePlusDensityScope.spacingScaleOf(context);

    return LayoutBuilder(builder: (context, constrains) {
      final horizontalPadding =
          (constrains.mdAndUp ? 16.0 : 8.0) * scale * spacingScale;
      final toolbarWidth =
          (constrains.maxWidth - horizontalPadding * 2).clamp(1.0, 100000.0);
      final searchWidth = (toolbarWidth -
              (constrains.mdAndUp ? 120.0 : 96.0) * scale * spacingScale)
          .clamp(120.0, 320.0 * scale * densityScale);

      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: SpotubePlusTheme.tileGap * scale * spacingScale,
          runSpacing: SpotubePlusTheme.tileGap * scale * spacingScale,
          children: [
            Checkbox(
              state: state.selectedTracks.length == options.tracks.length
                  ? CheckboxState.checked
                  : CheckboxState.unchecked,
              onChanged: (value) {
                if (value == CheckboxState.checked) {
                  notifier.selectAllTracks();
                } else {
                  notifier.deselectAllTracks();
                }
              },
            ),
            SizedBox(
              width: searchWidth.toDouble(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: 38 * scale,
                ),
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  placeholder: Text(context.l10n.search_tracks),
                  onChanged: (value) {
                    if (value.isEmpty) {
                      notifier.clearFilter();
                    } else {
                      notifier.filterTracks(value);
                    }
                  },
                  features: [
                    InputFeature.leading(
                      Icon(
                        SpotubeIcons.search,
                        color: context.theme.colorScheme.mutedForeground,
                      ),
                    ),
                    InputFeature.trailing(
                      ListenableBuilder(
                        listenable: controller,
                        builder: (context, _) {
                          return AnimatedCrossFade(
                            duration: const Duration(milliseconds: 300),
                            crossFadeState: controller.text.isEmpty
                                ? CrossFadeState.showFirst
                                : CrossFadeState.showSecond,
                            firstChild: const SizedBox.square(dimension: 20),
                            secondChild: AnimatedScale(
                              duration: const Duration(milliseconds: 300),
                              scale: controller.text.isEmpty ? 0 : 1,
                              child: IconButton.ghost(
                                size: const ButtonSize(.6),
                                icon: const Icon(SpotubeIcons.close),
                                onPressed: () {
                                  controller.clear();
                                  notifier.clearFilter();
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SortTracksDropdown(
              value: state.sortBy,
              onChanged: (value) {
                notifier.sortTracks(value);
              },
            ),
            const TrackPresentationActionsSection(),
          ],
        ),
      );
    });
  }
}
