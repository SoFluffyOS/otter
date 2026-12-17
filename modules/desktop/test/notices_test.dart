import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_desktop/otter_desktop.dart';

class FakeBattery implements BatteryBackend {
  BatteryStatus? value = (level: 64, power: PowerSource.usb);
  bool fail = false;
  int reads = 0;

  @override
  Future<BatteryStatus?> read() async {
    reads++;
    if (fail) throw StateError('Unavailable');
    return value;
  }
}

void main() {
  test('temporary storage explains itself and opens Settings', () {
    final model = DesktopViewModel(
      DesktopStorage.temporary(),
      clock: () => DateTime(2026, 12, 17, 9),
    );
    addTearDown(model.dispose);
    final [notice] = model.notifications.notifications;
    expect(notice.id, DesktopViewModel.storageNotice);
    expect(notice.app, DesktopViewModel.settings);
    expect(notice.appName, 'Otter');
    expect(notice.lines.single.title, 'Settings last until you close Otter');
    expect(notice.actions, isEmpty);
    expect(model.status, isNull);
  });

  testWidgets('battery reads survive a short outage and then hide', (t) async {
    final backend = FakeBattery();
    final status = DeviceStatus(backend, interval: const Duration(seconds: 5));
    var changes = 0;
    status.addListener(() => changes++);
    await t.pump();
    expect(status.battery, (level: 64, power: PowerSource.usb));
    backend
      ..value = (level: 65, power: PowerSource.usb)
      ..fail = true;
    await t.pump(const Duration(seconds: 10));
    expect(status.battery?.level, 64, reason: 'two failures keep the value');
    await t.pump(const Duration(seconds: 5));
    expect(status.battery, isNull);
    backend.fail = false;
    await t.pump(const Duration(seconds: 5));
    expect(status.battery?.level, 65);
    expect(changes, 3);
    status.dispose();
    final reads = backend.reads;
    await t.pump(const Duration(minutes: 1));
    expect(backend.reads, reads);
  });
}
