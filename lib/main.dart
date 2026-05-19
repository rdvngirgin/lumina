import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/app_route_observer.dart';
import 'core/game_state.dart';
import 'core/sound_service.dart';
import 'core/ad_service.dart';
import 'screens/splash_screen.dart';
import 'theme/game_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize AdMob
  await AdService.instance.initialize();
  
  // Enable Full Screen Immersive Mode
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  
  // Set System UI to transparent to allow drawing under notch
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  
  final sound = SoundService();
  // Tam ekran reklamlar (interstitial/rewarded) gösterilirken BGM duraklasın.
  AdService.instance.onFullScreenAdStart = () => sound.duckBgmHold();
  AdService.instance.onFullScreenAdEnd = () => sound.releaseBgmHold();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => GameState()),
        Provider<SoundService>(create: (_) => sound),
      ],
      child: const LuminaGame(),
    ),
  );
}

class LuminaGame extends StatelessWidget {
  const LuminaGame({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lumina Puzzle',
      debugShowCheckedModeBanner: false,
      theme: GameTheme.lightTheme,
      navigatorObservers: [appRouteObserver],
      home: const SplashScreen(),
    );
  }
}
