import 'package:otter_updates/otter_updates.dart';

/// A browser always gets the newest Otter.
UpdatesViewModel? loadUpdates() => null;

/// A browser runs no programs that could ask for it.
Future<bool> openPage(Uri page) async => false;
