import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/game_state.dart';
import 'level_selection_modal.dart';

class LevelNode extends StatelessWidget {
  /// Half of layout width for [Positioned] so node center matches path coordinates.
  static const double kMapAnchorHalf = 48.0;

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

  /// Dome color pair [top, bottom] cycling in groups of 3 like Saga games.
  static List<Color> _domeColors(int level) {
    const palette = <List<Color>>[
      [Color(0xFFFF8A3D), Color(0xFFD94E14)], // orange
      [Color(0xFFFF7FBE), Color(0xFFC72E7C)], // pink
      [Color(0xFFB072FF), Color(0xFF6A36D6)], // purple
      [Color(0xFF5EB9FF), Color(0xFF1E6FCC)], // blue
      [Color(0xFF5ED9A3), Color(0xFF1E8A5A)], // teal
    ];
    final group = ((level - 1) ~/ 3) % palette.length;
    return palette[group];
  }

  static const List<Color> _activeDomeColors = [
    Color(0xFFFFF176),
    Color(0xFFFFC107),
  ];

  @override
  Widget build(BuildContext context) {
    final gameState = context.watch<GameState>();
    final bool isCurrent = isUnlocked && level == gameState.currentLevel;

    final Widget pedestal = _buildPedestal(isCurrent);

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
        scale: isCurrent ? 1.0 : 0.88,
        child: isCurrent
            ? pedestal
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scale(
                  begin: const Offset(1, 1),
                  end: const Offset(1.06, 0.96),
                  duration: 1500.ms,
                  curve: Curves.easeInOutSine,
                )
            : pedestal,
      ),
    );
  }

  Widget _buildPedestal(bool isCurrent) {
    final List<Color> domeColors = isUnlocked
        ? (isCurrent ? _activeDomeColors : _domeColors(level))
        : const [Color(0xFFBFC9D1), Color(0xFF7A8A95)];

    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Dome shadow (soft floor shadow beneath the button)
          Positioned(
            bottom: 6,
            child: Container(
              width: 74,
              height: 14,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                color: Colors.black.withOpacity(0.22),
              ),
            ),
          ),

          // Main colored glossy dome (circle for a cleaner bubble look)
          Positioned(
            bottom: 10,
            child: Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: domeColors,
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                border: Border.all(
                  color: isCurrent
                      ? Colors.white
                      : Colors.white.withOpacity(0.7),
                  width: isCurrent ? 4 : 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: domeColors.last.withOpacity(0.5),
                    blurRadius: isCurrent ? 16 : 10,
                    offset: const Offset(0, 4),
                  ),
                  if (isCurrent)
                    BoxShadow(
                      color: Colors.white.withOpacity(0.6),
                      blurRadius: 18,
                      spreadRadius: 1,
                    ),
                ],
              ),
              alignment: Alignment.center,
              child: isUnlocked
                  ? Text(
                      level.toString(),
                      style: TextStyle(
                        fontFamily: 'SuperAdorable',
                        color: isCurrent
                            ? const Color(0xFF5D4037)
                            : Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        shadows: const [
                          Shadow(
                            color: Colors.black38,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    )
                  : Image.asset(
                      'assets/images/item_lock.webp',
                      width: 40,
                      opacity: const AlwaysStoppedAnimation(0.85),
                    ),
            ),
          ),

          // Glossy highlight on top of the dome
          Positioned(
            bottom: 62,
            child: Container(
              width: 38,
              height: 12,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withOpacity(0.75),
                    Colors.white.withOpacity(0.0),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),

          // Stars overlay ABOVE the dome. Layout depends on how many stars
          // the player actually earned (1, 2 or 3). Only shown for
          // played/unlocked non-current levels.
          if (isUnlocked && !isCurrent && stars > 0) _buildStarRow(),
        ],
      ),
    );
  }

  Widget _buildStarRow() {
    const double outerSize = 36;
    const double middleSize = 48;

    late final Widget cluster;
    if (stars >= 3) {
      // Middle bigger + raised, outer stars flank it at equal height.
      cluster = SizedBox(
        width: 68,
        height: 28,
        child: Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -10,
              top: 14,
              child: Transform.rotate(
                angle: -0.6,
                child: _buildSingleStar(outerSize, earned: true),
              ),
            ),
            Positioned(
              right: -10,
              top: 14,
              child: Transform.rotate(
                angle: 0.6,
                child: _buildSingleStar(outerSize, earned: true),
              ),
            ),
            Positioned(
              top: 0,
              child: _buildSingleStar(middleSize, earned: true),
            ),
          ],
        ),
      );
    } else if (stars == 2) {
      // İki yıldız: asset şeffaf boşluğu Row'da fazla aralık yaratıyordu; Stack ile sıkı.
      const double gap = 2;
      const double clusterW = outerSize + gap + outerSize;
      cluster = SizedBox(
        width: clusterW - 10,
        height: outerSize + 4,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: _buildSingleStar(outerSize, earned: true),
            ),
            Positioned(
              left: outerSize + gap,
              top: 0,
              child: _buildSingleStar(outerSize, earned: true),
            ),
          ],
        ),
      );
    } else {
      // Single star, centered and slightly bigger.
      cluster = _buildSingleStar(outerSize, earned: true);
    }

    return Positioned(top: -14, child: cluster);
  }

  Widget _buildSingleStar(double size, {required bool earned}) {
    final Widget star = Image.asset(
      'assets/images/item_star.webp',
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
    if (earned) return SizedBox(width: size, height: size, child: star);
    // Desaturate for unearned slot to match the grey stars in the reference.
    return SizedBox(
      width: size,
      height: size,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 0.75, 0,
        ]),
        child: star,
      ),
    );
  }
}
