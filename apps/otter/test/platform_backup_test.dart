import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/platform_backup.dart';

void main() {
  const channel = MethodChannel('dev.sofluffy.otter/backup');
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('asks Android for the choice and tells it of a new one', () async {
    var on = false, kept = true;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'read') return on;
      if (kept) on = (call.arguments as Map)['on'] as bool;
      return kept;
    });
    addTearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final backup = PlatformBackup();
    expect(await backup.read(), isFalse);
    await backup.write(on: true);
    expect(await backup.read(), isTrue);
    kept = false;
    await expectLater(
      backup.write(on: false),
      throwsA(isA<PlatformException>()),
    );
  });

  test('Android leaves the backup to the agent, which looks where notes and '
      'settings are', () {
    final main = Directory('android/app/src/main');
    final manifest = File('${main.path}/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:backupAgent=".Backup"'));
    expect(manifest, contains('android:fullBackupOnly="true"'));
    final agent = File('${main.path}/kotlin/dev/sofluffy/otter/Backup.kt')
        .readAsStringSync();
    // PlatformFiles.notes on Android, and shared_preferences' own folder.
    expect(agent, contains('"Files/Notes"'));
    expect(agent, contains('"datastore"'));
  });
}
