import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/services.dart';

/// App-bundled, read-only samples. Resource identities are independent of
/// both displayed filenames and the asset bundle's internal paths.
class DocumentLibrary implements FileProvider {
  DocumentLibrary({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  static const _documents = ResourceId('group-a');
  static const _trips = ResourceId('group-b');
  static const _archive = ResourceId('group-c');
  static const _welcome = ResourceId('note-a');
  static const _keys = ResourceId('note-b');
  static const _ideas = ResourceId('note-c');
  static const _packing = ResourceId('note-d');
  static const _itinerary = ResourceId('note-e');
  static const _fieldNotes = ResourceId('note-f');

  static const _folders = <ResourceId?, List<Entry>>{
    null: [
      (id: _documents, name: 'Documents', folder: true),
      (id: _trips, name: 'Trips', folder: true),
      (id: _archive, name: 'Archive', folder: true),
      (id: _welcome, name: 'Welcome.txt', folder: false),
      (id: _keys, name: 'Shortcuts.txt', folder: false),
      (id: _packing, name: 'Packing list.txt', folder: false),
    ],
    _documents: [
      (id: _ideas, name: 'Ideas.txt', folder: false),
      (id: _fieldNotes, name: 'Field notes.txt', folder: false),
    ],
    _trips: [(id: _itinerary, name: 'Day trip.txt', folder: false)],
    _archive: [],
  };

  static const _assets = <ResourceId, String>{
    _welcome: 'welcome.txt',
    _keys: 'shortcuts.txt',
    _ideas: 'ideas.txt',
    _itinerary: 'day_trip.txt',
    _packing: 'packing.txt',
    _fieldNotes: 'field_notes.txt',
  };

  @override
  Set<Capability> get capabilities => const {
    Capability.browse,
    Capability.preview,
  };

  @override
  Future<List<Entry>> list(ResourceId? parent) async =>
      _folders[parent] ?? (throw StateError('Unknown folder'));

  @override
  Future<String> open(ResourceId id) async {
    final asset = _assets[id];
    if (asset == null) {
      throw StateError('Unknown document');
    }

    return _bundle.loadString('packages/otter_desktop/assets/documents/$asset');
  }
}
