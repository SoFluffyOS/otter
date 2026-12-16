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
      Future<void> check(ResourceId? folder) async {
        for (final item in await library.list(folder)) {
          expect(visited.add(item.id), isTrue);
          if (item.folder) {
            await check(item.id);
            continue;
          }

          final text = await library.open(item.id);
          expect(text.trim(), isNotEmpty);
          titles.add(text.split('\n').first);
        }
      }

      await check(null);
      expect(titles, hasLength(6));
      expect(
        titles,
        containsAll(['Welcome to Otter', 'Packing list', 'Keyboard shortcuts']),
      );
      expect(
        () => library.open(const ResourceId('../welcome.txt')),
        throwsStateError,
      );
      expect(() => library.list(const ResourceId('/')), throwsStateError);
    },
  );
}
