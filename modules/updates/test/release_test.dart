import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otter_install/otter_install.dart';
import 'package:otter_updates/otter_updates.dart';

void main() {
  test('versions go in the order of semantic versioning', () {
    final inOrder = [
      '0.1.0',
      '0.2.0-beta',
      '0.2.0-beta.2',
      '0.2.0-beta.11',
      '0.2.0-rc.1',
      'v0.2.0',
      '0.2.1',
      '0.10.0+7',
      '1.0.0',
    ].map((text) => OtterVersion.tryParse(text)!).toList();
    for (var i = 1; i < inOrder.length; i++) {
      expect(inOrder[i] > inOrder[i - 1], isTrue, reason: '${inOrder[i]}');
      expect(inOrder[i - 1] > inOrder[i], isFalse, reason: '${inOrder[i]}');
    }
    final (a, b) = (
      OtterVersion.tryParse('v0.2.0+2')!,
      OtterVersion.tryParse('0.2.0')!,
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect('$a', '0.2.0');
    expect('${OtterVersion.tryParse('v0.3.0-beta.1')}', '0.3.0-beta.1');
    for (final odd in ['', 'latest', '1', '0.2', '0.2.x', '-1.0.0']) {
      expect(OtterVersion.tryParse(odd), isNull, reason: odd);
    }
  });

  test('a checksum is found by the whole name of its file', () {
    final (a, b) = ('a' * 64, 'B' * 64);
    final list = '$a  Otter-0.3.0.apk\r\n$b *Otter-android.apk\nnonsense\n';
    expect(checksumOf('Otter-android.apk', list), 'b' * 64);
    expect(checksumOf('Otter-0.3.0.apk', list), a);
    expect(checksumOf('android.apk', list), isNull);
  });

  group('GitHub', () {
    late HttpServer server;
    late GithubReleases releases;
    late Object? answer;
    final asked = <(String, String?)>[];

    setUp(() async {
      asked.clear();
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final base = Uri.parse('http://127.0.0.1:${server.port}');
      releases = GithubReleases(api: base, pause: Duration.zero);
      answer = {
        'tag_name': 'v0.3.0',
        'html_url': 'https://github.com/SoFluffyOS/otter/releases/tag/v0.3.0',
        'body': 'What changed',
        'assets': [
          {
            'name': 'Otter-android.apk',
            'browser_download_url': '$base/moved/apk',
            'size': 5,
          },
          {'name': 'odd', 'browser_download_url': 'file:///etc', 'size': 5},
        ],
      };
      server.listen((request) async {
        asked.add((request.uri.path, request.headers.value('user-agent')));
        final response = request.response;
        switch (request.uri.path) {
          case '/moved/apk':
            await response.redirect(base.resolve('/apk'));
            return;
          case '/apk':
            response
              ..contentLength = 5
              ..write('bytes');
          default:
            answer == null
                ? response.statusCode = 403
                : response.write(
                    answer is String ? answer : jsonEncode(answer),
                  );
        }
        await response.close();
      });
    });
    tearDown(() => server.close(force: true));

    test('tells the newest release, and nothing about the person', () async {
      final release = await releases.latest();
      expect(asked, [('/repos/SoFluffyOS/otter/releases/latest', 'Otter')]);
      expect('${release.version}', '0.3.0');
      expect(release.notes, 'What changed');
      expect(release.files.keys, ['Otter-android.apk']);
      final kept = OtterRelease.fromJson(
        jsonDecode(jsonEncode(release.toJson())),
      )!;
      expect(kept.toJson(), release.toJson());
    });

    test('gives its files, wherever it keeps them', () async {
      final file = (await releases.latest()).files.values.single;
      expect(await releases.text(file), 'bytes');
      final folder = Directory.systemTemp.createTempSync('otter_updates');
      addTearDown(() => folder.deleteSync(recursive: true));
      final to = File('${folder.path}/updates/file');
      await releases.download(
        file,
        to,
        progress: (_) {},
        cancel: InstallCancel(),
      );
      expect(to.readAsStringSync(), 'bytes');
    });

    test('anything else is a failure', () async {
      for (final odd in ['<html>Sign in</html>', '[]', '{}', null]) {
        answer = odd;
        await expectLater(releases.latest(), throwsA(isA<NetworkFailed>()));
      }
    });
  });
}
