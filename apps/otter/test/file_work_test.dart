import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter/wiring/wiring.dart';
import 'package:otter_install/otter_install.dart';

/// A folder whose ZIP files take as long as the test likes.
class _Slow extends FileSource {
  final ends = Completer<void>();
  FileTransfer? transfer;

  @override
  SourceId get id => const SourceId('slow');

  @override
  String get label => 'Slow';

  @override
  SourceKind get kind => SourceKind.device;

  @override
  Set<FileCapability> get capabilities => const {
    FileCapability.browse,
    FileCapability.zip,
  };

  @override
  ResourceId get root => const ResourceId('/');

  @override
  Future<FileEntry> stat(ResourceId id) async =>
      FileEntry(id: id, name: id.value.substring(1), folder: false, size: 200);

  @override
  Future<List<FileEntry>> list(ResourceId folder) async => const [];

  @override
  Future<List<FileEntry>> ancestors(ResourceId id) async => const [];

  @override
  Future<FileEntry> extract(
    ResourceId id,
    ResourceId folder, {
    String? password,
    FileTransfer? transfer,
  }) async {
    this.transfer = transfer;
    await ends.future;
    return stat(id);
  }
}

void main() {
  late _Slow source;
  late FileWorkspace workspace;
  late FileWork work;
  late List<InstallNotice?> told;

  Future<void> start(WidgetTester t) async {
    source = _Slow();
    workspace = FileWorkspace(sources: [source]);
    work = FileWork(workspace);
    told = [];
    work.addListener(() => told.add(work.notice));
    addTearDown(workspace.dispose);
    addTearDown(work.dispose);
    await t.pumpWidget(const DesktopApp(language: 'en', home: SizedBox()));
    final zip = await source.stat(const ResourceId('/Big.zip'));
    workspace.extract([FileRef(source, zip)], source.root);
    await t.pump();
  }

  testWidgets('long work in Files says how far it is', (t) async {
    await start(t);
    source.transfer!.report(20);
    await t.pump(const Duration(seconds: 2));
    expect(told, isEmpty);
    await t.pump(const Duration(seconds: 2));
    source.transfer!.report(80);
    expect(told, [
      (title: 'Extracting "Big.zip"', progress: .1),
      (title: 'Extracting "Big.zip"', progress: .5),
    ]);
    source.ends.complete();
    await t.pump();
    expect(told.last, isNull);
    expect(work.notice, isNull);
  });

  testWidgets('short work says nothing', (t) async {
    await start(t);
    source.ends.complete();
    await t.pump(const Duration(seconds: 9));
    expect(told, isEmpty);
  });

  testWidgets('leaving Otter does not wait', (t) async {
    await start(t);
    work.leaving();
    expect(told, [(title: 'Extracting "Big.zip"', progress: 0.0)]);
    source.ends.complete();
    await t.pump();
    work.leaving();
    expect(told.last, isNull);
    expect(told, hasLength(2));
  });
}
