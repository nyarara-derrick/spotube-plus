import 'package:auto_size_text/auto_size_text.dart';
import 'package:collection/collection.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:fuzzywuzzy/fuzzywuzzy.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import 'package:scroll_to_index/scroll_to_index.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:spotube/collections/spotube_icons.dart';
import 'package:spotube/collections/assets.gen.dart';
import 'package:spotube/collections/spotube_plus_theme.dart';
import 'package:spotube/components/button/back_button.dart';
import 'package:spotube/components/dialogs/playlist_add_track_dialog.dart';
import 'package:spotube/components/fallbacks/not_found.dart';
import 'package:spotube/components/image/universal_image.dart';
import 'package:spotube/components/inter_scrollbar/inter_scrollbar.dart';
import 'package:spotube/components/track_tile/track_tile.dart';
import 'package:spotube/components/ui/button_tile.dart';
import 'package:spotube/extensions/constrains.dart';
import 'package:spotube/extensions/context.dart';
import 'package:spotube/hooks/controllers/use_auto_scroll_controller.dart';
import 'package:spotube/models/metadata/metadata.dart';
import 'package:spotube/models/playback/playback_queue_item.dart';
import 'package:spotube/modules/player/player_queue_actions.dart';
import 'package:spotube/provider/audio_player/audio_player.dart';
import 'package:spotube/provider/audio_player/state.dart';

Future<void> Function(PlaybackQueueItem) _removeQueueItem(
  AudioPlayerNotifier notifier,
) =>
    (item) => notifier.removeQueueItem(item.identityKey);

class PlayerQueue extends HookConsumerWidget {
  final bool floating;
  final AudioPlayerState playlist;

  final Future<void> Function(PlaybackQueueItem item) onJump;
  final Future<void> Function(PlaybackQueueItem item) onRemove;
  final Future<void> Function(int oldIndex, int newIndex) onReorder;
  final Future<void> Function() onStop;

  const PlayerQueue({
    this.floating = true,
    required this.playlist,
    required this.onJump,
    required this.onRemove,
    required this.onReorder,
    required this.onStop,
    super.key,
  });

  PlayerQueue.fromAudioPlayerNotifier({
    this.floating = true,
    required this.playlist,
    required AudioPlayerNotifier notifier,
    super.key,
  })  : onJump = notifier.jumpToQueueItem,
        onRemove = _removeQueueItem(notifier),
        onReorder = notifier.moveTrack,
        onStop = notifier.stop;

  @override
  Widget build(BuildContext context, ref) {
    final mediaQuery = MediaQuery.sizeOf(context);

    final controller = useAutoScrollController();
    final searchText = useState('');

    final selectionMode = useState(false);
    final selectedTrackIds = useState(<String>{});

    final isSearching = useState(false);

    final tracks = playlist.queueItems;

    final filteredTracks = useMemoized(
      () {
        if (searchText.value.isEmpty) {
          return tracks;
        }
        return tracks
            .map((e) => (
                  weightedRatio(
                    '${e.title} - ${e.subtitle}',
                    searchText.value,
                  ),
                  e
                ))
            .sorted((a, b) => b.$1.compareTo(a.$1))
            .where((e) => e.$1 > 50)
            .map((e) => e.$2)
            .toList();
      },
      [tracks, searchText.value],
    );

    if (tracks.isEmpty) {
      return const NotFound();
    }

    return Stack(
      children: [
        LayoutBuilder(
          builder: (context, constrains) {
            final searchBar = ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: 40,
                maxWidth: mediaQuery.smAndDown ? mediaQuery.width - 40 : 300,
              ),
              child: TextField(
                onChanged: (value) {
                  searchText.value = value;
                },
                placeholder: Text(context.l10n.search),
              ),
            );
            return CallbackShortcuts(
              bindings: {
                LogicalKeySet(LogicalKeyboardKey.escape): () {
                  if (!isSearching.value) {
                    Navigator.of(context).pop();
                  }
                  isSearching.value = false;
                  searchText.value = '';
                }
              },
              child: Column(
                children: [
                  if (isSearching.value && mediaQuery.smAndDown)
                    AppBar(
                      backgroundColor: Colors.transparent,
                      leading: [
                        if (mediaQuery.smAndDown)
                          IconButton.ghost(
                            icon: const Icon(
                              Icons.arrow_back_ios_new_outlined,
                            ),
                            onPressed: () {
                              isSearching.value = false;
                              searchText.value = '';
                            },
                          )
                      ],
                      surfaceBlur: 0,
                      surfaceOpacity: 0,
                      child: searchBar,
                    )
                  else if (selectionMode.value)
                    AppBar(
                      backgroundColor: Colors.transparent,
                      surfaceBlur: 0,
                      surfaceOpacity: 0,
                      leading: [
                        IconButton.ghost(
                          icon: const Icon(SpotubeIcons.close),
                          onPressed: () {
                            selectedTrackIds.value = {};
                            selectionMode.value = false;
                          },
                        )
                      ],
                      title: SizedBox(
                        height: 30,
                        child: AutoSizeText(
                          '${selectedTrackIds.value.length} selected',
                          maxLines: 1,
                        ),
                      ),
                      trailing: [
                        PlayerQueueActionButton(
                          builder: (context, close) => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Gap(12),
                              ButtonTile(
                                style: const ButtonStyle.ghost(),
                                leading:
                                    const Icon(SpotubeIcons.selectionCheck),
                                title: Text(context.l10n.select_all),
                                onPressed: () {
                                  selectedTrackIds.value = filteredTracks
                                      .map((item) => item.identityKey)
                                      .toSet();
                                  Navigator.pop(context);
                                },
                              ),
                              ButtonTile(
                                style: const ButtonStyle.ghost(),
                                leading: const Icon(SpotubeIcons.playlistAdd),
                                title: Text(context.l10n.add_to_playlist),
                                enabled: filteredTracks.any(
                                  (item) =>
                                      selectedTrackIds.value
                                          .contains(item.identityKey) &&
                                      item.musicTrack != null,
                                ),
                                onPressed: () async {
                                  final selected = filteredTracks
                                      .where((item) => selectedTrackIds.value
                                          .contains(item.identityKey))
                                      .map((item) => item.musicTrack)
                                      .whereType<SpotubeTrackObject>()
                                      .toList();
                                  close();
                                  if (selected.isEmpty) return;
                                  final res = await showDialog<bool?>(
                                    context: context,
                                    builder: (context) =>
                                        PlaylistAddTrackDialog(
                                      tracks: selected,
                                      openFromPlaylist: null,
                                    ),
                                  );
                                  if (res == true) {
                                    selectedTrackIds.value = {};
                                    selectionMode.value = false;
                                  }
                                },
                              ),
                              ButtonTile(
                                style: const ButtonStyle.ghost(),
                                leading: const Icon(SpotubeIcons.trash),
                                title: Text(context.l10n.remove_from_queue),
                                onPressed: () async {
                                  final items = playlist.queueItems
                                      .where((item) => selectedTrackIds.value
                                          .contains(item.identityKey))
                                      .toList();
                                  close();
                                  if (items.isEmpty) return;
                                  await Future.wait(items.map(onRemove));
                                  if (context.mounted) {
                                    selectedTrackIds.value = {};
                                    selectionMode.value = false;
                                  }
                                },
                              ),
                              const Gap(12),
                            ],
                          ),
                        ),
                      ],
                    )
                  else
                    AppBar(
                      trailingGap: 0,
                      backgroundColor: Colors.transparent,
                      surfaceBlur: 0,
                      surfaceOpacity: 0,
                      title: mediaQuery.mdAndUp || !isSearching.value
                          ? SizedBox(
                              height: 30,
                              child: AutoSizeText(
                                context.l10n.tracks_in_queue(tracks.length),
                                maxLines: 1,
                              ),
                            )
                          : null,
                      trailing: [
                        if (mediaQuery.mdAndUp)
                          searchBar
                        else
                          IconButton.ghost(
                            icon: const Icon(SpotubeIcons.filter),
                            onPressed: () {
                              isSearching.value = !isSearching.value;
                            },
                          ),
                        if (!isSearching.value) ...[
                          const SizedBox(width: 10),
                          Tooltip(
                            tooltip: TooltipContainer(
                                    child: Text(context.l10n.clear_all))
                                .call,
                            child: IconButton.outline(
                              icon: const Icon(SpotubeIcons.playlistRemove),
                              onPressed: () {
                                onStop();
                                closeDrawer(context);
                              },
                            ),
                          ),
                          const Gap(5),
                          if (mediaQuery.smAndDown)
                            const BackButton(icon: SpotubeIcons.angleDown),
                        ],
                      ],
                    ),
                  const Divider(),
                  Expanded(
                    child: InterScrollbar(
                      controller: controller,
                      child: CustomScrollView(
                        controller: controller,
                        slivers: [
                          const SliverGap(10),
                          SliverReorderableList(
                            onReorder: onReorder,
                            itemCount: filteredTracks.length,
                            onReorderStart: (index) {
                              HapticFeedback.selectionClick();
                            },
                            onReorderEnd: (index) {
                              HapticFeedback.selectionClick();
                            },
                            itemBuilder: (context, i) {
                              final item = filteredTracks.elementAt(i);
                              final track = item.musicTrack;

                              void toggleSelection(String id) {
                                final s = {...selectedTrackIds.value};
                                if (s.contains(id)) {
                                  s.remove(id);
                                } else {
                                  s.add(id);
                                }
                                selectedTrackIds.value = s;
                                if (selectedTrackIds.value.isEmpty) {
                                  selectionMode.value = false;
                                }
                              }

                              final leadingActions = [
                                if (!isSearching.value &&
                                    searchText.value.isEmpty &&
                                    !selectionMode.value)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 8.0),
                                    child: ReorderableDragStartListener(
                                      index: i,
                                      child: const Icon(
                                        SpotubeIcons.dragHandle,
                                      ),
                                    ),
                                  ),
                              ];

                              final tile = track != null
                                  ? TrackTile(
                                      playlist: playlist,
                                      index: i,
                                      track: track,
                                      selectionMode: selectionMode.value,
                                      selected: selectedTrackIds.value
                                          .contains(item.identityKey),
                                      onChanged: selectionMode.value
                                          ? (_) => toggleSelection(
                                                item.identityKey,
                                              )
                                          : null,
                                      onTap: () async {
                                        if (selectionMode.value) {
                                          toggleSelection(item.identityKey);
                                          return;
                                        }
                                        if (playlist
                                                .activeQueueItem?.identityKey ==
                                            item.identityKey) {
                                          return;
                                        }
                                        await onJump(item);
                                      },
                                      onLongPress: () {
                                        if (!selectionMode.value) {
                                          selectionMode.value = true;
                                          selectedTrackIds.value = {
                                            item.identityKey,
                                          };
                                        } else {
                                          toggleSelection(item.identityKey);
                                        }
                                      },
                                      leadingActions: leadingActions,
                                    )
                                  : ButtonTile(
                                      selected: selectedTrackIds.value
                                          .contains(item.identityKey),
                                      style: ButtonVariance.ghost,
                                      padding: EdgeInsets.symmetric(
                                        vertical: 8 *
                                            SpotubePlusDensityScope
                                                .spacingScaleOf(context),
                                      ),
                                      leading: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          ...leadingActions,
                                          if (selectionMode.value)
                                            Checkbox(
                                              state: selectedTrackIds.value
                                                      .contains(
                                                item.identityKey,
                                              )
                                                  ? CheckboxState.checked
                                                  : CheckboxState.unchecked,
                                              onChanged: (_) => toggleSelection(
                                                item.identityKey,
                                              ),
                                            )
                                          else
                                            SizedBox(
                                              width: 50,
                                              child: Text(
                                                '${i + 1}',
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: UniversalImage(
                                              path:
                                                  item.artworkUrl?.toString() ??
                                                      Assets
                                                          .images
                                                          .albumPlaceholder
                                                          .path,
                                              width: 40,
                                              height: 40,
                                            ),
                                          ),
                                        ],
                                      ),
                                      title: Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        item.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onPressed: () async {
                                        if (selectionMode.value) {
                                          toggleSelection(item.identityKey);
                                        } else if (playlist
                                                .activeQueueItem?.identityKey !=
                                            item.identityKey) {
                                          await onJump(item);
                                        }
                                      },
                                      onLongPress: () {
                                        selectionMode.value = true;
                                        selectedTrackIds.value = {
                                          item.identityKey,
                                        };
                                      },
                                    );

                              return AutoScrollTag(
                                key: ValueKey<int>(i),
                                controller: controller,
                                index: i,
                                child: tile,
                              );
                            },
                          ),
                          const SliverSafeArea(sliver: SliverGap(100)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        Positioned(
          right: 20,
          bottom: 20,
          child: IconButton.secondary(
            icon: const Icon(SpotubeIcons.angleDown),
            onPressed: () {
              controller.scrollToIndex(
                playlist.currentIndex,
                preferPosition: AutoScrollPosition.middle,
              );
            },
          ),
        )
      ],
    );
  }
}
