import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Where the Terminal starts: Otter's own folder on a phone, the person's
/// home folder on a computer.
Future<String> otterHome() async {
  if (Platform.isAndroid || Platform.isIOS) {
    return (await getApplicationSupportDirectory()).path;
  }
  return Platform.environment['HOME'] ??
      Platform.environment['USERPROFILE'] ??
      Directory.current.path;
}
