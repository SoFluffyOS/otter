import 'dart:async';

/// One line of text a program wrote, and whether it ended in a bare
/// carriage return: then the program draws over it next, as a progress
/// meter does.
typedef TerminalLine = ({String text, bool partial});

/// Splits a program's output into lines the way a terminal shows them.
///
/// A line feed ends a line, and so does a carriage return before one. A
/// bare carriage return sends the cursor back to the line's start: the text
/// so far comes out as a partial line, and what follows draws over it.
class TerminalLines extends StreamTransformerBase<String, TerminalLine> {
  const TerminalLines();

  @override
  Stream<TerminalLine> bind(Stream<String> stream) =>
      Stream<TerminalLine>.eventTransformed(stream, _TerminalLineSink.new);
}

class _TerminalLineSink implements EventSink<String> {
  _TerminalLineSink(this._out);

  final EventSink<TerminalLine> _out;
  final _line = StringBuffer();

  /// A carriage return at the end of the last chunk, which may yet turn out
  /// to start a carriage return and line feed pair.
  bool _return = false;

  @override
  void add(String chunk) {
    for (var i = 0; i < chunk.length; i++) {
      final unit = chunk.codeUnitAt(i);
      if (_return) {
        _return = false;
        if (unit == _lineFeed) {
          _end(partial: false);
          continue;
        }
        _end(partial: true);
      }
      if (unit == _lineFeed) {
        _end(partial: false);
      } else if (unit == _carriageReturn) {
        _return = true;
      } else {
        _line.writeCharCode(unit);
      }
    }
  }

  void _end({required bool partial}) {
    final text = _line.toString();
    _line.clear();
    // Returning to the start of an empty line draws nothing.
    if (partial && text.isEmpty) return;
    _out.add((text: text, partial: partial));
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _out.addError(error, stackTrace);

  @override
  void close() {
    // Unfinished text still shows, as a terminal leaves it on screen.
    if (_return || _line.isNotEmpty) {
      _return = false;
      final text = _line.toString();
      _line.clear();
      if (text.isNotEmpty) _out.add((text: text, partial: false));
    }
    _out.close();
  }

  static const _lineFeed = 0x0a, _carriageReturn = 0x0d;
}
