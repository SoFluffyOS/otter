import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_desktop/otter_desktop.dart';
import 'package:otter_runtime/otter_runtime.dart';

import 'desktop_storage_test.dart' show StorageFixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the Terminal is there only with a runtime', () async {
    final without = DesktopViewModel(
      await DesktopStorage.open(StorageFixture()),
    );
    addTearDown(without.dispose);
    expect(
      without.applications.map((a) => a.id),
      isNot(contains(DesktopViewModel.terminal)),
    );

    final model = DesktopViewModel(
      await DesktopStorage.open(StorageFixture()),
      runtime: const UnavailableRuntime(),
    );
    addTearDown(model.dispose);
    final terminal = model.applications.singleWhere(
      (a) => a.id == DesktopViewModel.terminal,
    );
    expect(terminal.title, 'Terminal');
    expect(terminal.multiple, isTrue);
    final surface = await model.launch(
      DesktopViewModel.terminal,
      const WindowId(1),
    );
    expect(surface.content, isA<TerminalPage>());
    expect(surface.titled, isTrue, reason: 'the title bar has the folder');
    // Closing the window ends its session.
    surface.onDispose!();
  });
}
