import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_desktop/otter_desktop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every sample is reachable and opens offline from the asset bundle',
    () async {
      final library = DocumentLibrary();
      final visited = <ResourceId>{};
      final titles = <String>[];
      Future<void> check(ResourceId folder) async {
        for (final item in await library.list(folder)) {
          expect(visited.add(item.id), isTrue);
          final trail = await library.ancestors(item.id);
          expect(trail.first.id, library.root);
          expect(trail.last.id, item.id);
          if (item.folder) {
            await check(item.id);
            continue;
          }

          final text = await library.readText(item.id);
          expect(text.trim(), isNotEmpty);
          expect(item.size, greaterThan(0));
          titles.add(text.split('\n').first);
        }
      }

      await check(library.root);
      expect(titles, hasLength(6));
      expect(
        titles,
        containsAll(['Welcome to Otter', 'Packing list', 'Keyboard shortcuts']),
      );
      expect(library.can(FileCapability.write), isFalse);
      await expectLater(
        library.readText(const ResourceId('../welcome.txt')),
        throwsA(isA<FileProblem>()),
      );
      await expectLater(
        library.list(const ResourceId('/')),
        throwsA(isA<FileProblem>()),
      );
    },
  );
}
