import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/game_state.dart';
import '../widgets/level_node.dart';
import '../widgets/game_button.dart';
import '../widgets/heart_modal.dart';
import '../widgets/level_selection_modal.dart';
import 'game_screen.dart';

// Helper function for coordinate calculation (Shared between Widget and Painter)
Offset calculateMapNodePosition(int level, double screenWidth, double spacing) {
  int cycleIndex = (level - 1) % 8;
  // Increased cycleHeight to 2.4 * spacing to ensure no overlaps between cycles (e.g. Lev 8 & 9)
  double cycleHeight = spacing * 2.1; 
  double rowBase = ((level - 1) ~/ 8) * cycleHeight + 250;
  
  double x = 0;
  double y = 0;
  
  // Organic 'Saga' coordinates with offsets to create an S-curve path
  switch(cycleIndex) {
    case 0: x = 0.20; y = 0; break;
    case 1: x = 0.45; y = -10; break;
    case 2: x = 0.70; y = 0; break;
    case 3: x = 0.88; y = 100; break;
    case 4: x = 0.75; y = 180; break;
    case 5: x = 0.45; y = 160; break;
    case 6: x = 0.20; y = 180; break;
    case 7: x = 0.12; y = 280; break;
  }
  
  return Offset(x * screenWidth, rowBase + y);
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final ScrollController _scrollController = ScrollController();
  final double _levelSpacing = 200.0;
  final int _totalLevels = 500;
  /// Height of the peach header bar below the status bar (see [_buildPeachHeader]).
  static const double _peachHeaderBarHeight = 120;
  /// How far the level title sits above the header bottom edge (so it overlaps the header curve).
  static const double _levelTitleHeaderOverlap = 48;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final gameState = context.read<GameState>();
      final pos = calculateMapNodePosition(gameState.currentLevel, MediaQuery.of(context).size.width, _levelSpacing);
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          max(0, pos.dy - 400),
          duration: const Duration(seconds: 1),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();
    final size = MediaQuery.of(context).size;
    // Calculate max Y based on Level 500 position
    final double cycleHeight = _levelSpacing * 2.4; // Updated to match calculateMapNodePosition
    final double lastRowBase = ((_totalLevels - 1) ~/ 8) * cycleHeight + 250;
    // Level 500 is at cycleIndex 3, which has yOffset = 100
    final double mapHeight = lastRowBase + 100 + 400; // 400 for bottom padding to clear the "BAŞLAT" button

    return Scaffold(
      backgroundColor: const Color(0xFFD8BFFF),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/bg_saga_pattern.png',
              fit: BoxFit.none,
              repeat: ImageRepeat.repeat,
              color: Colors.white.withOpacity(0.35),
              colorBlendMode: BlendMode.modulate,
            ),
          ),

          SingleChildScrollView(
            controller: _scrollController,
            child: SizedBox(
              height: mapHeight,
              width: size.width,
              child: Stack(
                children: [
                  // Road Layer
                  RepaintBoundary(
                    child: CustomPaint(
                      size: Size(size.width, mapHeight),
                      painter: SagaRoadPainter(
                        totalLevels: _totalLevels,
                        levelSpacing: _levelSpacing,
                      ),
                    ),
                  ),

                  // Level Nodes Layer - OPTIMIZED: Only render visible nodes
                  ...List.generate(_totalLevels, (index) {
                    int level = index + 1;
                    
                    // Skip active level here to render it separately at the end (for Z-index)
                    if (level == gameState.currentLevel) return const SizedBox.shrink();

                    final pos = calculateMapNodePosition(level, size.width, _levelSpacing);
                    
                    // Viewport filter: Only render if within visible range
                    final scrollPos = _scrollController.hasClients ? _scrollController.offset : 0.0;
                    if ((pos.dy - scrollPos).abs() > 1200) {
                      return const SizedBox.shrink();
                    }

                    return Positioned(
                      left: pos.dx - 45,
                      top: pos.dy - 45,
                      child: LevelNode(
                        level: level,
                        isUnlocked: level <= gameState.currentLevel,
                        stars: gameState.getLevelStars(level),
                        onTap: () {
                          LevelSelectionModal.show(context, level);
                        },
                      ),
                    );
                  }),

                  // 3. Active Level Node Layer (Rendered last to stay on top)
                  _buildActiveLevelNode(context, gameState, size),
                ],
              ),
            ),
          ),

          // Top Header (Peach)
          _buildPeachHeader(context),

          // Title — overlaps the bottom of the peach header (straddles the header / map boundary)
          Positioned(
            top: MediaQuery.of(context).padding.top +
                _peachHeaderBarHeight -
                _levelTitleHeaderOverlap,
            left: 0,
            right: 0,
            child: Center(
              child: Stack(
                children: [
                  Text(
                    gameState.translate('levels_title'),
                    style: TextStyle(
                      fontSize: 72,
                      fontFamily: 'SuperAdorable',
                      fontWeight: FontWeight.bold,
                      foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 8
                        ..color = const Color(0xFF9B59B6),
                    ),
                  ),
                  Text(
                    gameState.translate('levels_title'),
                    style: const TextStyle(
                      fontSize: 72,
                      fontFamily: 'SuperAdorable',
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Start Button
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: GameButton(
                onPressed: () {
                  LevelSelectionModal.show(context, gameState.currentLevel);
                },
                imagePath: 'assets/images/play.webp',
                width: 260,
                height: 85,
                child: Text(
                  gameState.translate('start_button'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'SuperAdorable',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveLevelNode(BuildContext context, GameState gameState, Size size) {
    int level = gameState.currentLevel;
    final pos = calculateMapNodePosition(level, size.width, _levelSpacing);
    
    return Positioned(
      left: pos.dx - 45,
      top: pos.dy - 35,
      child: LevelNode(
        level: level,
        isUnlocked: true,
        stars: gameState.getLevelStars(level),
        onTap: () {
          LevelSelectionModal.show(context, level);
        },
      ),
    );
  }

  Widget _buildPeachHeader(BuildContext context) {
    final gameState = context.watch<GameState>();
    final double safeTopPadding = MediaQuery.of(context).padding.top;
    
    return Container(
      height: _peachHeaderBarHeight + safeTopPadding - 10,
      width: double.infinity,
      padding: EdgeInsets.only(
        top: safeTopPadding + 10,
        left: 25,
        right: 25,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBD5),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
        border: const Border(
          bottom: BorderSide(color: Color(0xFFF5D5B5), width: 5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: double.infinity,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
          // Back Button on the Left
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 80,
              height: 48,
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/images/back.webp'),
                  fit: BoxFit.fill,
                ),
              ),
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  gameState.translate('back_button_label'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'SuperAdorable',
                  ),
                ),
              ),
            ),
          ),
          
          // Lives on the Right
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/images/item_heart.webp', width: 34),
              const SizedBox(width: 10),
              Text(
                '${gameState.lives}/5',
                style: const TextStyle(
                  color: Color(0xFFD35400),
                  fontWeight: FontWeight.bold,
                  fontSize: 26,
                  fontFamily: 'SuperAdorable',
                ),
              ),
            ],
          ),
        ],
          ),
        ),
      ),
    );
  }
}

class SagaRoadPainter extends CustomPainter {
  final int totalLevels;
  final double levelSpacing;

  SagaRoadPainter({required this.totalLevels, required this.levelSpacing});

  @override
  void paint(Canvas canvas, Size size) {
    if (totalLevels < 1) return;

    final path = Path();
    Offset p0 = calculateMapNodePosition(1, size.width, levelSpacing);
    path.moveTo(p0.dx, p0.dy);

    for (int i = 1; i < totalLevels; i++) {
        Offset p1 = calculateMapNodePosition(i + 1, size.width, levelSpacing);
        // Calculate midpoint for smooth quadratic bezier curve
        Offset mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
        
        // Use p0 as the control point and mid as the anchor
        path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
        p0 = p1;
    }
    path.lineTo(p0.dx, p0.dy);

    final roadBase = Paint()
      ..color = const Color(0xFFC7B1FF).withOpacity(0.5)
      ..strokeWidth = 72
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final roadInner = Paint()
      ..color = const Color(0xFFF0E7FF).withOpacity(0.7)
      ..strokeWidth = 60
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final centerline = Paint()
      ..color = Colors.white.withOpacity(0.9)
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, roadBase);
    canvas.drawPath(path, roadInner);
    canvas.drawPath(path, centerline);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
