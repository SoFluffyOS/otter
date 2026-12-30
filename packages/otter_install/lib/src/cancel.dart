/// An install that stopped because the person asked it to.
class InstallCancelled implements Exception {
  const InstallCancelled();

  @override
  String toString() => 'The install was cancelled.';
}

/// Lets an install be stopped from outside.
class InstallCancel {
  bool _cancelled = false;
  final _hooks = <void Function()>[];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final hook in List.of(_hooks)) {
      hook();
    }
  }

  /// Throws once [cancel] was called.
  void check() {
    if (_cancelled) throw const InstallCancelled();
  }

  /// Calls [hook] on [cancel], until [removeHook].
  void addHook(void Function() hook) => _hooks.add(hook);

  void removeHook(void Function() hook) => _hooks.remove(hook);
}
