import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/game_state.dart';
import '../core/sound_service.dart';

class GameButton extends StatefulWidget {
  final VoidCallback onPressed;
  final String imagePath;
  final double width;
  final double height;
  final Widget? child;
  final bool enableShine;
  final Alignment contentAlignment;

  const GameButton({
    super.key,
    required this.onPressed,
    required this.imagePath,
    this.width = 200,
    this.height = 60,
    this.child,
    this.enableShine = false,
    this.contentAlignment = Alignment.center,
  });

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> with TickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late AnimationController _shineController;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.92).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    if (widget.enableShine) {
      _startShineLoop();
    }
  }

  void _startShineLoop() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 3));
      if (mounted) {
        await _shineController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _shineController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    _controller.forward();
    final gameState = context.read<GameState>();
    if (gameState.isVibrationEnabled) {
      HapticFeedback.lightImpact();
    }
    context.read<SoundService>().isEnabled = gameState.isSoundEnabled;
    context.read<SoundService>().playClick();
  }

  void _onTapUp(TapUpDetails details) {
    _controller.reverse();
    widget.onPressed();
  }

  void _onTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: Stack(
            children: [
              // Button Image
              Container(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage(widget.imagePath),
                    fit: BoxFit.fill,
                  ),
                ),
              ),
              
              // Shine Effect
              if (widget.enableShine)
                ClipRRect(
                  borderRadius: BorderRadius.circular(widget.height / 2),
                  child: AnimatedBuilder(
                    animation: _shineController,
                    builder: (context, child) {
                      return Transform.translate(
                        offset: Offset(
                          -widget.width + (widget.width * 2 * _shineController.value),
                          0,
                        ),
                        child: Transform.rotate(
                          angle: 0.5,
                          child: Container(
                            width: 40,
                            height: widget.height * 2,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withOpacity(0.0),
                                  Colors.white.withOpacity(0.4),
                                  Colors.white.withOpacity(0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

              // Button Content
              if (widget.child != null)
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: widget.contentAlignment,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: widget.child!,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
