import 'package:uuid/uuid.dart';

const labels = ['局数', '和了回数', '放銃回数', '副露局数'];

class Counts {
  final List<int> values;
  Counts([List<int> v = const [0, 0, 0, 0]]) : values = List.unmodifiable(v) {
    if (v.length != 4 || v.any((n) => n < 0)) {
      throw ArgumentError('Invalid counts');
    }
  }
  int operator [](int i) => values[i];
  Counts change(int i, int delta) {
    final v = [...values];
    v[i] = (v[i] + delta).clamp(0, 2147483647);
    return Counts(v);
  }

  List<String> get errors => [
    if (this[0] < 1) '局数を1以上にしてください。',
    if (this[1] + this[2] > this[0]) '和了回数と放銃回数の合計が局数を超えています。',
    if (this[3] > this[0]) '副露局数が局数を超えています。',
  ];
  String rate(int i) =>
      this[0] == 0 ? '—' : '${(100 * this[i] / this[0]).toStringAsFixed(1)}%';
  static Counts sum(Iterable<Game> games) {
    final v = [0, 0, 0, 0];
    for (final g in games) {
      for (var i = 0; i < 4; i++) {
        v[i] += g.counts[i];
      }
    }
    return Counts(v);
  }
}

class Game {
  final String id;
  final DateTime start, updated;
  final DateTime? end;
  final Counts counts;
  Game({
    required this.id,
    required this.start,
    required this.updated,
    required this.counts,
    this.end,
  });
  factory Game.create() {
    final now = DateTime.now().toUtc();
    return Game(
      id: const Uuid().v4(),
      start: now,
      updated: now,
      counts: Counts(),
    );
  }
  Game change(Counts c, {bool finish = false}) => Game(
    id: id,
    start: start,
    updated: DateTime.now().toUtc(),
    end: finish ? DateTime.now().toUtc() : end,
    counts: c,
  );
  Map<String, Object?> row() => {
    'id': id,
    'start': start.toIso8601String(),
    'updated': updated.toIso8601String(),
    'end': end?.toIso8601String(),
    'hands': counts[0],
    'wins': counts[1],
    'deals': counts[2],
    'calls': counts[3],
  };
  factory Game.fromRow(Map<String, Object?> r) => Game(
    id: r['id'] as String,
    start: DateTime.parse(r['start'] as String),
    updated: DateTime.parse(r['updated'] as String),
    end: r['end'] == null ? null : DateTime.parse(r['end'] as String),
    counts: Counts(
      ['hands', 'wins', 'deals', 'calls'].map((k) => r[k] as int).toList(),
    ),
  );
}

class AppData {
  final List<Game> games;
  final Game? active;
  final bool awake;
  AppData({List<Game> games = const [], this.active, this.awake = true})
    : games = List.unmodifiable(games);
}
