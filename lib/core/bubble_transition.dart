import 'dart:math';
import 'package:flutter/material.dart';

/// Page route that transitions with a wave of translucent bubbles (same
/// fixed sizes as [FloatingParticles]). Bubbles fade in from the bottom of
/// the screen upward, blanket the viewport, then fade out smoothly to
/// reveal the new page.
class BubbleTransition extends PageRouteBuilder {
  final Widget page;

  BubbleTransition({required this.page})
      : super(
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionDuration: const Duration(milliseconds: 1100),
          reverseTransitionDuration: const Duration(milliseconds: 800),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return Stack(
              children: [
                child,
                _BubbleOverlay(animation: animation),
              ],
            );
          },
        );
}

class _BubbleOverlay extends AnimatedWidget {
  const _BubbleOverlay({required Animation<double> animation})
      : super(listenable: animation);

  @override
  Widget build(BuildContext context) {
    final animation = listenable as Animation<double>;
    if (animation.status == AnimationStatus.completed ||
        animation.status == AnimationStatus.dismissed) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _BottomUpBubblePainter(progress: animation.value),
      ),
    );
  }
}

class _BottomUpBubblePainter extends CustomPainter {
  final double progress;
  static final List<_Bubble> _cachedBubbles = _generateBubbles(seed: 7);

  _BottomUpBubblePainter({required this.progress});

  /// Portion of the transition used to bring bubbles in (0 → fillEnd).
  /// The remaining [1 - fillEnd] portion is the smooth global fade-out.
  static const double _fillEnd = 0.65;
  static const double _fadeDuration = 1.0 - _fillEnd;
  static const double _perBubbleFadeIn = 0.15;

  static List<_Bubble> _generateBubbles({required int seed}) {
    final random = Random(seed);
    return List.generate(180, (i) {
      final double relY = random.nextDouble();
      // Delay grows as the bubble's Y gets higher (i.e. smaller relY). A
      // small horizontal jitter keeps the wave front organic instead of a
      // hard horizontal line.
      final double jitter = (random.nextDouble() - 0.5) * 0.08;
      final double delay =
          ((1.0 - relY) + jitter).clamp(0.0, 1.0) * (_fillEnd - _perBubbleFadeIn);

      return _Bubble(
        relX: random.nextDouble(),
        relY: relY,
        size: 5 + random.nextDouble() * 20,
        baseOpacity: 0.35 + random.nextDouble() * 0.45,
        delay: delay,
      );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Global fade-out multiplier: 1.0 during the fill phase, easing to 0 as
    // progress moves from _fillEnd → 1.0. Smoothstep curve so the ending
    // doesn't snap.
    double globalFade;
    if (progress <= _fillEnd) {
      globalFade = 1.0;
    } else {
      final double t = ((progress - _fillEnd) / _fadeDuration).clamp(0.0, 1.0);
      globalFade = 1.0 - _smoothstep(t);
    }

    if (globalFade <= 0) return;

    for (final b in _cachedBubbles) {
      if (progress < b.delay) continue;

      // Per-bubble fade-in from its delay over [_perBubbleFadeIn].
      double localIn = ((progress - b.delay) / _perBubbleFadeIn).clamp(0.0, 1.0);
      localIn = _smoothstep(localIn);

      final double opacity =
          (b.baseOpacity * localIn * globalFade).clamp(0.0, 1.0);
      if (opacity < 0.01) continue;

      final Offset center = Offset(b.relX * size.width, b.relY * size.height);

      // Glossy white body — identical recipe to FloatingParticles.
      final Paint body = Paint()
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: [
            Colors.white.withOpacity(opacity),
            Colors.white.withOpacity(opacity * 0.4),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: b.size));
      canvas.drawCircle(center, b.size, body);

      final Paint rim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withOpacity(opacity * 0.85);
      canvas.drawCircle(center, b.size, rim);
    }
  }

  double _smoothstep(double x) {
    final double t = x.clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  @override
  bool shouldRepaint(covariant _BottomUpBubblePainter old) =>
      old.progress != progress;
}

class _Bubble {
  final double relX;
  final double relY;
  final double size;
  final double baseOpacity;
  final double delay;

  _Bubble({
    required this.relX,
    required this.relY,
    required this.size,
    required this.baseOpacity,
    required this.delay,
  });
}
