import 'package:flutter/material.dart';
import 'dart:math';

class FloatingParticles extends StatefulWidget {
  final int count;
  const FloatingParticles({super.key, this.count = 20});

  @override
  State<FloatingParticles> createState() => _FloatingParticlesState();
}

class _FloatingParticlesState extends State<FloatingParticles> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final List<Bubble> _bubbles = [];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    final random = Random();
    for (int i = 0; i < widget.count; i++) {
      _bubbles.add(Bubble(
        x: random.nextDouble(),
        y: random.nextDouble(),
        size: 5 + random.nextDouble() * 20,
        speed: 0.1 + random.nextDouble() * 0.4,
        opacity: 0.2 + random.nextDouble() * 0.5,
      ));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          painter: BubblePainter(_bubbles, _controller.value),
          child: Container(),
        );
      },
    );
  }
}

class BubblePainter extends CustomPainter {
  final List<Bubble> bubbles;
  final double animationValue;
  final Random random = Random();

  BubblePainter(this.bubbles, this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    for (var bubble in bubbles) {
      // Update position
      bubble.y -= bubble.speed * 0.01;
      if (bubble.y < -0.1) {
        bubble.y = 1.1;
        bubble.x = random.nextDouble();
      }

      final center = Offset(bubble.x * size.width, bubble.y * size.height);
      
      // Paint the bubble body
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withOpacity(bubble.opacity),
            Colors.white.withOpacity(bubble.opacity * 0.4),
            Colors.transparent,
          ],
          center: const Alignment(-0.3, -0.3),
        ).createShader(Rect.fromCircle(center: center, radius: bubble.size))
        ..style = PaintingStyle.fill;

      canvas.drawCircle(center, bubble.size, paint);

      // Paint the border
      final borderPaint = Paint()
        ..color = Colors.white.withOpacity(bubble.opacity * 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      
      canvas.drawCircle(center, bubble.size, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class Bubble {
  double x;
  double y;
  double size;
  double speed;
  double opacity;

  Bubble({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.opacity,
  });
}
