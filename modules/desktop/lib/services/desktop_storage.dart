import 'dart:async';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:otter_desktop/services/preferences_backend.dart';

enum StorageState { ready, temporary, writeFailed }

/// Synchronous layout reads with ordered, coalesced writes to the host.
/// A failed initial read falls back to memory for this run. Existing storage
/// remains untouched so a temporary outage cannot replace a user's setup.
class DesktopStorage extends ChangeNotifier implements LayoutStore {
  DesktopStorage.temporary({this.layoutSlot = layoutKey})
    : _backend = null,
      _state = .temporary;

  /// The key the window layout is kept under.
  final String layoutSlot;

  DesktopStorage._(
    PreferencesBackend backend,
    Map<String, Object?> data, {
    this.layoutSlot = layoutKey,
  }) : _backend = backend,
       _state = .ready {
    if (data[preferencesKey] case final String preferences) {
      _values[preferencesKey] = preferences;
    }
    if (data[layoutSlot] case final String layout) {
      _values[layoutSlot] = _layoutOnly(layout);
    }
    if (data[_sessionSlot] case final String layout) {
      _values[_sessionSlot] = _layoutOnly(layout);
    }
    if (data[_foldersSlot] case final String folders) {
      _values[_foldersSlot] = folders;
    }
    if (data[filesKey] case final String files) {
      _values[filesKey] = files;
    }
  }

  static const preferencesKey = 'desktop.preferences';
  static const layoutKey = 'desktop.layout';
  static const filesKey = 'desktop.files';

  /// Where the phone's own desktop keeps its layout while the desktop is on
  /// a monitor. Both share the preferences.
  static const besideMonitorLayoutKey = 'monitor.layout';

  static String _sessionOf(String layout) => '$layout.session';
  String get _sessionSlot => _sessionOf(layoutSlot);

  static String _foldersOf(String layout) => '$layout.folders';
  String get _foldersSlot => _foldersOf(layoutSlot);

  /// The folders Files had open then, as `FileBrowserSession` wrote them.
  String? get folders => _values[_foldersSlot];

  void saveFolders(String snapshot) {
    if (folders != snapshot) _stage(_foldersSlot, snapshot);
  }

  /// The windows that were open when Otter was last in front, beside the
  /// layout the person saved.
  late final LayoutStore session = _Session(this);

  /// Opens the store, keeping the window layout under [layout].
  static Future<DesktopStorage> open(
    PreferencesBackend backend, {
    String layout = layoutKey,
  }) async {
    try {
      final data = await backend
          .read({
            preferencesKey,
            layout,
            _sessionOf(layout),
            _foldersOf(layout),
            filesKey,
          })
          .timeout(const Duration(seconds: 4));
      return DesktopStorage._(backend, data, layoutSlot: layout);
    } catch (_) {
      return DesktopStorage.temporary();
    }
  }

  final PreferencesBackend? _backend;
  final _values = <String, String>{};
  final _dirty = <String>{};
  StorageState _state;
  Future<void>? _saving;
  bool _disposed = false;

  StorageState get state => _state;
  String? get preferences => _values[preferencesKey];

  /// Pinned folders and view settings from Files, as `FileWorkspace.encode`
  /// wrote them.
  String? get files => _values[filesKey];

  void saveFiles(String snapshot) {
    if (_values[filesKey] != snapshot) _stage(filesKey, snapshot);
  }

  void savePreferences(DesktopPreferences prefs) {
    _stage(preferencesKey, prefs.encode());
  }

  @override
  String? read() => _values[layoutSlot];

  @override
  void write(String layout) {
    _stage(layoutSlot, _layoutOnly(layout));
  }

  static String _layoutOnly(String input) =>
      switch (LayoutRecord.decodeDesktops(input)) {
        (:final count, :final current) => LayoutRecord.encode(
          LayoutRecord.decode(input),
          desktops: count,
          current: current,
        ),
      };

  void _stage(String key, String value) {
    if (_disposed) {
      return;
    }

    _values[key] = value;
    if (_backend == null) {
      return;
    }

    _dirty.add(key);
    unawaited(flush());
  }

  /// Reads the preferences again, for when another engine saved them. Keeps
  /// what it had when the read fails.
  Future<String?> reloadPreferences() async {
    final backend = _backend;
    if (backend == null) return preferences;
    try {
      final data = await backend.read({preferencesKey});
      if (data[preferencesKey] case final String value) {
        _values[preferencesKey] = value;
      }
    } catch (_) {
      // The copy in memory stays good.
    }
    return preferences;
  }

  /// Allows the host to wait for writes during suspension or retry an error.
  Future<void> flush() {
    final backend = _backend;
    if (backend == null || _dirty.isEmpty) {
      return Future<void>.value();
    }

    return _saving ??= Future<void>.microtask(() => _drain(backend));
  }

  Future<void> _drain(PreferencesBackend backend) async {
    var result = StorageState.ready;
    try {
      while (_dirty.isNotEmpty) {
        final key = _dirty.first;
        final value = _values[key];
        if (value == null) {
          _dirty.remove(key);
          continue;
        }

        await backend.write(key, value);
        // Keep a newer value that arrived while the write was in progress.
        if (_values[key] == value) {
          _dirty.remove(key);
        }
      }
    } catch (_) {
      result = StorageState.writeFailed;
    } finally {
      _saving = null;
      _setState(result);
    }
  }

  void _setState(StorageState state) {
    if (_disposed || _state == state) {
      return;
    }

    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(flush());
    super.dispose();
  }
}

class _Session implements LayoutStore {
  _Session(this._storage);

  final DesktopStorage _storage;

  @override
  String? read() => _storage._values[_storage._sessionSlot];

  @override
  void write(String layout) {
    final next = DesktopStorage._layoutOnly(layout);
    if (next != read()) _storage._stage(_storage._sessionSlot, next);
  }
}
