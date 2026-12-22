import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/services/bootstrap_status.dart';
import '../widgets/module_header.dart';
import 'main_screen.dart';

class WelcomeOnboardingScreen extends StatefulWidget {
  const WelcomeOnboardingScreen({
    super.key,
    this.bootstrapListenable,
    this.homeBuilder,
    this.minimumDisplayDuration = const Duration(milliseconds: 2000),
    this.onCompleted,
  });

  final ValueListenable<AppBootstrapState>? bootstrapListenable;
  final WidgetBuilder? homeBuilder;
  final Duration minimumDisplayDuration;
  final VoidCallback? onCompleted;

  @override
  State<WelcomeOnboardingScreen> createState() =>
      _WelcomeOnboardingScreenState();
}

class _WelcomeOnboardingScreenState extends State<WelcomeOnboardingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _orbitController;
  late final AnimationController _exitController;

  late final Animation<double> _emblemScale;
  late final Animation<double> _emblemOpacity;
  late final Animation<double> _titleOpacity;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _footerOpacity;

  Timer? _minDurationTimer;

  bool _minDurationElapsed = false;
  bool _transitioning = false;
  bool _enteredHome = false;

  ValueListenable<AppBootstrapState> get _listenable =>
      widget.bootstrapListenable ?? appBootstrapState;

  @override
  void initState() {
    super.initState();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );

    _emblemScale = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.62, curve: Curves.easeOutBack),
    );
    _emblemOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    _titleOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.25, 0.72, curve: Curves.easeOut),
    );
    _titleSlide =
        Tween<Offset>(begin: const Offset(0, 0.16), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.25, 0.75, curve: Curves.easeOutCubic),
          ),
        );
    _footerOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
    );

    _entranceController.forward();
    _listenable.addListener(_onBootstrapChanged);

    if (widget.minimumDisplayDuration <= Duration.zero) {
      _minDurationElapsed = true;
    } else {
      _minDurationTimer = Timer(widget.minimumDisplayDuration, () {
        if (!mounted) return;
        _minDurationElapsed = true;
        _maybeEnterHome();
      });
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeEnterHome();
    });
  }

  @override
  void didUpdateWidget(covariant WelcomeOnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldListenable = oldWidget.bootstrapListenable ?? appBootstrapState;
    final newListenable = _listenable;
    if (oldListenable != newListenable) {
      oldListenable.removeListener(_onBootstrapChanged);
      newListenable.addListener(_onBootstrapChanged);
      _maybeEnterHome();
    }
  }

  void _onBootstrapChanged() {
    if (!mounted) return;
    _maybeEnterHome();
  }

  void _maybeEnterHome() {
    if (_transitioning || _enteredHome || !mounted) return;
    final state = _listenable.value;
    if (!state.isReady || !_minDurationElapsed) return;

    _transitioning = true;
    Future<void>.delayed(const Duration(milliseconds: 240), () async {
      if (!mounted) return;
      await _exitController.forward();
      if (!mounted) return;
      setState(() => _enteredHome = true);
      widget.onCompleted?.call();
    });
  }

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Buenos días';
    if (hour >= 12 && hour < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  void dispose() {
    _listenable.removeListener(_onBootstrapChanged);
    _minDurationTimer?.cancel();
    _entranceController.dispose();
    _orbitController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_enteredHome) {
      final home = widget.homeBuilder?.call(context) ?? const MainScreen();
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.scale(
            scale: 0.985 + (0.015 * value),
            child: child,
          ),
        ),
        child: home,
      );
    }

    return ValueListenableBuilder<AppBootstrapState>(
      valueListenable: _listenable,
      builder: (context, state, _) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: AnimatedBuilder(
            animation: _exitController,
            builder: (context, child) {
              final exitProgress = Curves.easeInCubic.transform(
                _exitController.value,
              );
              return Opacity(
                opacity: (1.0 - exitProgress).clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 1.0 + (0.03 * exitProgress),
                  child: child,
                ),
              );
            },
            child: Scaffold(
              backgroundColor: const Color(0xFF172324),
              body: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxHeight < 600;
                    return SizedBox(
                      width: double.infinity,
                      height: constraints.maxHeight,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: compact ? 20 : 36,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Spacer(flex: 3),
                            FadeTransition(
                              opacity: _emblemOpacity,
                              child: ScaleTransition(
                                scale: _emblemScale,
                                child: _AnimatedBrandEmblem(
                                  orbitAnimation: _orbitController,
                                  progress: state.progress,
                                  isReady: state.isReady,
                                  size: compact ? 118 : 148,
                                ),
                              ),
                            ),
                            SizedBox(height: compact ? 22 : 30),
                            FadeTransition(
                              opacity: _titleOpacity,
                              child: SlideTransition(
                                position: _titleSlide,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Text(
                                      _greetingText(),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.56,
                                        ),
                                        fontSize: compact ? 13 : 14,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Bienvenido',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: compact ? 28 : 32,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.9,
                                        height: 1.1,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Tracker · NutriApp',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.48,
                                        ),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Spacer(flex: 3),
                            FadeTransition(
                              opacity: _footerOpacity,
                              child: _MinimalLoadingFooter(state: state),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AnimatedBrandEmblem extends StatelessWidget {
  const _AnimatedBrandEmblem({
    required this.orbitAnimation,
    required this.progress,
    required this.isReady,
    required this.size,
  });

  final Animation<double> orbitAnimation;
  final double progress;
  final bool isReady;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: progress.clamp(0.08, 1.0)),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (context, smoothProgress, _) {
        return AnimatedBuilder(
          animation: orbitAnimation,
          builder: (context, _) {
            final t = orbitAnimation.value * 2 * math.pi;
            final bob = math.sin(t) * 2.5;

            return SizedBox.square(
              dimension: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: Size.square(size),
                    painter: _OrbitalProgressPainter(
                      orbitAngle: t,
                      progress: smoothProgress,
                      isReady: isReady,
                    ),
                  ),
                  Container(
                    width: size * 0.68,
                    height: size * 0.68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF1F2D2E),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10),
                        width: 1,
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      child: isReady
                          ? const Icon(
                              Icons.check_rounded,
                              key: ValueKey('ready-check'),
                              color: Color(0xFFB2E9AA),
                              size: 40,
                            )
                          : Stack(
                              key: const ValueKey('dual-marks'),
                              alignment: Alignment.center,
                              children: [
                                Transform.translate(
                                  offset: Offset(
                                    -size * 0.085,
                                    bob * 0.6 - size * 0.032,
                                  ),
                                  child: Transform.rotate(
                                    angle: -0.09,
                                    child: ModuleMark(
                                      training: false,
                                      size: size * 0.23,
                                    ),
                                  ),
                                ),
                                Transform.translate(
                                  offset: Offset(
                                    size * 0.085,
                                    -bob * 0.6 + size * 0.038,
                                  ),
                                  child: Transform.rotate(
                                    angle: 0.09,
                                    child: ModuleMark(
                                      training: true,
                                      size: size * 0.23,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _OrbitalProgressPainter extends CustomPainter {
  const _OrbitalProgressPainter({
    required this.orbitAngle,
    required this.progress,
    required this.isReady,
  });

  final double orbitAngle;
  final double progress;
  final bool isReady;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width / 2 - 4;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = Colors.white.withValues(alpha: 0.10);
    canvas.drawCircle(center, outerRadius, trackPaint);

    final progressRect = Rect.fromCircle(center: center, radius: outerRadius);
    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..color = isReady
          ? const Color(0xFFB2E9AA)
          : const Color(0xFFBEB7FF);

    final sweep = (2 * math.pi * progress).clamp(0.28, 2 * math.pi);
    canvas.drawArc(
      progressRect,
      -math.pi / 2 + (isReady ? 0 : orbitAngle * 0.35),
      sweep,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbitalProgressPainter oldDelegate) {
    return orbitAngle != oldDelegate.orbitAngle ||
        progress != oldDelegate.progress ||
        isReady != oldDelegate.isReady;
  }
}

class _MinimalLoadingFooter extends StatelessWidget {
  const _MinimalLoadingFooter({required this.state});

  final AppBootstrapState state;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 2.5,
              color: Colors.white.withValues(alpha: 0.12),
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: state.progress.clamp(0.08, 1.0)),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => FractionallySizedBox(
                  widthFactor: value,
                  child: Container(
                    color: state.isReady
                        ? const Color(0xFFB2E9AA)
                        : Colors.white.withValues(alpha: 0.78),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Text(
              state.message,
              key: ValueKey(state.message),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.56),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
