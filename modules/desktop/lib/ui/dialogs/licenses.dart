import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:sofluffy_ui/sofluffy_ui.dart';
import 'package:otter_desktop/l10n/l10n.dart';

/// Filter notices by package, keeping each matching license intact.
Future<void> showLicenses(BuildContext context) =>
    DialogCard.show<void>(context, builder: (_) => const _Licenses());

typedef _Line = ({String text, int? indent});
typedef _Notice = ({List<String> names, List<_Line> lines});

class _Licenses extends StatefulWidget {
  const _Licenses();

  @override
  State<_Licenses> createState() => _LicensesState();
}

class _LicensesState extends State<_Licenses> {
  final _header = GlobalKey();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  late final _licenses = _load();
  String _query = '';

  static Future<List<_Notice>> _load() async => [
    await for (final entry in LicenseRegistry.licenses)
      (
        names: [for (final name in entry.packages) name.toLowerCase()],
        lines: [
          (text: entry.packages.join(', '), indent: null),
          for (final paragraph in entry.paragraphs)
            (text: paragraph.text, indent: paragraph.indent),
        ],
      ),
  ];

  @override
  void initState() {
    super.initState();
    _search.addListener(() {
      final query = _search.text.trim().toLowerCase();
      if (_query == query) return;
      setState(() => _query = query);
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: DialogCard(
        maxWidth: 560,
        content: SizedBox(height: 500, child: LayoutBuilder(builder: _body)),
      ),
    ),
  );

  Widget _body(BuildContext context, BoxConstraints box) {
    final header = ColoredBox(
      key: _header,
      color: context.palette.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  context.otterDesktopL10n.licensesTitle,
                  style: context.fluffyTheme.typography.headline6,
                ),
              ),
              DialogActions.button(
                label: context.otterDesktopL10n.licensesClose,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DesktopSearch(
            controller: _search,
            hint: context.otterDesktopL10n.licensesSearch,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
    // The header must be able to scroll away in landscape with the IME open.
    final scale = MediaQuery.textScalerOf(context).scale(14);
    return CustomScrollView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (box.maxHeight > scale * 14 && box.maxWidth > scale * 14)
          PinnedHeaderSliver(child: header)
        else
          SliverToBoxAdapter(child: header),
        FutureBuilder(
          future: _licenses,
          builder: (context, snapshot) => switch (snapshot) {
            AsyncSnapshot(hasError: true) => SliverToBoxAdapter(
              child: Text(context.otterDesktopL10n.licensesLoadFailed),
            ),
            AsyncSnapshot(:final data?) => _notices(data),
            _ => SliverToBoxAdapter(
              child: Center(
                child: Semantics(
                  label: context.otterDesktopL10n.licensesLoading,
                  child: const FluffySpinner(size: 24),
                ),
              ),
            ),
          },
        ),
      ],
    );
  }

  Widget _notices(List<_Notice> data) {
    // A search for Inter should reach the font before any plugin interface.
    final matches = <_Line>[];
    final partial = <_Line>[];
    for (final notice in data) {
      if (_query.isEmpty || notice.names.contains(_query)) {
        matches.addAll(notice.lines);
      } else if (notice.names.any((name) => name.contains(_query))) {
        partial.addAll(notice.lines);
      }
    }
    matches.addAll(partial);
    if (matches.isEmpty) {
      return SliverToBoxAdapter(
        child: Semantics(
          liveRegion: true,
          child: Text(context.otterDesktopL10n.licensesNoMatch),
        ),
      );
    }
    return SliverList.builder(
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final line = matches[index];
        final indent = line.indent;
        final title = indent == null;
        return Padding(
          padding: EdgeInsets.only(
            top: title && index > 0 ? 24 : 0,
            bottom: 8,
            left: indent == null || indent < 0 ? 0 : indent * 12,
          ),
          child: Semantics(
            header: title,
            child: Text(
              line.text,
              textAlign: indent == LicenseParagraph.centeredIndent
                  ? TextAlign.center
                  : TextAlign.start,
              style: TextStyle(
                fontSize: title ? 14 : 12,
                fontWeight: title ? .w600 : .w400,
                color: title ? null : context.palette.secondaryText,
              ),
            ),
          ),
        );
      },
    );
  }
}
