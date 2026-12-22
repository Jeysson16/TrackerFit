import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/exercise_model.dart';
import 'exercise_media_references.dart';
import 'exercise_youtube_sheet.dart';
import 'training_visuals.dart';

const _exerciseMediaCdnBase =
    'https://cdn.jsdelivr.net/gh/hasaneyldrm/exercises-dataset@main';

const _linksChannel = MethodChannel('trackerfit/links');

String buildExerciseYoutubeSearchUrl(ExerciseModel exercise) {
  final suffix = exercise.sportId == 'sport_calisthenics'
      ? 'calistenia tecnica correcta'
      : 'tecnica correcta ejercicio';
  final query = Uri.encodeQueryComponent('${exercise.name} $suffix');
  return 'https://www.youtube.com/results?search_query=$query';
}

Future<void> openExerciseYoutubeTutorial(
  BuildContext context,
  ExerciseModel exercise,
) async {
  final url = buildExerciseYoutubeSearchUrl(exercise);
  try {
    await _linksChannel.invokeMethod('openUrl', {'url': url});
  } catch (_) {
    if (!context.mounted) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Enlace de YouTube copiado al portapapeles para abrir en tu navegador.',
        ),
      ),
    );
  }
}

String? resolveExerciseMediaUrl(
  ExerciseModel exercise, {
  bool preferAnimated = false,
}) {
  final reference =
      exerciseMediaReferences[exercise.id] ??
      exerciseMediaReferences[exercise.name];
  final rawSource = exercise.videoUrl?.trim();

  String? relativePath;
  if (rawSource != null && rawSource.isNotEmpty) {
    final brokenMatch = RegExp(
      r'/(images|videos)/([^?#]+)$',
    ).firstMatch(rawSource);
    if (brokenMatch != null && rawSource.contains('vercel.app')) {
      relativePath = '${brokenMatch.group(1)}/${brokenMatch.group(2)}';
    } else if (!rawSource.startsWith('http://') &&
        !rawSource.startsWith('https://')) {
      relativePath = rawSource.replaceFirst(RegExp(r'^/'), '');
    } else {
      return rawSource;
    }
  } else if (reference != null) {
    relativePath = reference.$1;
  }

  if (relativePath == null || relativePath.isEmpty) return null;

  if (preferAnimated &&
      relativePath.startsWith('images/') &&
      relativePath.endsWith('.jpg')) {
    final gifPath = relativePath
        .replaceFirst('images/', 'videos/')
        .replaceFirst(RegExp(r'\.jpg$'), '.gif');
    return '$_exerciseMediaCdnBase/$gifPath';
  }
  return '$_exerciseMediaCdnBase/$relativePath';
}

class ExerciseImage extends StatelessWidget {
  const ExerciseImage(
    this.exercise, {
    super.key,
    this.caption = false,
    this.showYoutubeAction = false,
  });

  final ExerciseModel exercise;
  final bool caption;
  final bool showYoutubeAction;

  @override
  Widget build(BuildContext context) {
    final reference =
        exerciseMediaReferences[exercise.id] ??
        exerciseMediaReferences[exercise.name];
    final primaryUrl = resolveExerciseMediaUrl(exercise, preferAnimated: true);
    final fallbackStaticUrl = resolveExerciseMediaUrl(
      exercise,
      preferAnimated: false,
    );
    final fallbackCard = _AnimatedExerciseCard(
      exercise: exercise,
      compact: !caption,
      isLoading: false,
      onOpenYoutube: caption || showYoutubeAction
          ? () => showExerciseYoutubeSheet(context, exercise)
          : null,
    );
    final loadingCard = _AnimatedExerciseCard(
      exercise: exercise,
      compact: !caption,
      isLoading: true,
      onOpenYoutube: caption || showYoutubeAction
          ? () => showExerciseYoutubeSheet(context, exercise)
          : null,
    );

    Widget buildStaticOrFallback() {
      if (fallbackStaticUrl == null || fallbackStaticUrl == primaryUrl) {
        return fallbackCard;
      }
      return Image.network(
        fallbackStaticUrl,
        fit: BoxFit.contain,
        frameBuilder: (_, child, frame, __) =>
            frame == null ? loadingCard : child,
        errorBuilder: (_, __, ___) => fallbackCard,
      );
    }

    final mediaWidget = primaryUrl == null
        ? fallbackCard
        : Image.network(
            primaryUrl,
            fit: BoxFit.contain,
            frameBuilder: (_, child, frame, __) =>
                frame == null ? loadingCard : child,
            errorBuilder: (_, __, ___) => buildStaticOrFallback(),
          );

    return ClipRRect(
      borderRadius: BorderRadius.circular(caption ? 16 : 8),
      child: ColoredBox(
        color: primaryUrl == null ? const Color(0xFF1E1B2E) : Colors.white,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTap: caption && primaryUrl != null
                  ? () => _showExpandedAnimation(context, primaryUrl)
                  : null,
              child: Semantics(
                image: true,
                label: reference == null
                    ? exercise.name
                    : '${exercise.name} · ${reference.$2}',
                child: mediaWidget,
              ),
            ),
            if ((caption || showYoutubeAction) && primaryUrl != null)
              Positioned(
                left: 10,
                bottom: 10,
                child: IconButton.filledTonal(
                  tooltip: 'Expandir animación',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.6),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _showExpandedAnimation(context, primaryUrl),
                  icon: const Icon(Icons.fullscreen_rounded, size: 20),
                ),
              ),
            if ((caption || showYoutubeAction) && primaryUrl != null)
              Positioned(
                right: 10,
                bottom: 10,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFCC0000),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => showExerciseYoutubeSheet(context, exercise),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text(
                    'Video aquí',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showExpandedAnimation(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      exercise.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ColoredBox(
                    color: Colors.white,
                    child: Image.network(url, fit: BoxFit.contain),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFCC0000),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        showExerciseYoutubeSheet(context, exercise);
                      },
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Ver video aquí'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () =>
                        openExerciseYoutubeTutorial(context, exercise),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: const Text('YouTube'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedExerciseCard extends StatefulWidget {
  const _AnimatedExerciseCard({
    required this.exercise,
    required this.compact,
    this.isLoading = false,
    this.onOpenYoutube,
  });

  final ExerciseModel exercise;
  final bool compact;
  final bool isLoading;
  final VoidCallback? onOpenYoutube;

  @override
  State<_AnimatedExerciseCard> createState() => _AnimatedExerciseCardState();
}

class _AnimatedExerciseCardState extends State<_AnimatedExerciseCard>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (!widget.compact) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1600),
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visual = exerciseVisualFor(widget.exercise);

    if (widget.compact) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: visual.gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              right: -18,
              top: -18,
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: visual.accent.withValues(alpha: 0.12),
                ),
              ),
            ),
            Positioned(
              left: -14,
              bottom: -20,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.88, end: 1.0),
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: visual.accent.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: visual.accent.withValues(alpha: 0.45),
                      width: 1.4,
                    ),
                  ),
                  child: Icon(
                    visual.icon,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.34),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Text(
                  visual.categoryLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
            if (widget.isLoading)
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  width: 18,
                  height: 18,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.38),
                    shape: BoxShape.circle,
                  ),
                  child: const CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: Colors.white70,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final playBadge = Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: const Color(0xFFCC0000),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFCC0000).withValues(alpha: 0.45),
            blurRadius: 18,
          ),
        ],
      ),
      child: const Icon(
        Icons.play_arrow_rounded,
        color: Colors.white,
        size: 36,
      ),
    );

    return InkWell(
      onTap: widget.onOpenYoutube,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: visual.gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            Positioned(
              right: -24,
              top: -24,
              child: Icon(
                visual.icon,
                size: 112,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_controller != null)
                    ScaleTransition(
                      scale: Tween<double>(begin: 0.94, end: 1.08).animate(
                        CurvedAnimation(
                          parent: _controller!,
                          curve: Curves.easeInOut,
                        ),
                      ),
                      child: playBadge,
                    )
                  else
                    playBadge,
                  const SizedBox(height: 12),
                  const Text(
                    'Ver video de técnica',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${visual.categoryLabel} · Se abre aquí sin cortar tu sesión',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: visual.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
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
