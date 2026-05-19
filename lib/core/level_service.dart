enum DifficultyType { normal, hard, veryHard, nightmare }

class LevelModel {
  final int id;
  final int rows;
  final int cols;
  final DifficultyType type;
  final String category; // asset prefix: animal, food, space, etc.
  final int? timeLimit; // in seconds
  final int? moveLimit;
  final bool hasTraps;

  LevelModel({
    required this.id,
    required this.rows,
    required this.cols,
    required this.type,
    required this.category,
    this.timeLimit,
    this.moveLimit,
    this.hasTraps = false,
  });
}

class LevelService {
  static const int _maxUniqueAssetsPerCategory = 10;

  /// Hafıza oyununda her hücre bir kart olmalı; tek sayıda hücre (ör. 3×3=9)
  /// `(rows*cols)~/2` çifti için 8 kart üretir ama ızgarada 9 yer kalır → sağ altta boşluk.
  /// Bu yüzden toplam hücre sayısı her zaman çift olmalı.
  static (int, int) _gridWithNoOrphanSlot(int rows, int cols) {
    final cells = rows * cols;
    final maxCells = _maxUniqueAssetsPerCategory * 2; // 10 çift = 20 kart

    // Asset havuzu sınırı: bir kategoride en fazla 20 kart üretebiliyoruz.
    // Daha büyük gridler boş slot üretmesin diye 5x4'e sabitliyoruz.
    if (cells > maxCells) return (5, 4);

    if (cells % 2 == 0) return (rows, cols);

    // 3×3 → 4×2 (8 hücre, 4 çift) — 2 sütun daha geniş kart; 2×4 yerine dikey düzen
    if (rows == 3 && cols == 3) return (4, 2);

    // 5×5 → 4×6 (24 hücre, 12 çift) — önceki 24 kart / 12 çift ile uyumlu
    if (rows == 5 && cols == 5) return (4, 6);

    // Yedek: bir sütun ekle (ör. 3×5 → çift hücre için uygun değilse genişlet)
    return (rows, cols + 1);
  }

  static LevelModel getLevel(int id) {
    int rows, cols;
    DifficultyType type = DifficultyType.normal;
    int? timeLimit;
    int? moveLimit;
    bool hasTraps = false;

    // Grid size logic
    if (id <= 20) {
      rows = (id % 2 == 0) ? 2 : 3;
      cols = (id % 2 == 0) ? 2 : 3;
    } else if (id <= 80) {
      rows = (id % 2 == 0) ? 3 : 4;
      cols = (id % 2 == 0) ? 3 : 4;
    } else if (id <= 160) {
      rows = (id % 2 == 0) ? 4 : 5;
      cols = (id % 2 == 0) ? 4 : 5;
    } else if (id <= 300) {
      rows = 5;
      cols = 5;
    } else if (id <= 420) {
      rows = (id % 2 == 0) ? 5 : 6;
      cols = (id % 2 == 0) ? 5 : 6;
    } else {
      rows = 6;
      cols = 6;
    }

    final snapped = _gridWithNoOrphanSlot(rows, cols);
    rows = snapped.$1;
    cols = snapped.$2;

    // Difficulty type logic
    if (id > 10) {
      if (id % 15 == 0) type = DifficultyType.nightmare;
      else if (id % 10 == 0) type = DifficultyType.veryHard;
      else if (id % 5 == 0) type = DifficultyType.hard;
    }

    // Constraints logic - Ensuring all levels have a baseline limit
    moveLimit = id > 100 ? (rows * cols * 2.0).toInt() : null; // Baseline: 2.0 moves per pair (only for Level 101+)
    timeLimit = (rows * cols * 8); // Baseline: 8 seconds per card (generous)

    if (type == DifficultyType.hard || type == DifficultyType.veryHard || type == DifficultyType.nightmare) {
      moveLimit = (rows * cols * 1.5).toInt();
    }
    
    if (type == DifficultyType.veryHard || type == DifficultyType.nightmare) {
      timeLimit = (rows * cols * 5); // 5 seconds per card
    }

    if (type == DifficultyType.nightmare) {
      hasTraps = true;
    }

    // Category logic — 5 kategori her bölümde farklı gelsin: 5'erli gruplar
    // halinde hepsi dönüşümlü kullanılır ve her grupta başlangıç kaydırılır
    // (deterministik; aynı id daima aynı kategoriyi verir).
    const List<String> categories = [
      'animal', 'flag', 'food', 'space', 'vehicle',
      'fruit', 'sport', 'music', 'tool', 'weather',
    ];
    final int i = id - 1;
    final int idx = (i + (i ~/ categories.length)) % categories.length;
    final String category = categories[idx];

    return LevelModel(
      id: id,
      rows: rows,
      cols: cols,
      type: type,
      category: category,
      timeLimit: timeLimit,
      moveLimit: moveLimit,
      hasTraps: hasTraps,
    );
  }
}
