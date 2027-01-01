import 'dart:typed_data';

import 'package:otter_linux_apps/otter_linux_apps.dart';

/// A device's clipboard in memory. It takes pictures once [hasPictures].
class FakeClipboard implements SharedClipboard {
  String? text;

  /// Whether [text] was written as a secret.
  bool secret = false;

  /// Changes when something is copied elsewhere.
  int? copies;

  /// The picture on it, by the types it can be read as.
  Map<String, List<int>> picture = {};

  @override
  bool hasPictures = false;

  /// An app on the device copied [picture].
  void copyPicture(Map<String, List<int>> picture) {
    this.picture = picture;
    text = null;
    copies = (copies ?? 0) + 1;
  }

  @override
  Future<String?> readText() async => text;

  @override
  Future<void> writeText(String text, {bool secret = false}) async {
    this.text = text;
    this.secret = secret;
  }

  @override
  Future<Object?> stamp() async => copies;

  @override
  Future<List<String>> pictureTypes() async => picture.keys.toList();

  @override
  Future<Uint8List?> readPicture(String type) async => switch (picture[type]) {
    final bytes? => Uint8List.fromList(bytes),
    null => null,
  };

  @override
  Future<void> writePicture(Uint8List bytes, String type) async =>
      copyPicture({type: bytes});
}
