import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';

/// Every license registered with [LicenseRegistry], in one scrolling list.
Future<void> showLicenses(BuildContext context) =>
    DialogCard.show<void>(context, builder: (_) => const _Licenses());

typedef _Line = ({String text, bool title, double indent});

class _Licenses extends StatefulWidget {
  const _Licenses();

  @override
  State<_Licenses> createState() => _LicensesState();
}

class _LicensesState extends State<_Licenses> {
  late final Future<List<_Line>> _lines = _load();

  static Future<List<_Line>> _load() async => [
    await for (final entry in LicenseRegistry.licenses) ...[
      (text: entry.packages.join(', '), title: true, indent: 0),
      for (final paragraph in entry.paragraphs)
        (
          text: paragraph.text,
          title: false,
          // Centered paragraphs use a negative indent.
          indent: paragraph.indent < 0 ? 0 : paragraph.indent * 12,
        ),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DialogCard(
      title: const Text('Licenses'),
      maxWidth: 560,
      content: SizedBox(
        height: 420,
        child: FutureBuilder(
          future: _lines,
          builder: (context, snapshot) => switch (snapshot) {
            AsyncSnapshot(hasError: true) => const Center(
              child: Text('Could not load licenses'),
            ),
            AsyncSnapshot(:final data?) => ListView.builder(
              itemCount: data.length,
              itemBuilder: (context, index) {
                final line = data[index];
                return Padding(
                  padding: EdgeInsets.only(
                    top: line.title && index > 0 ? 24 : 0,
                    bottom: 8,
                    left: line.indent,
                  ),
                  child: Text(
                    line.text,
                    style: TextStyle(
                      fontSize: line.title ? 14 : 12,
                      fontWeight: line.title ? .w600 : .w400,
                      color: line.title ? null : palette.secondaryText,
                    ),
                  ),
                );
              },
            ),
            _ => Center(
              child: Semantics(
                label: 'Loading licenses',
                child: const FluffySpinner(size: 24),
              ),
            ),
          },
        ),
      ),
      actions: [
        DialogActions(
          primary: DialogActions.button(
            label: 'Close',
            isPrimary: true,
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ],
    );
  }
}
