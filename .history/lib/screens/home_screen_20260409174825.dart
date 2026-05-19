import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../widgets/game_button.dart';
import '../widgets/top_bar.dart';
import '../widgets/floating_particles.dart';
import '../widgets/boost_dialog.dart';
import '../widgets/store_sheet.dart';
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
          // Layer 1: Deep Background
          Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/images/bg_level_map_premium.png'),
                fit: BoxFit.cover,
              ),
            ),
          ),
          
          // Layer 2: Gradient Overlay for Depth
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withOpacity(0.6),
                  Colors.purple.withOpacity(0.4),
                  Colors.transparent,
                  Colors.blue.withOpacity(0.4),
                  Colors.black.withOpacity(0.6),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),

          // Layer 3: Floating Particles
          const FloatingParticles(),

          // Layer 4: UI Content
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: [
                const TopBar(),
                
                const Spacer(flex: 1),

                // Title Area
                _buildTitle(gameState),
                
                const Spacer(flex: 2),

                // Action Deck (Dashboard)
                _buildActionDeck(context, gameState),
                
                const Spacer(flex: 1),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitle(GameState gameState) {
    return Column(
      children: [
        Text(
          'LUMINA',
          style: TextStyle(
            fontFamily: 'SuperAdorable',
            fontSize: 115, // Increased from 72
            height: 0.8,
            color: Colors.white,
            shadows: [
              const Shadow(color: Colors.purple, offset: Offset(0, 4), blurRadius: 10),
              Shadow(color: Colors.blue.withOpacity(0.5), offset: const Offset(0, 8), blurRadius: 20),
            ],
          ),
        ).animate().fadeIn(duration: 800.ms).slideY(begin: -0.2, end: 0),
        Text(
          'PUZZLE',
          style: TextStyle(
            fontFamily: 'SuperAdorable',
            fontSize: 90, // Increased from 48
            color: Colors.amberAccent,
            shadows: [
              const Shadow(color: Colors.orange, offset: Offset(0, 2), blurRadius: 4),
              Shadow(color: Colors.black.withOpacity(0.3), offset: const Offset(0, 4), blurRadius: 8),
            ],
          ),
        ).animate().fadeIn(delay: 400.ms, duration: 800.ms).slideY(begin: 0.2, end: 0),
      ],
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
            width: 320,
            height: 120,
            enableShine: true,
            child: Text(
              gameState.translate('play'),
              style: const TextStyle(
                fontSize: 64,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 2,
                shadows: [Shadow(color: Colors.black38, blurRadius: 5, offset: Offset(0, 3))],
              ),
            ),
          ).animate().scale(delay: 800.ms, duration: 600.ms, curve: Curves.elasticOut),
          
          const SizedBox(height: 15),

          // Secondary Buttons Row
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildSmallAction(
                onPressed: () => StoreSheet.show(context),
                label: gameState.translate('store'),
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
      width: 200, // Increased to fit text
      height: 64,
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 32,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }
}
