import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'controller.dart';
import 'domain.dart';
import 'storage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MahjongApp(controller: CounterController(SqliteStore())));
}

class MahjongApp extends StatelessWidget {
  final CounterController controller;
  final Future<void> Function(bool)? awake;
  const MahjongApp({super.key, required this.controller, this.awake});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '麻雀カウンタ',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff17634c)),
      scaffoldBackgroundColor: const Color(0xfff2f6f1),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xff17634c),
        foregroundColor: Colors.white,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
      ),
    ),
    home: CounterHome(
      controller: controller,
      awake: awake ?? (v) => WakelockPlus.toggle(enable: v),
    ),
  );
}

enum Screen { home, play, history, detail, edit }

class CounterHome extends StatefulWidget {
  final CounterController controller;
  final Future<void> Function(bool) awake;
  const CounterHome({super.key, required this.controller, required this.awake});
  @override
  State<CounterHome> createState() => _CounterHomeState();
}

class _CounterHomeState extends State<CounterHome> with WidgetsBindingObserver {
  CounterController get c => widget.controller;
  Screen screen = Screen.home;
  String? selected, awakeError;
  Counts? draft;
  bool showErrors = false, foreground = true;
  bool? requestedAwake;
  Future<void> awakeQueue = Future.value();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.addListener(refresh);
    unawaited(c.load());
  }

  void refresh() {
    if (!mounted) return;
    setState(() {});
    syncAwake();
  }

  void syncAwake() {
    final enable = c.ready && c.data.awake && foreground;
    if (enable == requestedAwake) return;
    requestedAwake = enable;
    awakeQueue = awakeQueue
        .then((_) => widget.awake(enable))
        .then((_) {
          if (mounted && awakeError != null) setState(() => awakeError = null);
        })
        .catchError((Object e) {
          requestedAwake = null;
          if (mounted) {
            setState(() => awakeError = '点灯維持を設定できませんでした。設定を切り替えて再試行してください。');
          }
        });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (foreground) requestedAwake = null;
    syncAwake();
  }

  @override
  void dispose() {
    c.removeListener(refresh);
    WidgetsBinding.instance.removeObserver(this);
    unawaited(
      awakeQueue.then((_) => widget.awake(false)).catchError((Object _) {}),
    );
    super.dispose();
  }

  void go(Screen next) => setState(() {
    screen = next;
    showErrors = false;
  });
  Future<bool> confirm(String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(message)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('キャンセル'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> back() async {
    if (c.busy) return;
    if (screen == Screen.edit) {
      final g = c.data.games.firstWhere((g) => g.id == selected);
      if (draft!.values.toString() != g.counts.values.toString() &&
          !await confirm('編集を取り消しますか？', '保存していない変更は反映されません。', '編集を取り消す')) {
        return;
      }
      if (mounted) go(Screen.detail);
    } else {
      go(screen == Screen.detail ? Screen.history : Screen.home);
    }
  }

  String date(DateTime d) {
    final l = d.toLocal();
    String z(int n) => '$n'.padLeft(2, '0');
    return '${l.year}/${z(l.month)}/${z(l.day)} ${z(l.hour)}:${z(l.minute)}';
  }

  Widget card(Widget child) => Card(
    elevation: 0,
    color: Colors.white,
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );
  Widget stats(Counts n, String title) => card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        Text('${n[0]} 局', style: Theme.of(context).textTheme.headlineMedium),
        const Divider(height: 28),
        for (var i = 1; i < 4; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(child: Text(['', '和了率', '放銃率', '副露率'][i])),
                Text('${n[i]} ${i == 3 ? '局' : '回'}　'),
                Text(n.rate(i), style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
          ),
      ],
    ),
  );
  Widget counters(Counts n, bool editing) => Column(
    children: [
      for (var i = 0; i < 4; i++)
        Card(
          elevation: 0,
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        labels[i],
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      i == 0
                          ? '各局の開始時'
                          : i == 3
                          ? '1局に1回'
                          : '発生したとき',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton.outlined(
                      tooltip: '${labels[i]}を減らす',
                      icon: const Icon(Icons.remove),
                      onPressed: c.busy || n[i] == 0
                          ? null
                          : () => change(i, -1, editing),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          '${n[i]}',
                          key: ValueKey('count-$i'),
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 100,
                      child: FilledButton(
                        key: ValueKey('plus-$i'),
                        onPressed: c.busy ? null : () => change(i, 1, editing),
                        child: Semantics(
                          label: '${labels[i]}を増やす',
                          child: const Icon(Icons.add),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ],
  );
  void change(int i, int delta, bool editing) {
    setState(() => showErrors = false);
    if (editing) {
      setState(() => draft = draft!.change(i, delta));
    } else {
      unawaited(c.change(i, delta));
    }
  }

  Widget errors(Counts n) => showErrors && n.errors.isNotEmpty
      ? Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            n.errors.join('\n'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        )
      : const SizedBox.shrink();
  Future<void> finish() async {
    final g = c.data.active!;
    if (g.counts.errors.isNotEmpty) {
      setState(() => showErrors = true);
      return;
    }
    if (!await confirm(
      '半荘を終了しますか？',
      '${List.generate(4, (i) => '${labels[i]}：${g.counts[i]}').join('\n')}\n\n途中終了の場合は、未完了の局のカウントを除いてください。',
      '終了して保存',
    )) {
      return;
    }
    if (await c.finish() && mounted) {
      selected = g.id;
      go(Screen.detail);
    }
  }

  List<Widget> content() {
    switch (screen) {
      case Screen.home:
        return [
          const Text('四人麻雀・半荘戦 / 自分の記録'),
          stats(Counts.sum(c.data.games), '全期間の累計 · ${c.data.games.length} 半荘'),
          FilledButton(
            onPressed: c.busy
                ? null
                : () async {
                    if (await c.start() && mounted) go(Screen.play);
                  },
            child: Text(c.data.active == null ? '半荘開始' : '半荘を再開'),
          ),
          if (c.data.active != null) const Text('進行中の半荘は累計に含まれていません。'),
          OutlinedButton(
            onPressed: () => go(Screen.history),
            child: const Text('過去の履歴を見る'),
          ),
          card(
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('画面を点灯したままにする'),
              subtitle: const Text('アプリを表示している間のみ有効'),
              value: c.data.awake,
              onChanged: c.busy ? null : (v) => c.setAwake(v),
            ),
          ),
          const Text('端末内に自動保存 · オフラインで利用できます', textAlign: TextAlign.center),
        ];
      case Screen.play:
        final g = c.data.active!;
        return [
          Text('${date(g.start)} / 進行中'),
          counters(g.counts, false),
          errors(g.counts),
          Text(
            c.busy
                ? '保存中…'
                : c.error == null
                ? '端末に保存済み'
                : '保存に失敗しました',
          ),
          FilledButton(
            onPressed: c.busy ? null : finish,
            child: const Text('半荘終了'),
          ),
          TextButton(
            onPressed: c.busy
                ? null
                : () async {
                    if (await confirm(
                          '記録を破棄しますか？',
                          '進行中の記録を削除します。成績には残りません。',
                          '記録を破棄',
                        ) &&
                        await c.discard() &&
                        mounted) {
                      go(Screen.home);
                    }
                  },
            child: const Text('記録を破棄'),
          ),
          const Text('副露はポン・チー・大明槓。暗槓は含めず、同じ局の2回目以降は加算しません。'),
        ];
      case Screen.history:
        final games = [...c.data.games]
          ..sort((a, b) => b.start.compareTo(a.start));
        return [
          Text('保存済み ${games.length} 半荘'),
          if (games.isEmpty)
            card(const Text('まだ記録がありません。\n半荘を終了すると、ここに表示されます。')),
          for (final g in games)
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                title: Text(date(g.start)),
                subtitle: Text(
                  '${g.counts[0]}局\n和了 ${g.counts.rate(1)}　放銃 ${g.counts.rate(2)}　副露 ${g.counts.rate(3)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  selected = g.id;
                  go(Screen.detail);
                },
              ),
            ),
        ];
      case Screen.detail:
      case Screen.edit:
        final g = c.data.games.firstWhere((g) => g.id == selected);
        if (screen == Screen.edit) {
          return [
            Text(date(g.start)),
            counters(draft!, true),
            errors(draft!),
            FilledButton(
              onPressed: c.busy
                  ? null
                  : () async {
                      if (draft!.errors.isNotEmpty) {
                        setState(() => showErrors = true);
                        return;
                      }
                      if (await c.edit(g.id, draft!) && mounted) {
                        go(Screen.detail);
                      }
                    },
              child: const Text('変更を保存'),
            ),
            OutlinedButton(
              onPressed: c.busy ? null : back,
              child: const Text('キャンセル'),
            ),
          ];
        }
        return [
          Text('${date(g.start)} 開始\n${date(g.end!)} 終了'),
          stats(g.counts, '今回の記録'),
          FilledButton(
            onPressed: () => go(Screen.home),
            child: const Text('ホームへ'),
          ),
          OutlinedButton(
            onPressed: () {
              draft = Counts(g.counts.values);
              go(Screen.edit);
            },
            child: const Text('この記録を編集'),
          ),
          TextButton(
            onPressed: c.busy
                ? null
                : () async {
                    if (await confirm(
                          'この記録を削除しますか？',
                          '${date(g.start)}\n削除すると累計成績からも除かれます。',
                          'この記録を削除',
                        ) &&
                        await c.delete(g.id) &&
                        mounted) {
                      go(Screen.history);
                    }
                  },
            child: const Text('この記録を削除'),
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: screen == Screen.home && !c.busy,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) unawaited(back());
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(['麻雀カウンタ', '対局中', '過去の履歴', '半荘の成績', '記録を編集'][screen.index]),
        leading: screen == Screen.home
            ? null
            : IconButton(
                onPressed: c.busy ? null : back,
                icon: const Icon(Icons.arrow_back),
                tooltip: '戻る',
              ),
      ),
      body: SafeArea(
        child: !c.ready
            ? Center(
                child: c.busy
                    ? const CircularProgressIndicator()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(c.error ?? '読み込み中'),
                          ),
                          FilledButton(
                            onPressed: c.load,
                            child: const Text('再試行'),
                          ),
                        ],
                      ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (c.error != null || awakeError != null)
                    card(
                      Text(
                        c.error ?? awakeError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ...content().expand((w) => [w, const SizedBox(height: 12)]),
                ],
              ),
      ),
    ),
  );
}
