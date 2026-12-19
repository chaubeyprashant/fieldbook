import 'package:fieldbook/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'failed shop stays queued while another succeeds, then retries',
    () async {
      final pending = <Visit>[
        {'id': 1},
        {'id': 2},
      ];
      Future<void> ack(int id) async {
        pending.removeWhere((v) => v['id'] == id);
      }

      await deliver([...pending], (v) async {
        if (v['id'] == 1) throw Exception('offline');
      }, ack);
      expect(pending.single['id'], 1);
      await deliver([...pending], (v) async {}, ack);
      expect(pending, isEmpty);
    },
  );
  test('lost confirmation replays the same id', () async {
    final sent = <Object?>[];
    final queue = <Visit>[
      {'id': 7},
    ];
    Future<void> send(Visit v) async {
      sent.add(v['id']);
    }

    await deliver(queue, send, (_) async => throw Exception('interrupted'));
    await deliver(queue, send, (_) async {});
    expect(sent, [7, 7]);
  });
}
