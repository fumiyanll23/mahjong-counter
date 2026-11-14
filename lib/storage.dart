import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import 'domain.dart';

abstract interface class Store {
  Future<AppData> load();
  Future<void> save(AppData data);
}

class SqliteStore implements Store {
  Database? _db;
  Future<Database> get database async => _db ??= await openDatabase(
    path.join(await getDatabasesPath(), 'mahjong_counter.db'),
    version: 1,
    onCreate: (db, version) async {
      await db.execute(
        'CREATE TABLE games (id TEXT PRIMARY KEY, start TEXT NOT NULL, updated TEXT NOT NULL, end TEXT, hands INTEGER NOT NULL CHECK(hands>=0), wins INTEGER NOT NULL CHECK(wins>=0), deals INTEGER NOT NULL CHECK(deals>=0), calls INTEGER NOT NULL CHECK(calls>=0))',
      );
      await db.execute(
        'CREATE UNIQUE INDEX one_active ON games ((1)) WHERE end IS NULL',
      );
      await db.execute(
        'CREATE TABLE settings (id INTEGER PRIMARY KEY CHECK(id=1), awake INTEGER NOT NULL)',
      );
    },
  );
  @override
  Future<AppData> load() async {
    final db = await database;
    final games = (await db.query(
      'games',
      orderBy: 'start DESC',
    )).map(Game.fromRow).toList();
    final s = await db.query('settings');
    return AppData(
      games: games.where((g) => g.end != null).toList(),
      active: games.where((g) => g.end == null).firstOrNull,
      awake: s.isEmpty || s.first['awake'] == 1,
    );
  }

  @override
  Future<void> save(AppData data) async {
    final db = await database;
    // One atomic transaction keeps completion, counters and settings consistent.
    await db.transaction((txn) async {
      final b = txn.batch();
      b.delete('games');
      for (final g in [...data.games, ?data.active]) {
        b.insert('games', g.row());
      }
      b.insert('settings', {
        'id': 1,
        'awake': data.awake ? 1 : 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await b.commit(noResult: true);
    });
  }
}
