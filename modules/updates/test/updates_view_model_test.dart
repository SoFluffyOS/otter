import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_updates/otter_updates.dart';

import 'fakes.dart';

/// A device without a place for preferences.
class _NoPreferences implements UpdatePreferences {
  @override
  Future<String?> read() => throw StateError('No plugin');

  @override
  Future<void> write(String snapshot) => throw StateError('No plugin');
}

void main() {
  late FakeFeed feed;
  late FakeInstaller installer;
  late UpdatePreferences preferences;
  late Directory folder;
  late DateTime now;
  int? free;

  UpdatesViewModel open({String version = '0.2.0'}) {
    final model = UpdatesViewModel(
      version: version,
      feed: feed,
      preferences: preferences,
      openPage: (_) async => true,
      installer: installer,
      folder: () async => folder,
      free: (_) async => free,
      clock: () => now,
    );
    addTearDown(model.dispose);
    return model;
  }

  setUp(() {
    feed = FakeFeed();
    installer = FakeInstaller();
    preferences = MemoryUpdatePreferences();
    folder = Directory.systemTemp.createTempSync('otter_updates');
    now = DateTime(2027, 1, 1, 9);
    free = null;
    addTearDown(() => folder.deleteSync(recursive: true));
  });

  /// A model that has just heard of 0.3.0 by itself.
  Future<UpdatesViewModel> told() async {
    final model = open();
    await model.start();
    now = now.add(const Duration(days: 1));
    await model.checkIfDue();
    expect(model.phase, UpdatePhase.available);
    return model;
  }

  Future<void> until(UpdatesViewModel model, UpdatePhase phase) async {
    for (var i = 0; i < 200 && model.phase != phase; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(model.phase, phase);
  }

  test('asks once a day, and not on the first start', () async {
    final model = open();
    await model.checkIfDue();
    await model.start();
    now = now.add(const Duration(hours: 23));
    await model.checkIfDue();
    expect(feed.asked, 0);

    now = now.add(const Duration(hours: 1));
    await model.checkIfDue();
    expect(feed.asked, 1);
    expect('${model.news?.version}', '0.3.0');

    // The same after a restart, with nothing asked again.
    final again = open();
    await again.start();
    expect(feed.asked, 1);
    expect(again.phase, UpdatePhase.available);
    expect('${again.news?.version}', '0.3.0');
    expect(again.release?.notes, model.release?.notes);
  });

  test('works where nothing can be kept', () async {
    preferences = _NoPreferences();
    final model = await told();
    expect(feed.asked, 1);
    model.turnChecks(on: false);
    expect(model.checks, isFalse);
  });

  test('a clock that was set back does not stop it', () async {
    final model = open();
    await model.start();
    now = now.subtract(const Duration(days: 400));
    await model.checkIfDue();
    expect(feed.asked, 1);
  });

  test('turned off, it only asks when told to', () async {
    final model = open();
    await model.start();
    model.turnChecks(on: false);
    now = now.add(const Duration(days: 3));
    await model.checkIfDue();
    final again = open();
    await again.start();
    expect(again.checks, isFalse);
    expect(feed.asked, 0);

    await again.check();
    expect(feed.asked, 1);
    expect(again.phase, UpdatePhase.available);
    // They are looking at it.
    expect(again.news, isNull);
  });

  test('offline it stays quiet and waits, unless the person asked', () async {
    feed.offline = true;
    final model = open();
    await model.start();
    now = now.add(const Duration(days: 1));
    await model.checkIfDue();
    now = now.add(const Duration(hours: 5));
    await model.checkIfDue();
    expect((feed.asked, model.phase), (1, UpdatePhase.idle));
    now = now.add(const Duration(hours: 1));
    await model.checkIfDue();
    expect((feed.asked, model.phase), (2, UpdatePhase.idle));

    await model.check();
    expect(model.phase, UpdatePhase.failed);
    expect(model.problem, UpdateProblem.check);
    feed
      ..offline = false
      ..newest = release('0.2.0');
    await model.check();
    expect(model.phase, UpdatePhase.latest);
    expect(model.release, isNull);
  });

  test('tells of each version once', () async {
    final model = await told();
    model.heard();
    expect(model.news, isNull);
    final again = open();
    await again.start();
    expect(again.news, isNull);
    expect(again.release, isNotNull);

    feed.newest = release('0.4.0');
    now = now.add(const Duration(days: 1));
    await again.checkIfDue();
    expect('${again.news?.version}', '0.4.0');
  });

  test('downloads, checks and hands over the new version', () async {
    final model = await told();
    final seen = <(UpdatePhase, double?)>{};
    model.addListener(() => seen.add((model.phase, model.progress)));
    final install = model.install();
    await until(model, UpdatePhase.confirming);
    expect(
      seen,
      containsAllInOrder([
        (UpdatePhase.downloading, .5),
        (UpdatePhase.downloading, 1.0),
        (UpdatePhase.verifying, 1.0),
      ]),
    );
    expect(installer.packages, ['Otter-0.3.0.apk']);
    expect(model.news, isNull);

    // The prompt went out of sight: asking again counts, not the old one.
    final again = model.install();
    await install;
    while (installer.waiting.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(model.phase, UpdatePhase.confirming);
    installer.waiting.last.complete(UpdateOutcome.cancelled);
    await again;
    expect(model.phase, UpdatePhase.available);

    // The version that runs next leaves nothing behind.
    final next = open(version: '0.3.0');
    await next.start();
    expect(next.phase, UpdatePhase.idle);
    expect(next.release, isNull);
    for (var i = 0; i < 200 && folder.listSync().isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(folder.listSync(), isEmpty);
  });

  test('a file that is not the released one is never installed', () async {
    final model = await told();
    feed.bytes = [...content.reversed];
    await model.install();
    expect(model.problem, UpdateProblem.checksum);
    expect(installer.packages, isEmpty);
    expect(folder.listSync(), isEmpty);
  });

  test('without a file or a checksum there is nothing to install', () async {
    feed.newest = release('0.3.0', files: {UpdatesViewModel.checksums});
    final model = await told();
    await model.install();
    expect(model.problem, UpdateProblem.missing);

    feed
      ..newest = release('0.3.0')
      ..sums = '';
    await model.check();
    await model.install();
    expect(model.problem, UpdateProblem.missing);
    expect(feed.downloads, 0);
    expect(installer.packages, isEmpty);
  });

  test('says what stopped it', () async {
    final model = await told();
    free = 15;
    await model.install();
    expect(model.problem, UpdateProblem.space);
    expect(feed.downloads, 0);

    free = 16;
    feed.offline = true;
    await model.install();
    expect(model.problem, UpdateProblem.download);

    feed.offline = false;
    for (final (outcome, problem) in [
      (UpdateOutcome.failed, UpdateProblem.install),
      (UpdateOutcome.space, UpdateProblem.space),
    ]) {
      final install = model.install();
      await until(model, UpdatePhase.confirming);
      installer.waiting.last.complete(outcome);
      await install;
      expect(model.problem, problem);
    }
  });

  test('stops when told to', () async {
    final model = await told();
    feed.during = () async => model.cancel();
    await model.install();
    expect(model.phase, UpdatePhase.available);
    expect(installer.packages, isEmpty);
  });
}
