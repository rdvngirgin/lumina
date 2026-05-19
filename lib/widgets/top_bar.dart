import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/game_state.dart';
import 'store_sheet.dart';
import 'boost_dialog.dart';
import 'heart_modal.dart';

class TopBar extends StatelessWidget {
  const TopBar({super.key});

  static const double _itemWidth = 110;
  static const double _itemHeight = 64;
  static const double _iconSize = 36;

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();
    final totalBoosts =
        gameState.timeFreezeBoosts + gameState.memoryBoosts + gameState.autoMatchBoosts;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2.0, vertical: 5.0),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: SizedBox(
                width: constraints.maxWidth,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildBarButton(
                      iconPath: 'assets/images/boosts.png',
                      value: totalBoosts.toString(),
                      onTap: () => BoostDialog.show(context),
                    ),
                    _buildBarButton(
                      iconPath: 'assets/images/item_heart.webp',
                      value: gameState.lives.toString(),
                      onTap: () => HeartModal.show(context),
                    ),
                    _buildBarButton(
                      iconPath: 'assets/images/item_star.webp',
                      value: gameState.stars.toString(),
                      onTap: () => StoreSheet.show(context),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBarButton({
    required String iconPath,
    required String value,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: _itemWidth,
        height: _itemHeight,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/bg.png'),
            fit: BoxFit.fill,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(iconPath, width: _iconSize, height: _iconSize),
            const SizedBox(width: 4),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.bold,
                shadows: [Shadow(color: Colors.black45, blurRadius: 2, offset: Offset(1, 1))],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
