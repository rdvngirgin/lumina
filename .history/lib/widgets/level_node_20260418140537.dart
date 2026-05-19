import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/game_state.dart';
import 'level_selection_modal.dart';

class LevelNode extends StatelessWidget {
  final int level;
  final bool isUnlocked;
  final int stars;
  final VoidCallback onTap;

  const LevelNode({
    super.key,
    required this.level,
    required this.isUnlocked,
    required this.stars,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();
    final bool isCurrent = isUnlocked && level == gameState.currentLevel;

    return GestureDetector(
      onTap: isUnlocked 
        ? () {
            if (isCurrent) {
              LevelSelectionModal.show(context, level);
            } else {
              onTap();
            }
          }
        : null,
      child: Transform.scale(
        scale: isCurrent ? 1.15 : 0.85,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildPedestal(isCurrent)
                .animate(target: isCurrent ? 1 : 0, onPlay: (c) => c.repeat(reverse: true))
                .scale(begin: const Offset(1, 1), end: const Offset(1.05, 0.95), duration: 1500.ms, curve: Curves.easeInOutSine)
                .moveY(begin: 0, end: 0, duration: 2.seconds, curve: Curves.easeInOutSine),
          ],
        ),
      ),
    );
  }

  Widget _buildPedestal(bool isCurrent) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none, // Allow large stars to overflow
      children: [
        // 1. Bottom Base (The Metal Ring)
        Container(
          width: 95,
          height: 95,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: isUnlocked 
                ? (isCurrent ? [const Color(0xFFFFD700), const Color(0xFFB8860B)] : [const Color(0xFF81C784), const Color(0xFF2E7D32)])
                : [const Color(0xFF90A4AE), const Color(0xFF455A64)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.25), // Softer shadow
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
        ),

        // 2. Inner Rim (For depth)
        Container(
          width: 82,
          height: 82,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withOpacity(0.2),
          ),
        ),

        // 3. Main Colored Dome (The "Button")
        Container(
          width: 78,
          height: 78,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: isUnlocked
                  ? (isCurrent ? [const Color(0xFFFFF176), const Color(0xFFFFD600)] : [const Color(0xFFAED581), const Color(0xFF558B2F)])
                  : [const Color(0xFFCFD8DC), const Color(0xFF78909C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: Colors.white.withOpacity(0.4), width: 3),
          ),
          alignment: Alignment.center,
          child: isUnlocked
              ? Text(
                  level.toString(),
                  style: TextStyle(
                    fontFamily: 'SuperAdorable',
                    color: isCurrent ? const Color(0xFF5D4037) : Colors.white,
                    fontSize: 38,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      Shadow(color: Colors.black38, blurRadius: 4, offset: const Offset(0, 2))
                    ],
                  ),
                )
              : Image.asset('assets/images/item_lock.webp', width: 42, opacity: const AlwaysStoppedAnimation(0.8)),
        ),

        // Stars overlay
        if (stars > 0)
          Positioned(
            top: -10,
            child: _buildToyStars().animate().scale(curve: Curves.bounceOut),
          ),
      ],
    );
  }

  Widget _buildToyStars() {
    return SizedBox(
      width: 130, // Slightly wider for large stars
      height: 50,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          if (stars == 3) ...[
             // Left Star
            Positioned(left: 10, bottom: 0, child: _buildSingleStar(48)),
            // Right Star
            Positioned(right: 10, bottom: 0, child: _buildSingleStar(48)),
            // Middle Star (On Top)
            Positioned(bottom: 0, child: _buildSingleStar(72)),
          ] else if (stars == 2) ...[
            // Left
            Positioned(left: 25, bottom: 4, child: _buildSingleStar(48)),
            // Right
            Positioned(right: 25, bottom: 4, child: _buildSingleStar(48)),
          ] else if (stars == 1) ...[
            Positioned(bottom: 4, child: _buildSingleStar(72)),
          ],
        ],
      ),
    );
  }

  Widget _buildSingleStar(double size) {
    return SizedBox(
      width: size,
      child: Image.asset(
        'assets/images/item_star.webp',
        fit: BoxFit.contain,
      ),
    );
  }
}
