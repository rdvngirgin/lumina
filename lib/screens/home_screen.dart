import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../widgets/game_button.dart';
import '../widgets/top_bar.dart';
import '../widgets/settings_modal.dart';
import '../widgets/floating_particles.dart';
import '../core/game_state.dart';
import 'map_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/images/home.png'),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),

          const Positioned.fill(
            child: IgnorePointer(
              child: FloatingParticles(count: 22),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  const TopBar(),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildActionDeck(context, gameState),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionDeck(BuildContext context, GameState gameState) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Play Button
          GameButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const MapScreen()),
              );
            },
            imagePath: 'assets/images/play.webp',
            width: 240,
            height: 88,
            enableShine: true,
            child: Text(
              gameState.translate('play'),
              style: const TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 1.5,
                shadows: [Shadow(color: Colors.black38, blurRadius: 5, offset: Offset(0, 3))],
              ),
            ),
          ).animate().scale(delay: 600.ms, duration: 500.ms, curve: Curves.elasticOut),
          
          const SizedBox(height: 12),

          // Secondary Buttons Row
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildSmallAction(
                onPressed: () => SettingsModal.show(context),
                label: gameState.translate('settings'),
              ),
            ],
          ).animate().fadeIn(delay: 1.seconds),
        ],
      ),
    ).animate().slideY(begin: 0.5, end: 0, duration: 800.ms, curve: Curves.easeOutBack);
  }

  Widget _buildSmallAction({required VoidCallback onPressed, required String label}) {
    return GameButton(
      onPressed: onPressed,
      imagePath: 'assets/images/bg.png',
      width: 148,
      height: 50,
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 22,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
