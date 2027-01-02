import 'package:flutter_test/flutter_test.dart';
import 'package:otter_runtime/otter_runtime.dart';

import 'fake_runtime.dart';

void main() {
  late FakeRuntime debian;
  late DebianUpdates updates;

  setUp(() {
    debian = FakeRuntime();
    updates = DebianUpdates(debian);
  });
  tearDown(() => updates.dispose());

  Future<void> say(String text) async {
    debian.held!.lines.add((text: text, error: false, partial: false));
    await Future<void>.delayed(Duration.zero);
  }

  test('downloads, installs and says how many there were', () async {
    final updating = updates.start();
    expect(debian.runs.single, (DebianUpdates.command, '/root'));
    await say('Get:1 http://deb.debian.org/debian trixie InRelease');
    expect(
      updates.state,
      isA<DebianUpdatesDownloading>().having(
        (s) => s.activity,
        'activity',
        startsWith('Get:1'),
      ),
    );
    await updates.start();
    expect(debian.runs, hasLength(1), reason: 'one at a time');

    await say('7 upgraded, 1 newly installed, 0 to remove and 0 not upgraded.');
    await say('otter: downloaded');
    expect(updates.state, isA<DebianUpdatesInstalling>());
    await say('Setting up libssl3t64:arm64 (3.5.10) ...');
    expect(
      updates.state,
      isA<DebianUpdatesInstalling>().having(
        (s) => s.activity,
        'activity',
        startsWith('Setting up'),
      ),
    );
    updates.cancel();
    expect(updates.running, isTrue, reason: 'never half installed');
    debian.held!.end(0);
    await updating;
    expect(
      updates.state,
      isA<DebianUpdatesDone>().having((s) => s.count, 'count', 7),
    );
    updates.reset();
    expect(updates.state, isA<DebianUpdatesIdle>());
  });

  test('cancelling a download goes back', () async {
    final updating = updates.start();
    updates.cancel();
    await updating;
    expect(updates.state, isA<DebianUpdatesIdle>());
  });

  test('a failure keeps what apt said last', () async {
    final updating = updates.start();
    for (var i = 0; i < 12; i++) {
      await say('line $i');
    }
    await say('E: Failed to fetch http://deb.debian.org/debian');
    debian.held!.end(100);
    await updating;
    final details = (updates.state as DebianUpdatesFailed).details.split('\n');
    expect(details, hasLength(8));
    expect(details.last, startsWith('E: Failed to fetch'));
  });
}
