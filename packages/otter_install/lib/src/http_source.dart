import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:otter_install/src/cancel.dart';

/// What kept a file from coming.
enum NetworkProblem {
  /// The server couldn't be reached.
  unreachable,

  /// The server stopped answering.
  timeout,

  /// The server answered with an error, or with something else.
  serverError,
}

/// A download that didn't work out.
class NetworkFailed implements Exception {
  const NetworkFailed(this.problem, {this.details = ''});

  final NetworkProblem problem;

  /// The system's or the server's own words.
  final String details;

  @override
  String toString() => details.isEmpty ? problem.name : details;
}

/// Runs [work], with every network failure as a [NetworkFailed].
Future<T> reachNetwork<T>(Future<T> Function() work) async {
  try {
    return await work();
  } on SocketException catch (error) {
    throw NetworkFailed(NetworkProblem.unreachable, details: _why(error));
  } on HandshakeException catch (error) {
    throw NetworkFailed(NetworkProblem.unreachable, details: _why(error));
  } on HttpException catch (error) {
    throw NetworkFailed(NetworkProblem.serverError, details: error.message);
  } on TimeoutException {
    throw const NetworkFailed(NetworkProblem.timeout);
  }
}

/// The system's own words for a network failure.
String _why(IOException error) => switch (error) {
  SocketException(:final osError?) => osError.message,
  SocketException(:final message) => message,
  TlsException(:final message, :final osError?) =>
    '$message (${osError.message})',
  TlsException(:final message) => message,
  _ => '$error',
};

/// Files below [base] on a web server.
class HttpSource {
  HttpSource(
    this.base, {
    this.pause = const Duration(seconds: 3),
    this.quiet = const Duration(seconds: 60),
  });

  final Uri base;

  /// How long to wait before trying again, longer each time.
  final Duration pause;

  late final _client = HttpClient()
    ..userAgent = 'Otter'
    ..connectionTimeout = const Duration(seconds: 20);

  /// A connection that goes quiet for so long fails rather than hangs.
  final Duration quiet;

  /// How many times in a row a download may get nothing before it fails.
  static const _tries = 6;

  /// The bytes at [path]. [received] hears of each chunk.
  Future<Uint8List> fetch(
    String path, {
    void Function(int bytes)? received,
  }) async {
    final response = await _get(path);
    if (response.statusCode != HttpStatus.ok) {
      await _refuse(response, path);
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(quiet)) {
      bytes.add(chunk);
      received?.call(chunk.length);
    }
    return bytes.takeBytes();
  }

  /// Downloads the [size] bytes at [path] into [file], going on where an
  /// earlier download stopped. A connection that breaks is tried again.
  /// What came stays in [file] when it's cancelled or fails. Whether the
  /// bytes are the right ones is for the caller to check.
  Future<void> download(
    String path,
    File file, {
    required int size,
    void Function(int bytes)? progress,
    InstallCancel? cancel,
  }) async {
    await file.parent.create(recursive: true);
    Future<int> have() async => await file.exists() ? await file.length() : 0;
    var at = await have();
    if (at > size) {
      await file.writeAsBytes(const []);
      at = 0;
    }
    for (var fails = 0; at < size;) {
      cancel?.check();
      progress?.call(at);
      final before = at;
      try {
        await _rest(path, file, at, size, progress, cancel);
      } on IOException catch (error) {
        // A full disk isn't the connection's fault.
        if (error is FileSystemException) rethrow;
        if (error is _Refused) rethrow;
        if (++fails >= _tries && await have() == before) rethrow;
      } on TimeoutException {
        if (++fails >= _tries && await have() == before) rethrow;
      }
      at = await have();
      if (at > before) fails = 0;
      if (at < size) await _wait(pause * (fails + 1), cancel);
    }
    cancel?.check();
    progress?.call(at);
  }

  /// The [length] bytes from [from] on of the [size] bytes at [path]. A
  /// connection that breaks is tried again. Whether the bytes are the right
  /// ones is for the caller to check.
  Future<Uint8List> part(
    String path, {
    required int from,
    required int length,
    required int size,
    InstallCancel? cancel,
  }) async {
    for (var fails = 1; ; fails++) {
      cancel?.check();
      try {
        return await _part(path, from, length, size, cancel);
      } on IOException catch (error) {
        if (error is _Refused || fails >= _tries) rethrow;
      } on TimeoutException {
        if (fails >= _tries) rethrow;
      }
      await _wait(pause * fails, cancel);
    }
  }

  Future<Uint8List> _part(
    String path,
    int from,
    int length,
    int size,
    InstallCancel? cancel,
  ) async {
    final last = from + length - 1;
    final response = await _get(path, from: from, last: last);
    if (response.statusCode >= 400) await _refuse(response, path);
    // A sign-in page of a network would answer too, with something else.
    final range = response.headers.value(HttpHeaders.contentRangeHeader);
    if (range != 'bytes $from-$last/$size') {
      unawaited(response.listen(null).cancel());
      throw HttpException('${response.statusCode}, ${range ?? 'no part'}');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in _until(response.timeout(quiet), cancel)) {
      bytes.add(chunk);
    }
    if (bytes.length != length) {
      throw HttpException('${bytes.length} bytes, not $length');
    }
    return bytes.takeBytes();
  }

  Future<void> _rest(
    String path,
    File file,
    int at,
    int size,
    void Function(int bytes)? progress,
    InstallCancel? cancel,
  ) async {
    final response = await _get(path, from: at);
    final whole = response.statusCode == HttpStatus.ok;
    if (!whole && response.statusCode != HttpStatus.partialContent) {
      await _refuse(response, path);
    }
    final start = whole ? 0 : at;
    // A sign-in page of a network would answer too, with something else.
    if (response.contentLength != size - start) {
      unawaited(response.listen(null).cancel());
      throw HttpException('${response.contentLength} bytes, not $size');
    }
    final out = await file.open(mode: whole ? FileMode.write : FileMode.append);
    var done = start;
    try {
      await for (final chunk in _until(response.timeout(quiet), cancel)) {
        await out.writeFrom(chunk);
        done += chunk.length;
        progress?.call(done);
      }
    } finally {
      await out.close();
    }
  }

  Future<HttpClientResponse> _get(
    String path, {
    int from = 0,
    int? last,
  }) async {
    final request = await _client.getUrl(base.resolve(path));
    // The file as it is on the server, so its size is known.
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    if (from > 0 || last != null) {
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$from-${last ?? ''}');
    }
    // Some networks set up a connection and then let nothing through.
    return request.close().timeout(
      quiet,
      onTimeout: () {
        request.abort();
        throw TimeoutException(null, quiet);
      },
    );
  }

  Future<Never> _refuse(HttpClientResponse response, String path) async {
    unawaited(response.listen(null).cancel());
    final code = response.statusCode;
    final what = '$code from ${base.host}';
    // Asking again brings the same answer, unless the server is at fault.
    throw code >= 400 && code < 500 ? _Refused(what) : HttpException(what);
  }

  /// [bytes] until [cancel], even when nothing comes at the moment.
  static Stream<List<int>> _until(
    Stream<List<int>> bytes,
    InstallCancel? cancel,
  ) {
    if (cancel == null) return bytes;
    late final StreamSubscription<List<int>> from;
    late final StreamController<List<int>> to;
    void stop() => to.addError(const InstallCancelled());
    to = StreamController(
      onListen: () {
        cancel.addHook(stop);
        from = bytes.listen(to.add, onError: to.addError, onDone: to.close);
        if (cancel.isCancelled) stop();
      },
      onPause: () => from.pause(),
      onResume: () => from.resume(),
      onCancel: () {
        cancel.removeHook(stop);
        return from.cancel();
      },
    );
    return to.stream;
  }

  static Future<void> _wait(Duration time, InstallCancel? cancel) async {
    final over = Completer<void>();
    final timer = Timer(time, over.complete);
    void stop() {
      if (!over.isCompleted) over.complete();
    }

    cancel?.addHook(stop);
    try {
      await over.future;
    } finally {
      timer.cancel();
      cancel?.removeHook(stop);
    }
  }

  void close() => _client.close(force: true);
}

/// The server has no such file, or doesn't give it.
class _Refused extends HttpException {
  const _Refused(super.message);
}
