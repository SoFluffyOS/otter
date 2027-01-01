part of 'compositor.dart';

/// Lets programs bring a window forward for something the person did, such
/// as following a link: whoever they were in gets a token, and the program
/// that is given it shows it. By itself a program can't, so nothing comes
/// up over what the person types.
class _Activation {
  _Activation(this.compositor);
  final LinuxCompositor compositor;

  /// How long a token is good for: a program may have to start first.
  static const _lasts = Duration(seconds: 30);

  /// Past this many, the oldest go.
  static const _most = 32;

  final _tokens = <String, Timer>{};
  final _random = math.Random.secure();

  String _make() => [
    for (var i = 0; i < 16; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  /// A token that brings one window forward, once.
  String issue() {
    final token = _make();
    if (_tokens.length >= _most) _tokens.remove(_tokens.keys.first)!.cancel();
    _tokens[token] = Timer(_lasts, () => _tokens.remove(token));
    return token;
  }

  /// The token for a program that asked: one that is no good unless the
  /// person is in the program.
  String answer(Client client) {
    final seat = compositor._seat;
    final there = seat._present && seat._focused?.client == client;
    return there ? issue() : _make();
  }

  void activate(String token, LinuxWindow window) {
    final timer = _tokens.remove(token);
    if (timer == null) return;
    timer.cancel();
    window.onRequest?.call(const LinuxWindowActivate());
  }

  void dispose() {
    for (final timer in _tokens.values) {
      timer.cancel();
    }
    _tokens.clear();
  }
}

class _ActivationHandler extends XdgActivationV1Handler {
  _ActivationHandler(this.activation);
  final _Activation activation;

  @override
  void getActivationToken(XdgActivationV1 resource, XdgActivationTokenV1 id) =>
      id.handler = _ActivationTokenHandler(activation);

  @override
  void activate(XdgActivationV1 resource, String token, WlSurface surface) {
    final handler = surface.handler;
    if (handler is! _SurfaceHandler) return;
    final window = handler.surface._window;
    if (window != null) activation.activate(token, window);
  }
}

class _ActivationTokenHandler extends XdgActivationTokenV1Handler {
  _ActivationTokenHandler(this.activation);
  final _Activation activation;
  bool _used = false;

  @override
  void commit(XdgActivationTokenV1 resource) {
    if (_used) {
      resource.client.postError(
        resource,
        XdgActivationTokenV1Error.alreadyUsed,
        'the token was asked for already',
      );
      return;
    }
    _used = true;
    resource.sendDone(activation.answer(resource.client));
  }
}
