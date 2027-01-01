import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:fluffy_game_controls/fluffy_game_controls.dart';

/// Takes the controls of a game out and in through Android's own file
/// picker, which needs no access to the phone's files.
class AndroidGameFiles implements GameLayoutFiles {
  const AndroidGameFiles(this.game);

  /// The game's name, for the file's.
  final String game;

  static const _channel = MethodChannel('dev.sofluffy.otter/files');
  static final _notInNames = RegExp(r'[\x00-\x1f/\\:*?"<>|]');

  String get name =>
      '${game.replaceAll(_notInNames, ' ').trim()} controls.json';

  @override
  Future<String?> open() async {
    final bytes = await _channel.invokeMethod<Uint8List>('pickFile');
    return bytes == null ? null : utf8.decode(bytes, allowMalformed: true);
  }

  @override
  Future<bool> save(String layout) async {
    final written = await _channel.invokeMethod<Uint8List>('saveFile', {
      'name': name,
      'type': 'application/json',
      'bytes': utf8.encode(layout),
    });
    return written != null;
  }
}
