import 'dart:io';

import 'package:flutter/services.dart';
import 'package:otter/wiring/platform_open_io.dart';
import 'package:otter/wiring/version.dart';
import 'package:otter_updates/otter_updates.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where to ask instead of GitHub, to try an update before it's published:
/// docs/releasing.md.
const _feed = String.fromEnvironment('OTTER_UPDATE_FEED');

/// Otter's new versions, on the platforms there are releases for. Only
/// Android installs them: elsewhere Otter is a folder the person unpacked.
UpdatesViewModel? loadUpdates() {
  if (!Platform.isAndroid && !Platform.isWindows && !Platform.isLinux) {
    return null;
  }
  return UpdatesViewModel(
    version: otterVersion,
    feed: GithubReleases(api: _feed.isEmpty ? null : Uri.parse(_feed)),
    preferences: PlatformUpdatePreferences(),
    openPage: openPage,
    installer: Platform.isAndroid ? const AndroidUpdateInstaller() : null,
    folder: () async =>
        Directory('${(await getTemporaryDirectory()).path}/updates'),
  );
}

/// Opens [page] with the browser, or a mail link with the mail app. False
/// when that didn't work.
Future<bool> openPage(Uri page) => Platform.isAndroid
    ? AndroidUpdateInstaller.openPage(page)
    : openOutside('$page');

/// What Otter knows about its updates, in the app's preferences.
class PlatformUpdatePreferences implements UpdatePreferences {
  static const key = 'updates.settings';
  late final _plugin = SharedPreferencesAsync();

  @override
  Future<String?> read() => _plugin.getString(key);

  @override
  Future<void> write(String snapshot) => _plugin.setString(key, snapshot);
}

/// Android's own installer.
class AndroidUpdateInstaller implements UpdateInstaller {
  const AndroidUpdateInstaller();

  static const _channel = MethodChannel('dev.sofluffy.otter/updates');

  /// The name stays the same from release to release.
  @override
  String get file => 'Otter-android.apk';

  @override
  Future<UpdateOutcome> install(File package) async {
    try {
      final outcome = await _channel.invokeMethod<String>('install', {
        'path': package.path,
      });
      return UpdateOutcome.values.asNameMap()[outcome] ?? UpdateOutcome.failed;
    } on PlatformException {
      return UpdateOutcome.failed;
    }
  }

  static Future<bool> openPage(Uri page) async {
    try {
      return await _channel.invokeMethod<bool>('openPage', {'url': '$page'}) ??
          false;
    } on PlatformException {
      return false;
    }
  }
}
