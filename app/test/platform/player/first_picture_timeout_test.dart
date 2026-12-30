import 'package:flutter_test/flutter_test.dart';
import 'package:roehens/core/contracts/player_contract.dart';
import 'package:roehens/core/models/player_state.dart';
import 'package:roehens/core/models/stream_protocol.dart';
import 'package:roehens/core/services/reconnect_policy.dart';
import 'package:roehens/platform/player/player_pool.dart';

import '../../support/fake_player.dart';
import '../../support/fakes.dart';

void main() {
  test('a stream that never shows a picture is retried', () async {
    final List<FakePlayerSession> created = <FakePlayerSession>[];
    final PlayerPool pool = PlayerPool(
      sessionFactory: (StreamProtocol protocol) {
        final FakePlayerSession session = FakePlayerSession();
        created.add(session);
        return session;
      },
      policyFactory: () => ReconnectPolicy(
        backoff: const <Duration>[Duration(milliseconds: 10)],
        jitter: 0,
        maxAttempts: 1,
      ),
      startStagger: Duration.zero,
      firstPictureTimeout: const Duration(milliseconds: 40),
      clock: FakeClock(),
    );
    await pool.reconcile(<String, PlayerSource>{
      'a': PlayerSource(
        uri: Uri.parse('rtsp://cam.local:554/s'),
        protocol: StreamProtocol.rtsp,
      ),
    });
    created.single.emit(const PlayerConnecting());
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(created.single.opened.length, greaterThan(1));
    await pool.disposeAll();
  });
}
