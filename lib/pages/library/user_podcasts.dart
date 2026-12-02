import 'package:auto_route/auto_route.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:spotube/collections/routes.gr.dart';
import 'package:spotube/collections/spotube_icons.dart';
import 'package:spotube/collections/spotube_plus_theme.dart';
import 'package:spotube/components/image/universal_image.dart';
import 'package:spotube/models/podcast/podcast.dart';
import 'package:spotube/provider/podcast/podcast.dart';
import 'package:spotube/collections/assets.gen.dart';

@RoutePage()
class UserPodcastsPage extends ConsumerWidget {
  const UserPodcastsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shows = ref.watch(podcastLibraryProvider);
    final notifier = ref.read(podcastLibraryProvider.notifier);
    final spacingScale = SpotubePlusDensityScope.spacingScaleOf(context);

    return SafeArea(
      bottom: false,
      child: Scaffold(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: SpotubePlusTheme.pageGutter * spacingScale,
                vertical: SpotubePlusTheme.tileGap * spacingScale,
              ),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Podcasts',
                          style: Theme.of(context).typography.h4),
                    ),
                    Button.primary(
                      leading: const Icon(SpotubeIcons.search),
                      child: const Text('Discover'),
                      onPressed: () => context.navigateTo(
                        const PodcastDiscoveryRoute(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (shows.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('No followed podcasts')),
              )
            else
              SliverPadding(
                padding: EdgeInsets.symmetric(
                  horizontal: SpotubePlusTheme.pageGutter * spacingScale,
                  vertical: SpotubePlusTheme.tileGap * spacingScale,
                ),
                sliver: SliverGrid.builder(
                  itemCount: shows.length,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.72,
                  ),
                  itemBuilder: (context, index) {
                    final show = shows[index];
                    return _PodcastLibraryCard(
                      show: show,
                      onRemove: () => notifier.unfollow(show),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PodcastLibraryCard extends StatelessWidget {
  final PodcastShow show;
  final Future<void> Function() onRemove;

  const _PodcastLibraryCard({required this.show, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => context.navigateTo(PodcastDetailsRoute(show: show)),
      child: SurfaceCard(
        padding: EdgeInsets.zero,
        borderRadius: BorderRadius.circular(SpotubePlusTheme.cardRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(SpotubePlusTheme.cardRadius),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    UniversalImage(
                      path: show.artworkUrl?.toString() ??
                          Assets.images.albumPlaceholder.path,
                      placeholder: Assets.images.albumPlaceholder.path,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: IconButton.ghost(
                        icon: const Icon(SpotubeIcons.trash),
                        onPressed: onRemove,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    show.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typography.normal
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    show.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typography.small.copyWith(
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
