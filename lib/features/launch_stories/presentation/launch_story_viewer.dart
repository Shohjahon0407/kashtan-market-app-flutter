import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../generated/l10n/app_localizations.dart';
import '../data/launch_story.dart';

/// Kartaning rasmi (diskdagi keshdan — bootstrap oldindan yuklab qo'yadi).
ImageProvider launchStoryNetworkImage(String url) =>
    CachedNetworkImageProvider(url);

/// Story oynasi yopilish sababi.
enum LaunchStoryExit { open, close, finished }

class LaunchStoryResult {
  const LaunchStoryResult(this.exit, this.story);

  final LaunchStoryExit exit;
  final LaunchStory story;
}

/// To'liq ekranli kartalar ketma-ketligi (story).
///
/// Tepada har karta uchun chiziq; karta o'z vaqtida keyingisiga o'tadi.
/// O'ng tomonni bosish — keyingisi, chapni — oldingisi; bosib turish — pauza;
/// pastga surish yoki X — yopish. Ilova fonga ketsa vaqt to'xtaydi.
class LaunchStoryViewer extends StatefulWidget {
  const LaunchStoryViewer({
    required this.stories,
    required this.onShown,
    this.imageProvider = launchStoryNetworkImage,
    super.key,
  });

  final List<LaunchStory> stories;

  /// Karta ekranda ko'rindi (ko'rsatilgan vaqtni saqlash va analitika uchun).
  final ValueChanged<LaunchStory> onShown;

  /// Rasm manbai (testlarda xotiradagi rasm).
  final ImageProvider Function(String url) imageProvider;

  @override
  State<LaunchStoryViewer> createState() => _LaunchStoryViewerState();
}

class _LaunchStoryViewerState extends State<LaunchStoryViewer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _progress = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _next();
    });
  int _index = 0;
  bool _held = false;
  bool _closing = false;
  double _drag = 0;

  LaunchStory get _story => widget.stories[_index];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _show(0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progress.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resume();
    } else {
      _progress.stop();
    }
  }

  void _show(int index) {
    setState(() => _index = index);
    _progress
      ..duration = _story.duration
      ..forward(from: 0);
    widget.onShown(_story);
  }

  void _resume() {
    if (_held || _closing || _progress.isCompleted) return;
    _progress.forward();
  }

  void _next() {
    if (_index + 1 < widget.stories.length) {
      _show(_index + 1);
    } else {
      _exit(LaunchStoryExit.finished);
    }
  }

  void _previous() {
    _show(_index > 0 ? _index - 1 : 0);
  }

  void _exit(LaunchStoryExit exit) {
    if (_closing) return;
    _closing = true;
    _progress.stop();
    Navigator.of(context).pop(LaunchStoryResult(exit, _story));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final story = _story;
    final cta = story.cta.trim().isEmpty
        ? l10n.launchStoryCta
        : story.cta.trim();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit(LaunchStoryExit.close);
      },
      child: Material(
        color: Colors.black,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final width = MediaQuery.sizeOf(context).width;
            details.localPosition.dx < width / 3 ? _previous() : _next();
          },
          onLongPressStart: (_) {
            _held = true;
            _progress.stop();
          },
          onLongPressEnd: (_) {
            _held = false;
            _resume();
          },
          onVerticalDragUpdate: (details) =>
              setState(() => _drag = (_drag + details.delta.dy).clamp(0, 400)),
          onVerticalDragEnd: (details) {
            if (_drag > 120 || (details.primaryVelocity ?? 0) > 700) {
              _exit(LaunchStoryExit.close);
            } else {
              setState(() => _drag = 0);
            }
          },
          child: Transform.translate(
            offset: Offset(0, _drag),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image(
                  key: ValueKey('launch-story-image-${story.id}'),
                  image: widget.imageProvider(story.imageUrl),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) =>
                      const ColoredBox(color: Colors.black),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 4, 16),
                    child: Column(
                      children: [
                        _ProgressBars(
                          count: widget.stories.length,
                          index: _index,
                          progress: _progress,
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: IconButton(
                            key: const ValueKey('launch-story-close'),
                            tooltip: l10n.commonClose,
                            onPressed: () => _exit(LaunchStoryExit.close),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 30,
                              shadows: [
                                Shadow(blurRadius: 8, color: Colors.black54),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: FilledButton(
                              key: const ValueKey('launch-story-cta'),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF2D1A7A),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onPressed: () => _exit(LaunchStoryExit.open),
                              child: Text(
                                cta,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressBars extends StatelessWidget {
  const _ProgressBars({
    required this.count,
    required this.index,
    required this.progress,
  });

  final int count;
  final int index;
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: AnimatedBuilder(
      animation: progress,
      builder: (context, _) => Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  key: ValueKey('launch-story-progress-$i'),
                  minHeight: 3,
                  value: i < index ? 1 : (i == index ? progress.value : 0),
                  backgroundColor: Colors.white.withValues(alpha: .35),
                  valueColor: const AlwaysStoppedAnimation(Colors.white),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
