import 'package:flutter/foundation.dart';

import 'domain.dart';
import 'storage.dart';

class CounterController extends ChangeNotifier {
  final Store store;
  CounterController(this.store);
  AppData data = AppData();
  bool busy = false, ready = false;
  String? error;
  Future<void> load() async {
    if (busy) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      data = await store.load();
      ready = true;
    } catch (_) {
      error = '記録を読み込めませんでした。データを消去せず再試行してください。';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> _save(AppData next) async {
    if (busy || !ready) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await store.save(next);
      data = next;
      return true;
    } catch (_) {
      error = '保存できませんでした。変更は反映されていません。空き容量などを確認して再試行してください。';
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> start() => data.active != null
      ? Future.value(true)
      : _save(
          AppData(games: data.games, active: Game.create(), awake: data.awake),
        );
  Future<bool> change(int i, int delta) => _save(
    AppData(
      games: data.games,
      active: data.active!.change(data.active!.counts.change(i, delta)),
      awake: data.awake,
    ),
  );
  Future<bool> finish() {
    final g = data.active;
    if (g == null || g.counts.errors.isNotEmpty) return Future.value(false);
    return _save(
      AppData(
        games: [g.change(g.counts, finish: true), ...data.games],
        awake: data.awake,
      ),
    );
  }

  Future<bool> discard() =>
      _save(AppData(games: data.games, awake: data.awake));
  Future<bool> edit(String id, Counts counts) {
    if (counts.errors.isNotEmpty) return Future.value(false);
    return _save(
      AppData(
        games: data.games
            .map((g) => g.id == id ? g.change(counts) : g)
            .toList(),
        active: data.active,
        awake: data.awake,
      ),
    );
  }

  Future<bool> delete(String id) => _save(
    AppData(
      games: data.games.where((g) => g.id != id).toList(),
      active: data.active,
      awake: data.awake,
    ),
  );
  Future<bool> setAwake(bool v) =>
      _save(AppData(games: data.games, active: data.active, awake: v));
}
