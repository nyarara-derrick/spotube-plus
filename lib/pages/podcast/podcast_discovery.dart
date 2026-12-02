import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:spotube/collections/assets.gen.dart';
import 'package:spotube/collections/routes.gr.dart';
import 'package:spotube/collections/spotube_icons.dart';
import 'package:spotube/collections/spotube_plus_theme.dart';
import 'package:spotube/components/button/back_button.dart';
import 'package:spotube/components/fallbacks/error_box.dart';
import 'package:spotube/components/image/universal_image.dart';
import 'package:spotube/components/titlebar/titlebar.dart';
import 'package:spotube/hooks/controllers/use_shadcn_text_editing_controller.dart';
import 'package:spotube/models/podcast/podcast.dart';
import 'package:spotube/provider/podcast/podcast.dart';

@RoutePage()
class PodcastDiscoveryPage extends HookConsumerWidget {
  const PodcastDiscoveryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = useShadcnTextEditingController();
    final query = useState('');
    final debounce = useRef<Timer?>(null);

    useEffect(() {
      void listener() {
        debounce.value?.cancel();
        debounce.value = Timer(const Duration(milliseconds: 350), () {
          query.value = controller.text.trim();
        });
      }

      controller.addListener(listener);
      return () {
        debounce.value?.cancel();
        controller.removeListener(listener);
      };
    }, [controller]);

    final results = ref.watch(podcastSearchProvider(query.value));
    final spacingScale = SpotubePlusDensityScope.spacingScaleOf(context);

    return SafeArea(
      bottom: false,
      child: Scaffold(
        headers: const [
          TitleBar(leading: [BackButton()], title: Text('Podcasts')),
        ],
        child: Column(
          children: [
            Padding(
              padding:
                  EdgeInsets.all(SpotubePlusTheme.pageGutter * spacingScale),
              child: TextField(
                controller: controller,
                autofocus: true,
                placeholder: const Text('Search podcasts'),
                features: const [
                  InputFeature.leading(Icon(SpotubeIcons.search)),
                ],
              ),
            ),
            Expanded(
              child: Builder(builder: (context) {
                if (query.value.isEmpty) {
                  return const Center(
                    child: Text('Search for a podcast to begin'),
                  );
                }
                if (results.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (results.hasError) {
                  return Center(
                    child: ErrorBox(
                      error: results.error!,
                      onRetry: () => ref.invalidate(
                        podcastSearchProvider(query.value),
                      ),
                    ),
                  );
                }
                final shows = results.asData?.value ?? const <PodcastShow>[];
                if (shows.isEmpty) {
                  return const Center(child: Text('No podcasts found'));
                }

                return LayoutBuilder(builder: (context, constraints) {
                  final crossAxisCount =
                      (constraints.maxWidth / 220).floor().clamp(2, 5);
                  return GridView.builder(
                    padding: EdgeInsets.symmetric(
                      horizontal: SpotubePlusTheme.pageGutter * spacingScale,
                      vertical: SpotubePlusTheme.tileGap * spacingScale,
                    ),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: SpotubePlusTheme.tileGap * spacingScale,
                      crossAxisSpacing: SpotubePlusTheme.tileGap * spacingScale,
                      childAspectRatio: 0.72,
                    ),
                    itemCount: shows.length,
                    itemBuilder: (context, index) {
                      final show = shows[index];
                      return PodcastShowCard(show: show);
                    },
                  );
                });
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class PodcastShowCard extends StatelessWidget {
  final PodcastShow show;

  const PodcastShowCard({super.key, required this.show});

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
                child: UniversalImage(
                  path: show.artworkUrl?.toString() ??
                      Assets.images.albumPlaceholder.path,
                  placeholder: Assets.images.albumPlaceholder.path,
                  width: double.infinity,
                  fit: BoxFit.cover,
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
