import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../core/game_state.dart';
import '../core/sound_service.dart';
import '../widgets/floating_particles.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateToHome();
  }

  void _navigateToHome() async {
    final sound = context.read<SoundService>();
    sound.playBubble();
    // Kullanıcının kayıtlı ayarlarını uygula, sonra arka plan müziğini başlat.
    // Müzik kapalıysa `startBackgroundMusic` içinde sessizce skip edilir.
    final gs = context.read<GameState>();
    sound.isEnabled = gs.isSoundEnabled;
    sound.setMusicEnabled(gs.isMusicEnabled);
    sound.startBackgroundMusic();
    await Future.delayed(const Duration(seconds: 4));
    if (mounted) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const HomeScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 1000),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxLogoW = MediaQuery.sizeOf(context).width * 0.82;

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFFFFF0F7),
                  Color(0xFFFFD6E8),
                  Color(0xFFFFB3D1),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          const FloatingParticles(count: 56),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Image.asset(
                'assets/images/lumina-logo.png',
                width: maxLogoW,
                fit: BoxFit.contain,
              )
                  .animate()
                  .fadeIn(duration: 900.ms)
                  .scale(
                    begin: const Offset(0.88, 0.88),
                    end: const Offset(1, 1),
                    curve: Curves.easeOutCubic,
                    duration: 1100.ms,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
