import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/game_state.dart';
import '../core/level_service.dart';
import '../screens/game_screen.dart';
import 'game_button.dart';
import 'heart_modal.dart';

class LevelSelectionModal extends StatelessWidget {
  final int level;

  const LevelSelectionModal({super.key, required this.level});

  static void show(BuildContext context, int level) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => LevelSelectionModal(level: level),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();
    final levelData = LevelService.getLevel(level);
    final categoryName = gameState.translate('cat_${levelData.category}');
    final mq = MediaQuery.sizeOf(context);
    final modalW = min(mq.width - 32, 520.0).toDouble();
    final modalH = min(mq.height * 0.82, 580.0).toDouble();
    final playBtnW = min(modalW - 40, 280.0).toDouble();

    return Material(
      type: MaterialType.transparency,
      child: Padding(
        // game_screen AlertDialog ile aynı: insetPadding
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
        child: Center(
          child: Container(
            width: modalW,
            constraints: BoxConstraints(maxHeight: modalH),
            padding: const EdgeInsets.fromLTRB(28, 40, 28, 32),
            decoration: BoxDecoration(
              image: const DecorationImage(
                image: AssetImage('assets/images/pausebg.webp'),
                fit: BoxFit.fill,
              ),
              borderRadius: BorderRadius.circular(36),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 20,
                  spreadRadius: 4,
                ),
              ],
            ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Üst: seviye + kategori
                Column(
                  children: [
                    Text(
                      gameState.translate('level').toUpperCase(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                      ),
                    ),
                    Text(
                      '$level',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'SuperAdorable',
                        fontSize: 52,
                        color: Colors.white,
                        height: 1.05,
                        shadows: [
                          Shadow(color: Colors.black45, blurRadius: 10, offset: Offset(0, 4)),
                          Shadow(color: Colors.purpleAccent, blurRadius: 2),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.purple.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Text(
                          categoryName.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.amber,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Güçlendirici alanı
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Column(
                    children: [
                      Text(
                        gameState.translate('select_boosts').toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildBoostItem(
                              context,
                              gameState,
                              'time_freeze',
                              'time-freeze.png',
                              gameState.translate('time_freeze'),
                              gameState.timeFreezeBoosts,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildBoostItem(
                              context,
                              gameState,
                              'memory_hint',
                              'memory-hint.png',
                              gameState.translate('memory_hint'),
                              gameState.memoryBoosts,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildBoostItem(
                              context,
                              gameState,
                              'auto_match',
                              'auto-match.png',
                              gameState.translate('auto_match'),
                              gameState.autoMatchBoosts,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // Oyna — boost bloğunun hemen altında
                Center(
                  child: GameButton(
                    onPressed: () {
                      if (gameState.lives > 0) {
                        final boostsToPass = Set<String>.from(gameState.selectedBoosts);
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => GameScreen(level: level, initialBoosts: boostsToPass),
                          ),
                        );
                      } else {
                        HeartModal.show(context);
                      }
                    },
                    imagePath: 'assets/images/play.webp',
                    width: playBtnW,
                    height: 62,
                    child: Text(
                      gameState.translate('play'),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontFamily: 'SuperAdorable',
                        shadows: [
                          Shadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildBoostItem(
    BuildContext context,
    GameState gameState,
    String type,
    String iconFile,
    String label,
    int count, {
    bool isFree = false,
  }) {
    final isSelected = isFree || gameState.selectedBoosts.contains(type);
    final hasAny = isFree || count > 0;

    return GestureDetector(
      onTap: hasAny ? () => gameState.toggleBoostSelection(type) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        decoration: BoxDecoration(
          color: isSelected ? Colors.amber.withValues(alpha: 0.25) : Colors.black26,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? Colors.amber : Colors.white12,
            width: 2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Image.asset('assets/images/$iconFile', width: 40),
                if (isSelected)
                  Positioned(
                    top: -4,
                    right: -4,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(color: Colors.amber, shape: BoxShape.circle),
                      child: const Icon(Icons.check, color: Colors.white, size: 12),
                    ),
                  ),
                Positioned(
                  bottom: -2,
                  left: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: isFree ? Colors.green : Colors.purple,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                    child: Text(
                      isFree ? 'FREE' : count.toString(),
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label.split(' ').join('\n'),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  color: hasAny ? Colors.white : Colors.white38,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
