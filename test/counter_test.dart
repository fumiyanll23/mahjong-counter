import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahjong_counter/controller.dart';
import 'package:mahjong_counter/domain.dart';
import 'package:mahjong_counter/main.dart';
import 'package:mahjong_counter/storage.dart';

class MemoryStore implements Store {
  AppData data = AppData();
  bool fail = false;
  Completer<void>? gate;
  @override
  Future<AppData> load() async => data;
  @override
  Future<void> save(AppData next) async {
    if (fail) throw StateError('disk full');
    if (gate != null) await gate!.future;
    data = next;
  }
}

void main() {
  test('weighted rates and zero denominator', () {
    final a = Game.create().change(Counts([10, 2, 1, 3]), finish: true);
    final b = Game.create().change(Counts([8, 1, 0, 2]), finish: true);
    expect(Counts.sum([a, b]).rate(1), '16.7%');
    expect(a.counts.rate(3), '30.0%');
    expect(Counts().rate(1), '—');
  });
  test(
    'invalid completion is blocked; correction can temporarily be inconsistent',
    () async {
      final c = CounterController(MemoryStore());
      await c.load();
      await c.start();
      expect(await c.finish(), false);
      await c.change(1, 1);
      expect(c.data.active!.counts[1], 1);
      expect(await c.finish(), false);
      await c.change(0, 1);
      expect(await c.finish(), true);
      expect(c.data.active, null);
      expect(c.data.games.length, 1);
      expect(Counts([1, 1, 1, 0]).errors, isNotEmpty);
      expect(Counts([1, 0, 0, 2]).errors, isNotEmpty);
      expect(Counts().change(0, -1)[0], 0);
    },
  );
  test('restart, one active game, edit, delete and settings', () async {
    final store = MemoryStore();
    final c = CounterController(store);
    await c.load();
    await c.start();
    final id = c.data.active!.id;
    await c.start();
    expect(c.data.active!.id, id);
    await c.change(0, 1);
    await c.setAwake(false);
    final resumed = CounterController(store);
    await resumed.load();
    expect(resumed.data.active!.counts[0], 1);
    expect(resumed.data.awake, false);
    expect(Counts.sum(resumed.data.games)[0], 0);
    await resumed.finish();
    await resumed.edit(id, Counts([2, 1, 0, 1]));
    expect(Counts.sum(resumed.data.games).rate(1), '50.0%');
    await resumed.delete(id);
    expect(resumed.data.games, isEmpty);
    await resumed.start();
    await resumed.discard();
    expect(resumed.data.active, null);
  });
  test('failed save preserves durable state and accepts retry', () async {
    final store = MemoryStore();
    final c = CounterController(store);
    await c.load();
    await c.start();
    store.fail = true;
    expect(await c.change(0, 1), false);
    expect(c.data.active!.counts[0], 0);
    expect(c.error, isNotNull);
    store.fail = false;
    expect(await c.change(0, 1), true);
    expect(c.error, null);
  });
  test('in-flight save blocks duplicate writes', () async {
    final s = MemoryStore();
    final c = CounterController(s);
    await c.load();
    await c.start();
    s.gate = Completer<void>();
    final first = c.change(0, 1);
    expect(await c.change(0, 1), false);
    s.gate!.complete();
    await first;
    expect(c.data.active!.counts[0], 1);
  });
  testWidgets('start, count, confirm finish and view history', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final c = CounterController(MemoryStore());
    await t.pumpWidget(MahjongApp(controller: c, awake: (_) async {}));
    await t.pumpAndSettle();
    await t.tap(find.text('半荘開始'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('plus-0')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('plus-1')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('半荘終了'));
    await t.tap(find.text('半荘終了'));
    await t.pumpAndSettle();
    await t.tap(find.text('キャンセル'));
    await t.pumpAndSettle();
    expect(c.data.games, isEmpty);
    await t.tap(find.text('半荘終了'));
    await t.pumpAndSettle();
    await t.tap(find.text('終了して保存'));
    await t.pumpAndSettle();
    expect(find.text('100.0%'), findsOneWidget);
    expect(c.data.active, null);
    expect(t.takeException(), null);
  });
}
