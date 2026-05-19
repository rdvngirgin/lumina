import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_route_observer.dart';
import '../core/game_state.dart';
import '../widgets/level_node.dart';
import '../widgets/game_button.dart';
import '../widgets/level_selection_modal.dart';

/// [calculateMapNodePosition] ve harita yüksekliği aynı faktörü kullanmalı; aksi halde
/// yol çizgisi ile level düğümleri dikeyde kayar (pixel/alignment sorunu).
const double kMapLevelCycleHeightFactor = 2.1;

// Helper function for coordinate calculation (Shared between Widget and Painter)
Offset calculateMapNodePosition(int level, double screenWidth, double spacing) {
  int cycleIndex = (level - 1) % 8;
  final double cycleHeight = spacing * kMapLevelCycleHeightFactor;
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

/// Keskin çizim: yarım logical px kayması raster bulanıklığı ve ince çizgi titreşimini artırır.
double _snapLogicalToDevicePixels(BuildContext context, double logical) {
  final dpr = MediaQuery.devicePixelRatioOf(context);
  return (logical * dpr).round() / dpr;
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with RouteAware {
  final ScrollController _scrollController = ScrollController();
  final double _levelSpacing = 200.0;
  final int _totalLevels = 500;
  /// Height of the peach header bar below the status bar (see [_buildPeachHeader]).
  static const double _peachHeaderBarHeight = 100;
  /// How far the level title sits above the header bottom edge (so it overlaps the header curve).
  static const double _levelTitleHeaderOverlap = 48;
  /// Alt başlat butonu + margin — kaydırmada görünür orta bant hesabı için.
  static const double _mapBottomClearance = 130;

  bool _routeAwareSubscribed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentLevel(animated: false));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_routeAwareSubscribed) {
      final route = ModalRoute.of(context);
      if (route is PageRoute) {
        appRouteObserver.subscribe(this, route);
        _routeAwareSubscribed = true;
      }
    }
  }

  /// Oyundan veya başka üst sayfadan dönünce güncel [GameState.currentLevel] ortada görünsün.
  @override
  void didPopNext() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToCurrentLevel(animated: true);
    });
  }

  void _scrollToCurrentLevel({required bool animated}) {
    if (!mounted) return;
    void apply() {
      if (!mounted || !_scrollController.hasClients) return;
      final gameState = context.read<GameState>();
      final mq = MediaQuery.of(context);
      final w = mq.size.width;
      final h = mq.size.height;
      final pos = calculateMapNodePosition(
        gameState.currentLevel,
        w,
        _levelSpacing,
      );
      // Üst şeftali header + başlık bandı altında kalan görünür harita alanının dikey ortası
      final topBand = mq.padding.top + _peachHeaderBarHeight;
      final visibleCenterY = topBand + (h - topBand - _mapBottomClearance) / 2;
      double target = pos.dy - visibleCenterY;
      final maxExtent = _scrollController.position.maxScrollExtent;
      target = target.clamp(0.0, maxExtent);
      if (animated) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic,
        );
      } else {
        _scrollController.jumpTo(target);
      }
    }

    if (_scrollController.hasClients) {
      apply();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_scrollController.hasClients) {
          apply();
        } else {
          // İlk karede henüz layout yoksa bir kez daha dene
          WidgetsBinding.instance.addPostFrameCallback((_) => apply());
        }
      });
    }
  }

  @override
  void dispose() {
    if (_routeAwareSubscribed) {
      appRouteObserver.unsubscribe(this);
    }
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();
    final size = MediaQuery.of(context).size;
    // Calculate max Y based on Level 500 position (must match [calculateMapNodePosition])
    final double cycleHeight = _levelSpacing * kMapLevelCycleHeightFactor;
    final double lastRowBase = ((_totalLevels - 1) ~/ 8) * cycleHeight + 250;
    // Level 500 is at cycleIndex 3, which has yOffset = 100
    final double mapHeight = lastRowBase + 100 + 400; // 400 for bottom padding to clear the "BAŞLAT" button

    return Scaffold(
      backgroundColor: const Color(0xFF8DCE5A),
      body: Stack(
        children: [
          SingleChildScrollView(
            controller: _scrollController,
            child: SizedBox(
              height: mapHeight,
              width: size.width,
              child: Stack(
                children: [
                  // Grass + forest scenery, split into chunks so each chunk
                  // becomes its own raster-cached layer (offscreen chunks
                  // don't re-render on scroll).
                  ..._buildSceneryChunks(size.width, mapHeight),

                  // Road layer, chunked the same way.
                  ..._buildRoadChunks(size.width, mapHeight),

                  // Level nodes — only visible ones rebuilt on scroll, scoped
                  // via AnimatedBuilder so the rest of the tree stays stable.
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _scrollController,
                      builder: (context, _) {
                        final double scrollPos = _scrollController.hasClients
                            ? _scrollController.offset
                            : 0.0;
                        final double viewportH =
                            MediaQuery.of(context).size.height;
                        final double yMin = scrollPos - 200;
                        final double yMax = scrollPos + viewportH + 200;

                        final List<Widget> visible = [];
                        for (int level = 1; level <= _totalLevels; level++) {
                          final pos = calculateMapNodePosition(
                              level, size.width, _levelSpacing);
                          if (pos.dy < yMin || pos.dy > yMax) continue;

                          final bool isActive =
                              level == gameState.currentLevel;
                          // [LevelNode] 96×96; yol koordinatı düğüm merkezine yakın — kMapAnchorHalf ile hizala.
                          final double left = _snapLogicalToDevicePixels(
                            context,
                            pos.dx - LevelNode.kMapAnchorHalf,
                          );
                          final double top = _snapLogicalToDevicePixels(
                            context,
                            pos.dy -
                                (isActive
                                    ? LevelNode.kMapAnchorActiveTopInset
                                    : LevelNode.kMapAnchorHalf),
                          );
                          visible.add(Positioned(
                            left: left,
                            top: top,
                            child: LevelNode(
                              level: level,
                              isUnlocked: level <= gameState.currentLevel,
                              stars: gameState.getLevelStars(level),
                              onTap: () {
                                LevelSelectionModal.show(context, level);
                              },
                            ),
                          ));
                        }
                        return Stack(clipBehavior: Clip.none, children: visible);
                      },
                    ),
                  ),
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

  /// Chunk size for cached background layers. Smaller chunks stay under GPU
  /// texture-size caps and let offscreen chunks be dropped from the raster
  /// cache without impacting the visible viewport.
  static const double _kChunkHeight = 1400.0;

  List<Widget> _buildSceneryChunks(double width, double mapHeight) {
    final int chunks = (mapHeight / _kChunkHeight).ceil();
    return List.generate(chunks, (i) {
      final double top = i * _kChunkHeight;
      final double h = min(_kChunkHeight, mapHeight - top);
      return Positioned(
        left: 0,
        top: top,
        width: width,
        height: h,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(width, h),
            painter: ForestSceneryChunkPainter(
              totalLevels: _totalLevels,
              levelSpacing: _levelSpacing,
              startY: top,
              chunkHeight: h,
            ),
          ),
        ),
      );
    });
  }

  List<Widget> _buildRoadChunks(double width, double mapHeight) {
    final int chunks = (mapHeight / _kChunkHeight).ceil();
    return List.generate(chunks, (i) {
      final double top = i * _kChunkHeight;
      final double h = min(_kChunkHeight, mapHeight - top);
      return Positioned(
        left: 0,
        top: top,
        width: width,
        height: h,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(width, h),
            painter: RoadChunkPainter(
              totalLevels: _totalLevels,
              levelSpacing: _levelSpacing,
              startY: top,
              chunkHeight: h,
            ),
          ),
        ),
      );
    });
  }

  Widget _buildPeachHeader(BuildContext context) {
    final gameState = context.watch<GameState>();
    final double safeTopPadding = MediaQuery.of(context).padding.top;
    
    return Container(
      height: _peachHeaderBarHeight + safeTopPadding,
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

/// Paints the winding dirt path for a single vertical chunk of the map.
/// Only segments whose start or end Y intersects [startY, startY+chunkHeight]
/// (with a margin) are emitted, keeping each chunk's raster size bounded.
class RoadChunkPainter extends CustomPainter {
  final int totalLevels;
  final double levelSpacing;
  final double startY;
  final double chunkHeight;

  RoadChunkPainter({
    required this.totalLevels,
    required this.levelSpacing,
    required this.startY,
    required this.chunkHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (totalLevels < 1) return;

    // Map world-space coordinates into chunk-local coordinates.
    canvas.translate(0, -startY);

    final double yMin = startY - 200;
    final double yMax = startY + chunkHeight + 200;

    final path = Path();
    Offset p0 = calculateMapNodePosition(1, size.width, levelSpacing);
    bool started = false;

    for (int i = 1; i < totalLevels; i++) {
      final Offset p1 =
          calculateMapNodePosition(i + 1, size.width, levelSpacing);

      final double segMinY = min(p0.dy, p1.dy);
      final double segMaxY = max(p0.dy, p1.dy);
      if (segMaxY >= yMin && segMinY <= yMax) {
        if (!started) {
          path.moveTo(p0.dx, p0.dy);
          started = true;
        }
        final Offset mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
        path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
      } else if (started) {
        // No more relevant segments for this chunk.
        break;
      }
      p0 = p1;
    }
    if (started) {
      path.lineTo(p0.dx, p0.dy);
    }

    // Soft drop shadow under the dirt path
    final Paint roadShadow = Paint()
      ..color = const Color(0x552E1A05)
      ..strokeWidth = 86
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    // Dark dirt edge
    final Paint roadEdge = Paint()
      ..color = const Color(0xFF5A3A1E)
      ..strokeWidth = 82
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Main dirt tone
    final Paint roadBase = Paint()
      ..color = const Color(0xFF8B5A2B)
      ..strokeWidth = 72
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Lighter top dirt highlight
    final Paint roadInner = Paint()
      ..color = const Color(0xFFB57A44)
      ..strokeWidth = 58
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.save();
    canvas.translate(2, 6);
    canvas.drawPath(path, roadShadow);
    canvas.restore();

    canvas.drawPath(path, roadEdge);
    canvas.drawPath(path, roadBase);
    canvas.drawPath(path, roadInner);
  }

  @override
  bool shouldRepaint(covariant RoadChunkPainter old) =>
      old.totalLevels != totalLevels ||
      old.levelSpacing != levelSpacing ||
      old.startY != startY ||
      old.chunkHeight != chunkHeight;
}

/// Paints one vertical chunk of the grassy forest scenery (grass base plus
/// deterministic trees/bushes/flowers/ponds around levels inside this chunk).
class ForestSceneryChunkPainter extends CustomPainter {
  final int totalLevels;
  final double levelSpacing;
  final double startY;
  final double chunkHeight;

  ForestSceneryChunkPainter({
    required this.totalLevels,
    required this.levelSpacing,
    required this.startY,
    required this.chunkHeight,
  });

  static const double _roadClearance = 80.0;

  @override
  void paint(Canvas canvas, Size size) {
    // Flat grass base — single color so chunk seams are invisible.
    final Rect full = Offset.zero & size;
    final Paint grass = Paint()..color = const Color(0xFF8DCE5A);
    canvas.drawRect(full, grass);

    // Stable per-chunk texture specks (seed tied to startY so the pattern is
    // stable across chunks but doesn't repeat visually).
    final Paint speck = Paint()..color = const Color(0x33FFFFFF);
    final rndTex = Random(7 + startY.toInt());
    final int speckCount = (size.height / 40).ceil() * 8;
    for (int i = 0; i < speckCount; i++) {
      final dx = rndTex.nextDouble() * size.width;
      final dy = rndTex.nextDouble() * size.height;
      canvas.drawCircle(Offset(dx, dy), 1.2, speck);
    }

    // Switch into world coordinates so decorations can be placed using the
    // same Y values as the level nodes.
    canvas.translate(0, -startY);

    final double yMin = startY - 120;
    final double yMax = startY + chunkHeight + 120;

    for (int level = 1; level <= totalLevels; level++) {
      final Offset p =
          calculateMapNodePosition(level, size.width, levelSpacing);
      if (p.dy < yMin - levelSpacing || p.dy > yMax + levelSpacing) continue;

      final rnd = Random(level * 9973);

      // Pond every ~16 levels on alternating sides.
      if (level % 16 == 5) {
        final bool left = ((level ~/ 16) % 2) == 0;
        final double cx = left ? 70 : size.width - 70;
        final double cy = p.dy + 40;
        if ((cx - p.dx).abs() > _roadClearance &&
            cy >= yMin &&
            cy <= yMax) {
          _drawPond(canvas, Offset(cx, cy));
        }
      }

      final int count = 2 + rnd.nextInt(2);
      for (int k = 0; k < count; k++) {
        final double dx = (rnd.nextDouble() * size.width);
        final double dy = p.dy +
            (rnd.nextDouble() * levelSpacing * 0.9 -
                levelSpacing * 0.2);
        if (dy < yMin || dy > yMax) continue;
        if ((dx - p.dx).abs() < _roadClearance) continue;
        final int kind = rnd.nextInt(10);
        if (kind < 3) {
          _drawTree(canvas, Offset(dx, dy), 26 + rnd.nextDouble() * 14);
        } else if (kind < 6) {
          _drawBush(canvas, Offset(dx, dy), 18 + rnd.nextDouble() * 10);
        } else {
          _drawFlower(canvas, Offset(dx, dy), rnd);
        }
      }
    }
  }

  void _drawTree(Canvas canvas, Offset pos, double r) {
    // Trunk
    final Paint trunk = Paint()..color = const Color(0xFF6B4423);
    final Rect trunkRect = Rect.fromCenter(
      center: Offset(pos.dx, pos.dy + r * 0.55),
      width: r * 0.35,
      height: r * 0.8,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(trunkRect, const Radius.circular(4)),
      trunk,
    );

    // Shadow blob
    final Paint shadow = Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(Offset(pos.dx + 3, pos.dy + r * 0.25), r, shadow);

    // Foliage — three overlapping circles
    final Paint leaves = Paint()..color = const Color(0xFF3FA540);
    final Paint leavesLight = Paint()..color = const Color(0xFF64C766);
    canvas.drawCircle(Offset(pos.dx - r * 0.55, pos.dy), r * 0.85, leaves);
    canvas.drawCircle(Offset(pos.dx + r * 0.55, pos.dy), r * 0.85, leaves);
    canvas.drawCircle(Offset(pos.dx, pos.dy - r * 0.4), r * 0.95, leavesLight);

    // Tiny red berries
    final Paint berry = Paint()..color = const Color(0xFFD94242);
    canvas.drawCircle(Offset(pos.dx - r * 0.3, pos.dy - r * 0.15), 2.2, berry);
    canvas.drawCircle(Offset(pos.dx + r * 0.25, pos.dy - r * 0.55), 2.2, berry);
    canvas.drawCircle(Offset(pos.dx + r * 0.6, pos.dy + r * 0.1), 2.2, berry);
  }

  void _drawBush(Canvas canvas, Offset pos, double r) {
    final Paint shadow = Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawOval(
      Rect.fromCenter(center: pos.translate(2, 4), width: r * 2.2, height: r * 1.1),
      shadow,
    );

    final Paint body = Paint()..color = const Color(0xFF4DB651);
    final Paint highlight = Paint()..color = const Color(0xFF7CD77F);
    canvas.drawCircle(pos.translate(-r * 0.6, 0), r * 0.7, body);
    canvas.drawCircle(pos.translate(r * 0.6, 0), r * 0.7, body);
    canvas.drawCircle(pos.translate(0, -r * 0.2), r * 0.85, highlight);

    final Paint berry = Paint()..color = const Color(0xFFD94242);
    canvas.drawCircle(pos.translate(-r * 0.2, -r * 0.1), 2.0, berry);
    canvas.drawCircle(pos.translate(r * 0.25, r * 0.05), 2.0, berry);
  }

  void _drawFlower(Canvas canvas, Offset pos, Random rnd) {
    final Paint petals = Paint()..color = Colors.white;
    final Paint center = Paint()..color = const Color(0xFFFFD93D);
    const double petalR = 2.5;
    for (int i = 0; i < 5; i++) {
      final a = (i / 5) * 2 * pi;
      canvas.drawCircle(
        Offset(pos.dx + cos(a) * 3, pos.dy + sin(a) * 3),
        petalR,
        petals,
      );
    }
    canvas.drawCircle(pos, 2.0, center);
  }

  void _drawPond(Canvas canvas, Offset pos) {
    final Paint shadow = Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawOval(
      Rect.fromCenter(center: pos.translate(2, 5), width: 180, height: 120),
      shadow,
    );

    final Paint water = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF9FDCFF), Color(0xFF5FB7EE)],
      ).createShader(Rect.fromCenter(center: pos, width: 180, height: 120));
    canvas.drawOval(
      Rect.fromCenter(center: pos, width: 180, height: 120),
      water,
    );

    final Paint rim = Paint()
      ..color = const Color(0xFF3E8AB8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawOval(
      Rect.fromCenter(center: pos, width: 180, height: 120),
      rim,
    );

    // Ripples
    final Paint ripple = Paint()
      ..color = Colors.white.withOpacity(0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawArc(
      Rect.fromCenter(center: pos.translate(-20, -10), width: 40, height: 14),
      0.2,
      2.6,
      false,
      ripple,
    );
    canvas.drawArc(
      Rect.fromCenter(center: pos.translate(30, 15), width: 30, height: 10),
      0.2,
      2.6,
      false,
      ripple,
    );
  }

  @override
  bool shouldRepaint(covariant ForestSceneryChunkPainter old) =>
      old.totalLevels != totalLevels ||
      old.levelSpacing != levelSpacing ||
      old.startY != startY ||
      old.chunkHeight != chunkHeight;
}
