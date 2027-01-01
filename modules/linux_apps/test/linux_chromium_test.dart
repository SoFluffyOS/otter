import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:wayland_server/wayland_server.dart';

/// Debian runs on Android and Linux.
final skip = Platform.isWindows ? 'There is no Debian on Windows' : false;

const refusal =
    '[1:1:ERROR:zygote_host_impl_linux.cc(103)] Running as root without '
    '--no-sandbox is not supported. See https://crbug.com/638180.';

void main() {
  test('Debian\'s Chromium gets its flag only with the setting on', () {
    final root = Directory.systemTemp.createTempSync('otter_chromium').path;
    addTearDown(() => Directory(root).deleteSync(recursive: true));
    final chromium = LinuxChromium(root: root)..check();
    final file = File('$root/etc/chromium.d/otter');
    expect(file.existsSync(), isFalse, reason: 'no Chromium yet');
    Directory('$root/etc/chromium.d').createSync(recursive: true);
    chromium.check();

    // Read by Chromium's starter, as it does.
    String flags(Map<String, String> environment) => Process.runSync(
      '/bin/sh',
      ['-c', 'CHROMIUM_FLAGS=--a; . "${file.path}"; echo "\$CHROMIUM_FLAGS"'],
      environment: environment,
      includeParentEnvironment: false,
    ).stdout.toString().trim();
    expect(flags({}), '--a');
    expect(flags({'OTTER_CHROMIUM_NO_SANDBOX': '1'}), '--a --no-sandbox');

    // A person's own file stays.
    file.writeAsStringSync('mine');
    chromium.check();
    expect(file.readAsStringSync(), 'mine');
  }, skip: skip);

  test('a program that refuses to run as root is told from others', () async {
    Future<int> exitOf(List<String> lines, int code) => LinuxChromium.exitOf(
      Stream.fromIterable(lines),
      Future.delayed(Duration.zero, () => code),
    );
    expect(await exitOf(['a', refusal], 1), LinuxChromium.refused);
    expect(await exitOf(['a'], 1), 1);
    expect(await exitOf([refusal], 0), 0);
  });

  testWidgets('its window leads to the setting', (t) async {
    final server = WaylandServer();
    final compositor = LinuxCompositor(server);
    final programs = LinuxPrograms(
      '/nowhere',
      entries: const [
        DesktopEntry(id: 'chromium', name: 'Chromium', command: 'chromium'),
      ],
      start: (_) async => LinuxChromium.refused,
    );
    final apps = LinuxApps(compositor, programs: programs);
    final controller = DesktopController(apps);
    addTearDown(() {
      controller.dispose();
      apps.dispose();
      programs.dispose();
      server.close();
      compositor.dispose();
    });
    apps.attach(controller);
    controller
      ..viewport(const Size(800, 600))
      ..open(const AppId('linux:chromium'));
    await t.pump();
    await t.pumpWidget(
      DesktopApp(
        localizationsDelegates: linuxAppsL10nDelegates,
        home: controller.windows.single.surface!.content,
      ),
    );
    await t.pump();
    expect(
      find.textContaining('Settings → Linux → Chromium without its sandbox'),
      findsOneWidget,
    );
  });
}
