// Dependency-light checks runnable when the Flutter test engine is unavailable.
import 'dart:io';
import 'package:mahjong_counter/domain.dart';

void main() {
  var checks = 0;
  void check(bool value, String name) {
    if (!value) throw StateError(name);
    checks++;
  }

  check(Counts().rate(1) == '—', 'zero denominator');
  check(Counts().change(0, -1)[0] == 0, 'nonnegative counters');
  check(Counts().errors.isNotEmpty, 'zero hands cannot finish');
  check(Counts([1, 1, 1, 0]).errors.isNotEmpty, 'win plus deal limit');
  check(Counts([1, 0, 0, 2]).errors.isNotEmpty, 'called hand limit');
  check(Counts([1, 1, 0, 1]).errors.isEmpty, 'called winning hand');
  final first = Game.create().change(Counts([10, 2, 1, 3]), finish: true);
  final second = Game.create().change(Counts([8, 1, 0, 2]), finish: true);
  check(first.counts.rate(1) == '20.0%', 'win rate');
  check(first.counts.rate(2) == '10.0%', 'deal rate');
  check(first.counts.rate(3) == '30.0%', 'call rate');
  check(Counts.sum([first, second]).rate(1) == '16.7%', 'weighted rate');
  final restored = Game.fromRow(first.row());
  check(
    restored.id == first.id &&
        restored.end == first.end &&
        restored.counts.values.toString() == first.counts.values.toString(),
    'storage codec',
  );
  final changed = first.change(Counts([9, 2, 1, 3]));
  check(
    changed.end == first.end && first.counts[0] == 10,
    'edit preserves end and immutable original',
  );
  final input = [1, 0, 0, 0];
  final copied = Counts(input);
  input[0] = 100;
  check(copied[0] == 1, 'counts are immutable');
  check(Game.create().id != Game.create().id, 'distinct identifiers');
  stdout.writeln('$checks domain checks passed.');
}
