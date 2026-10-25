import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/models.dart';
import '../../widgets/chunky.dart';
import '../../widgets/status.dart';

/// Intro videos for a unit, with an inline player.
class VideosScreen extends ConsumerStatefulWidget {
  const VideosScreen({super.key, required this.topicId});

  final String topicId;

  @override
  ConsumerState<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends ConsumerState<VideosScreen> {
  YoutubePlayerController? _player;
  String? _playing;

  /// The embedded player needs a webview, which Windows lacks.
  static bool get _canEmbed => kIsWeb || defaultTargetPlatform != TargetPlatform.windows;

  void _play(Lesson lesson) {
    final id = lesson.youtubeId;
    if (id == null) return;
    if (!_canEmbed) {
      launchUrl(Uri.parse('https://www.youtube.com/watch?v=$id'));
      return;
    }
    if (_player == null) {
      _player = YoutubePlayerController.fromVideoId(
        videoId: id,
        autoPlay: true,
        params: const YoutubePlayerParams(showFullscreenButton: true, strictRelatedVideos: true),
      );
    } else {
      _player!.loadVideoById(videoId: id);
    }
    setState(() => _playing = id);
  }

  @override
  void dispose() {
    _player?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lessons = ref.watch(lessonsProvider(widget.topicId));
    final topic = ref.watch(courseProvider).value?.map((c) => c.topic).where((t) => t.id == widget.topicId).firstOrNull;
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(topic == null ? 'Intro videos' : 'Unit ${topic.number} videos')),
      body: lessons.when(
        loading: () => const LoadingState(message: 'Loading videos…'),
        error: (e, _) => ErrorState(
          message: 'Could not load videos.\n$e',
          onRetry: () => ref.invalidate(lessonsProvider(widget.topicId)),
        ),
        data: (list) => list.isEmpty
            ? const ErrorState(message: 'No videos for this unit yet.')
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  if (_player != null)
                    PageWidth(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: YoutubePlayer(controller: _player!),
                        ),
                      ),
                    ),
                  if (topic != null)
                    PageWidth(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12, left: 4),
                        child: Text(topic.title, style: t.titleLarge),
                      ),
                    ),
                  for (final (i, lesson) in list.indexed)
                    PageWidth(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _VideoTile(
                          number: i + 1,
                          lesson: lesson,
                          playing: lesson.youtubeId == _playing,
                          onTap: () => _play(lesson),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _VideoTile extends StatelessWidget {
  const _VideoTile({required this.number, required this.lesson, required this.playing, required this.onTap});

  final int number;
  final Lesson lesson;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final id = lesson.youtubeId;
    return ChunkyCard(
      padding: const EdgeInsets.all(10),
      borderColor: playing ? c.brand : null,
      onTap: id == null ? null : onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 128,
              height: 72,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (id != null)
                    Image.network(
                      'https://img.youtube.com/vi/$id/mqdefault.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(color: c.locked),
                    )
                  else
                    ColoredBox(color: c.locked),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(color: Color(0xCC000000), shape: BoxShape.circle),
                      child: Icon(playing ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'VIDEO $number',
                  style: t.labelMedium?.copyWith(color: c.brand, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(lesson.title, style: t.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (id == null) Text('Video unavailable', style: t.bodySmall?.copyWith(color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
