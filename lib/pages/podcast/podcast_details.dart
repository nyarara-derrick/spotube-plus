import 'package:auto_route/auto_route.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:spotube/collections/assets.gen.dart';
import 'package:spotube/collections/spotube_icons.dart';
import 'package:spotube/collections/spotube_plus_theme.dart';
import 'package:spotube/components/button/back_button.dart';
import 'package:spotube/components/fallbacks/error_box.dart';
import 'package:spotube/components/image/universal_image.dart';
import 'package:spotube/components/titlebar/titlebar.dart';
import 'package:spotube/extensions/duration.dart';
import 'package:spotube/models/playback/playback_queue_item.dart';
import 'package:spotube/models/podcast/podcast.dart';
import 'package:spotube/provider/audio_player/audio_player.dart';
import 'package:spotube/provider/podcast/podcast.dart';

@RoutePage()
class PodcastDetailsPage extends ConsumerWidget {
  final PodcastShow show;

  const PodcastDetailsPage({super.key, required this.show});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(podcastFeedProvider(show));
    final library = ref.watch(podcastLibraryProvider);
    final libraryNotifier = ref.read(podcastLibraryProvider.notifier);
    final isFollowing = library.any((item) => item.id == show.id);
    final spacingScale = SpotubePlusDensityScope.spacingScaleOf(context);
    final theme = Theme.of(context);

    return SafeArea(
      bottom: false,
      child: Scaffold(
        headers: const [
          TitleBar(leading: [BackButton()], title: Text('Podcast')),
        ],
        floatingHeader: true,
        child: Builder(builder: (context) {
          if (feed.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (feed.hasError) {
            return Center(
              child: ErrorBox(
                error: feed.error!,
                onRetry: () => ref.invalidate(podcastFeedProvider(show)),
              ),
            );
          }

          final resolvedFeed = feed.asData!.value;
          final resolvedShow = resolvedFeed.show;
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.all(
                  SpotubePlusTheme.pageGutter * spacingScale,
                ),
                sliver: SliverToBoxAdapter(
                  child: LayoutBuilder(builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 700;
                    final artwork = ClipRRect(
                      borderRadius: BorderRadius.circular(
                        SpotubePlusTheme.mediaRadius,
                      ),
                      child: UniversalImage(
                        path: resolvedShow.artworkUrl?.toString() ??
                            Assets.images.albumPlaceholder.path,
                        placeholder: Assets.images.albumPlaceholder.path,
                        width: wide ? 220 : double.infinity,
                        height: wide ? 220 : 220,
                        fit: BoxFit.cover,
                      ),
                    );
                    final info = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          resolvedShow.title,
                          style: theme.typography.h3,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          resolvedShow.author,
                          style: theme.typography.normal.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        if (resolvedShow.description?.trim().isNotEmpty == true)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              resolvedShow.description!.trim(),
                              maxLines: 5,
                              overflow: TextOverflow.ellipsis,
                              style: theme.typography.small,
                            ),
                          ),
                        const SizedBox(height: 16),
                        Button.primary(
                          leading: Icon(
                            isFollowing
                                ? SpotubeIcons.done
                                : SpotubeIcons.heart,
                          ),
                          child: Text(isFollowing ? 'Following' : 'Follow'),
                          onPressed: () async {
                            if (isFollowing) {
                              await libraryNotifier.unfollow(resolvedShow);
                            } else {
                              await libraryNotifier.follow(resolvedShow);
                            }
                          },
                        ),
                      ],
                    );

                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          artwork,
                          SizedBox(
                              width: SpotubePlusTheme.tileGap * spacingScale),
                          Expanded(child: info),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [artwork, const SizedBox(height: 16), info],
                    );
                  }),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.symmetric(
                  horizontal: SpotubePlusTheme.pageGutter * spacingScale,
                ),
                sliver: SliverToBoxAdapter(
                  child: Text('Episodes', style: theme.typography.h4),
                ),
              ),
              if (resolvedFeed.episodes.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No playable episodes found')),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.all(
                    SpotubePlusTheme.pageGutter * spacingScale,
                  ),
                  sliver: SliverList.separated(
                    itemCount: resolvedFeed.episodes.length,
                    itemBuilder: (context, index) {
                      final episode = resolvedFeed.episodes[index];
                      return _PodcastEpisodeTile(
                        show: resolvedShow,
                        episodes: resolvedFeed.episodes,
                        episode: episode,
                        index: index,
                      );
                    },
                    separatorBuilder: (_, __) => SizedBox(
                      height: SpotubePlusTheme.tileGap * spacingScale,
                    ),
                  ),
                ),
              if (resolvedFeed.issues.isNotEmpty)
                SliverPadding(
                  padding: EdgeInsets.all(
                    SpotubePlusTheme.pageGutter * spacingScale,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      '${resolvedFeed.issues.length} episode(s) unavailable',
                      style: theme.typography.small.copyWith(
                        color: theme.colorScheme.mutedForeground,
                      ),
                    ),
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _PodcastEpisodeTile extends ConsumerWidget {
  final PodcastShow show;
  final List<PodcastEpisode> episodes;
  final PodcastEpisode episode;
  final int index;

  const _PodcastEpisodeTile({
    required this.show,
    required this.episodes,
    required this.episode,
    required this.index,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = PodcastQueueItem(show: show, episode: episode);
    final progress = ref.watch(podcastEpisodeProgressProvider(item));
    final theme = Theme.of(context);

    final date = episode.publishedAt == null
        ? null
        : '${episode.publishedAt!.year}-${episode.publishedAt!.month.toString().padLeft(2, '0')}-${episode.publishedAt!.day.toString().padLeft(2, '0')}';

    return SurfaceCard(
      padding: const EdgeInsets.all(12),
      borderRadius: BorderRadius.circular(SpotubePlusTheme.cardRadius),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  episode.title,
                  style: theme.typography.normal
                      .copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                if (episode.description.trim().isNotEmpty)
                  Text(
                    episode.description.trim(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typography.small,
                  ),
                const SizedBox(height: 8),
                Text(
                  [
                    if (date != null) date,
                    if (episode.duration != null)
                      episode.duration!.toHumanReadableString(padZero: false),
                    if (progress.asData?.value != null)
                      'Resume ${progress.asData!.value!.position.toHumanReadableString(padZero: false)}',
                  ].join(' • '),
                  style: theme.typography.xSmall.copyWith(
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton.primary(
            icon: const Icon(SpotubeIcons.play),
            onPressed: episode.enclosureUrl.hasAuthority &&
                    (episode.enclosureUrl.scheme == 'http' ||
                        episode.enclosureUrl.scheme == 'https')
                ? () async {
                    await ref
                        .read(audioPlayerProvider.notifier)
                        .loadPodcastEpisodes(
                          show,
                          episodes,
                          initialIndex: index,
                          autoPlay: true,
                        );
                  }
                : null,
          ),
        ],
      ),
    );
  }
}
