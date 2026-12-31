import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/widgets.dart';

/// A line of a release's notes. [parts] are its words, strong or not.
typedef NotesLine = ({
  bool heading,
  bool bullet,
  List<({String text, bool strong})> parts,
});

/// Reads a release's Markdown, as much of it as the changelog uses:
/// headings, lists and strong words. Links and code show as their words.
List<NotesLine> readNotes(String notes) => [
  for (final raw in notes.split('\n'))
    if (raw.trim() case final line when line.isNotEmpty) _line(line),
];

NotesLine _line(String line) {
  final heading = RegExp(r'^#{1,6}\s+').matchAsPrefix(line);
  final bullet = RegExp(r'^[-*+]\s+').matchAsPrefix(line);
  final words = line
      .substring(heading?.end ?? bullet?.end ?? 0)
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m.group(1)!)
      .replaceAll('`', '');
  return (
    heading: heading != null,
    bullet: bullet != null,
    parts: [
      for (final (i, text) in words.split('**').indexed)
        if (text.isNotEmpty) (text: text, strong: i.isOdd),
    ],
  );
}

/// What's new in a release, from its Markdown [notes].
class ReleaseNotes extends StatelessWidget {
  const ReleaseNotes(this.notes, {super.key});

  final String notes;

  @override
  Widget build(BuildContext context) {
    final quiet = context.palette.secondaryText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        for (final (i, line) in readNotes(notes).indexed)
          if (line.heading)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: _words(line, const TextStyle(fontWeight: FontWeight.w500)),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (line.bullet)
                  ExcludeSemantics(
                    child: Text(
                      '•  ',
                      style: TextStyle(
                        fontWeight: FontWeight.w400,
                        color: quiet,
                      ),
                    ),
                  ),
                Expanded(
                  child: _words(
                    line,
                    TextStyle(fontWeight: FontWeight.w400, color: quiet),
                    strong: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: context.palette.onSurface,
                    ),
                  ),
                ),
              ],
            ),
      ],
    );
  }

  Widget _words(NotesLine line, TextStyle style, {TextStyle? strong}) =>
      Text.rich(
        TextSpan(
          children: [
            for (final part in line.parts)
              TextSpan(text: part.text, style: part.strong ? strong : null),
          ],
        ),
        style: style,
      );
}
