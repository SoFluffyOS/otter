import 'dart:io';

import 'package:fluffy_desktop/fluffy_desktop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_linux_apps/otter_linux_apps.dart';
import 'package:otter_linux_apps/services/key_codes.dart';
import 'package:wayland_server/wayland_server.dart';

import 'program.dart';

void main() {
  late Directory dir;
  late WaylandServer server;
  late LinuxCompositor compositor;
  late Program program;
  late LinuxWindow window;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('otter_text');
    final keymap = File('${dir.path}/keymap.xkb')
      ..writeAsBytesSync([...'xkb_keymap {};'.codeUnits, 0]);
    server = WaylandServer();
    compositor = LinuxCompositor(server, keymap: keymap);
    program = Program(server);
    openToplevel(program, 'Typing');
    program
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 1, [41])
      ..bind('zwp_text_input_manager_v3', 1, 42)
      ..request(42, ZwpTextInputManagerV3.iface, 1, [43, 40]);
    window = compositor.windows.single;
  });

  tearDown(() {
    server.close();
    compositor.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps a pool open until the server lets it go.
    }
  });

  /// The program focuses a field: enable, an email content type, commit.
  void editField() => program
    ..request(43, ZwpTextInputV3.iface, 1, [])
    ..request(43, ZwpTextInputV3.iface, 5, [0, 6])
    ..request(43, ZwpTextInputV3.iface, 7, []);

  /// The keys the program got, as (Linux key code, pressed).
  List<(int, int)> keys() => [
    for (final e in program.events)
      if (e.objectId == 41 && e.opcode == 3)
        if (decodeArgs(WlKeyboard.iface.events[3].args, e.body, []) case [
          _,
          _,
          final int key,
          final int state,
        ])
          (key, state),
  ];

  /// What the keys pressed so far type, Backspace as `<`.
  String typed() {
    final letters = {
      for (final each in 'abcdefghijklmnopqrstuvwxyz '.runes)
        linuxKeyFor(each)!.code: String.fromCharCode(each),
      14: '<',
    };
    return [
      for (final (key, state) in keys())
        if (state == 1) letters[key] ?? '?',
    ].join();
  }

  List<List<Object?>> events(int opcode) => [
    for (final e in program.events)
      if (e.objectId == 43 && e.opcode == opcode)
        decodeArgs(ZwpTextInputV3.iface.events[opcode].args, e.body, []),
  ];

  test('the field being edited reaches its window, and what is typed '
      'reaches the program', () {
    window.focus();
    expect(events(0), [
      [6],
    ], reason: 'enter on the toplevel surface');
    expect(window.textField, isNull);
    editField();
    expect(window.textField?.purpose, 6);

    window.editText(before: 'é', after: 'x', commit: 'hi', preedit: 'wor');
    expect(events(4), [
      [2, 1],
    ], reason: 'é is two bytes');
    expect(events(3), [
      ['hi'],
    ]);
    expect(events(2), [
      ['wor', 3, 3],
    ]);
    expect(events(5), [
      [1],
    ], reason: 'done echoes the one commit');

    program
      ..request(43, ZwpTextInputV3.iface, 2, [])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    expect(window.textField, isNull);
    expect(program.failed, isFalse);
  });

  testWidgets('the on-screen keyboard opens for the field and types into '
      'it', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    editField();
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue);
    expect(
      t.testTextInput.setClientArgs?['inputType']?['name'],
      'TextInputType.emailAddress',
    );

    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'helo',
        composing: TextRange(start: 0, end: 4),
      ),
    );
    expect(
      typed(),
      'helo',
      reason:
          'a program that keeps its text to itself '
          'gets keys, also for the word being composed',
    );
    expect(events(2), isEmpty);
    t.testTextInput.updateEditingValue(const TextEditingValue(text: 'hello '));
    expect(typed(), 'helo<lo ');
    t.testTextInput.updateEditingValue(const TextEditingValue(text: 'hello 你'));
    expect(events(4), isEmpty);
    expect(events(3), [
      ['你'],
    ], reason: 'no key types it');
    program.events.clear();

    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'hello 你 t',
        selection: TextSelection.collapsed(offset: 9),
      ),
    );
    program.events.clear();
    await t.testTextInput.receiveAction(TextInputAction.done);
    expect(keys(), [(28, 1), (28, 0)], reason: 'Enter down and up');
    // The next line's words are new to the keyboard. This one was typed
    // before it heard.
    expect(t.testTextInput.editingState?['text'], isEmpty);
    program.events.clear();
    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'hello 你 te',
        selection: TextSelection.collapsed(offset: 10),
      ),
    );
    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'j',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    expect(typed(), 'ej');
    // So are those after a key of a real keyboard.
    t.testTextInput.log.clear();
    await t.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    expect(t.testTextInput.log, isEmpty);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(t.testTextInput.log, hasLength(1));
    expect(t.testTextInput.editingState?['text'], isEmpty);

    program
      ..request(43, ZwpTextInputV3.iface, 2, [])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    await t.pump();
    expect(t.testTextInput.isVisible, isFalse);
  });

  testWidgets('the keyboard starts from the field\'s text and follows the '
      'program when its cursor moves', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    program
      ..request(43, ZwpTextInputV3.iface, 1, [])
      ..request(43, ZwpTextInputV3.iface, 3, ['hé!', 4, 4])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    await t.pump();
    expect(t.testTextInput.editingState?['text'], 'hé!');
    expect(t.testTextInput.editingState?['selectionBase'], 3);

    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'hé',
        selection: TextSelection.collapsed(offset: 2),
      ),
    );
    expect(events(4).last, [1, 0]);

    // A tap in the program put its cursor after the h.
    program
      ..request(43, ZwpTextInputV3.iface, 3, ['hé', 1, 1])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    await t.pump();
    expect(
      t.testTextInput.editingState?['selectionBase'],
      3,
      reason: 'what Otter sent may still be on its way',
    );
    await t.pump(const Duration(milliseconds: 500));
    expect(t.testTextInput.editingState?['selectionBase'], 1);
  });

  testWidgets('a long text starts over once typing pauses, and loses no '
      'letter', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    // A terminal, which doesn't say what text it has.
    editField();
    await t.pump();
    String type(String text) {
      program.events.clear();
      t.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        ),
      );
      return typed();
    }

    final long = 'abcdefg ' * 9;
    expect(type(long), long);
    expect(type('${long}x'), 'x');
    t.testTextInput.log.clear();
    await t.pump(const Duration(milliseconds: 300));
    expect(t.testTextInput.log, isEmpty, reason: 'more may come');
    await t.pump(const Duration(milliseconds: 100));
    expect(t.testTextInput.editingState?['text'], isEmpty);

    // Typed before the keyboard heard, and after.
    expect(type('${long}xy'), 'y');
    expect(type('${long}xyz'), 'z');
    expect(type('a'), 'a');
    expect(type('ab'), 'b');
    await t.pump(const Duration(milliseconds: 500));
  });

  testWidgets('the word being composed is the program\'s text, and the '
      'keyboard follows when a tap moves the cursor in it', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    program
      ..request(43, ZwpTextInputV3.iface, 1, [])
      ..request(43, ZwpTextInputV3.iface, 3, ['', 0, 0])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    await t.pump();
    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'hel',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      ),
    );
    expect(events(3).last, ['hel']);
    final sent = t.testTextInput.log.length;

    // The program agrees: nothing changes.
    program
      ..request(43, ZwpTextInputV3.iface, 3, ['hel', 3, 3])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    await t.pump(const Duration(milliseconds: 500));
    expect(t.testTextInput.log.length, sent);

    // A tap put the cursor after the h.
    program
      ..request(43, ZwpTextInputV3.iface, 3, ['hel', 1, 1])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    await t.pump(const Duration(milliseconds: 500));
    expect(t.testTextInput.editingState?['text'], 'hel');
    expect(t.testTextInput.editingState?['selectionBase'], 1);
    expect(t.testTextInput.editingState?['composingBase'], -1);
  });

  testWidgets('the keyboard finishes the word it is composing when the '
      'program enables its field again', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    program
      ..request(43, ZwpTextInputV3.iface, 1, [])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    await t.pump();
    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'hel',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      ),
    );
    // A tap: the program resets its field.
    program
      ..request(43, ZwpTextInputV3.iface, 1, [])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    await t.pump();
    expect(typed(), 'hel', reason: 'once');
    expect(t.testTextInput.editingState?['text'], 'hel');
    expect(t.testTextInput.editingState?['composingBase'], -1);
    expect(t.testTextInput.isVisible, isTrue);
  });

  testWidgets('a tap in a GTK program opens the keyboard when it lands in '
      'the field, not on a button beside it', (t) async {
    final gtk = Program(server);
    openToplevel(gtk, 'Calculator');
    gtk
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 1, [41])
      // GTK's input method has a registry of its own.
      ..request(1, WlDisplay.iface, 1, [44])
      ..bind('zwp_text_input_manager_v3', 1, 42, registry: 44)
      ..request(42, ZwpTextInputManagerV3.iface, 1, [43, 40]);
    void enable() => gtk
      ..request(43, ZwpTextInputV3.iface, 1, [])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    void disable() => gtk
      ..request(43, ZwpTextInputV3.iface, 2, [])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    final calculator = compositor.windows.last;
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: calculator),
      ),
    );
    final view = find.byType(LinuxWindowView);
    await t.pump();
    enable();
    expect(calculator.tellsTaps, isTrue);

    // On a button, which types into the field.
    await t.tap(view);
    gtk
      ..request(43, ZwpTextInputV3.iface, 3, ['7', 1, 1])
      ..request(43, ZwpTextInputV3.iface, 7, []);
    await t.pump();
    expect(t.testTextInput.hasAnyClients, isFalse);

    // In the field.
    await t.tap(view);
    enable();
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue);

    // Put away, it comes back for the field alone.
    t.testTextInput.hide();
    await t.tap(view);
    await t.pump();
    expect(t.testTextInput.isVisible, isFalse);
    await t.tap(view);
    enable();
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue);

    // From one field to the next it stays.
    disable();
    enable();
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue);

    // After a menu, the field is back without a tap in it.
    disable();
    await t.pump(const Duration(seconds: 1));
    expect(t.testTextInput.hasAnyClients, isFalse);
    enable();
    await t.pump();
    expect(t.testTextInput.hasAnyClients, isFalse);

    // Firefox turns a field on once, after the tap that chose it.
    disable();
    await t.tap(view);
    await t.pump(const Duration(milliseconds: 200));
    enable();
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue);

    // One that comes on by itself later is nobody's wish.
    disable();
    await t.tap(view);
    await t.pump(const Duration(seconds: 2));
    enable();
    await t.pump();
    expect(t.testTextInput.hasAnyClients, isFalse);
    expect(gtk.failed, isFalse);
  });

  group('a Qt program, which speaks text-input v2', () {
    late Program qt;
    late LinuxWindow passwords;

    void ask(int opcode, [List<Object?> args = const []]) =>
        qt.request(43, ZwpTextInputV2.iface, opcode, args);
    void enable() => ask(1, [6]);
    void disable() => ask(2, [6]);
    void show() => ask(3);

    /// The field says it holds [text], and why it says so now.
    void tell(
      String text, {
      int? cursor,
      int purpose = 0,
      int reason = ZwpTextInputV2UpdateState.change,
    }) {
      final at = cursor ?? text.length;
      ask(5, [text, at, at]);
      ask(6, [0, purpose]);
      ask(9, [0, reason]);
    }

    List<List<Object?>> heard(int opcode) => [
      for (final e in qt.events)
        if (e.objectId == 43 && e.opcode == opcode)
          decodeArgs(ZwpTextInputV2.iface.events[opcode].args, e.body, []),
    ];

    setUp(() {
      qt = Program(server);
      openToplevel(qt, 'Passwords');
      qt
        ..bind('wl_seat', 7, 40)
        ..request(40, WlSeat.iface, 1, [41])
        ..bind('zwp_text_input_manager_v2', 1, 42)
        ..request(42, ZwpTextInputManagerV2.iface, 1, [43, 40]);
      passwords = compositor.windows.last;
    });

    test('has its field known, and gets what is typed', () {
      passwords.focus();
      expect(heard(0).single.last, 6, reason: 'enter on its surface');
      enable();
      tell('né', cursor: 3, purpose: ZwpTextInputV2ContentPurpose.terminal);
      expect(passwords.tellsTaps, isTrue);
      expect(
        passwords.textField?.purpose,
        ZwpTextInputV3ContentPurpose.terminal,
      );
      expect(passwords.surroundingText, (text: 'né', cursor: 2));

      passwords.editText(before: 'é', commit: 'o');
      expect(heard(8), [
        [2, 0],
      ], reason: 'é is two bytes');
      expect(heard(6), [
        ['o'],
      ]);
      passwords.editText(before: 'o');
      expect(heard(6).last, [''], reason: 'what makes the deletion happen');
      expect(heard(3), isEmpty);
      passwords.editText(preedit: 'wor');
      passwords.editText();
      expect(heard(3), [
        ['wor', 'wor'],
        ['', ''],
      ]);

      disable();
      expect(passwords.textField, isNull);
      expect(qt.failed, isFalse);
    });

    testWidgets('opens the keyboard for a tap in its field, not on a button '
        'beside it', (t) async {
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: LinuxWindowView(window: passwords),
        ),
      );
      final view = find.byType(LinuxWindowView);
      await t.pump();
      enable();
      tell('', reason: ZwpTextInputV2UpdateState.enter);

      // On a button, which writes into the field.
      await t.tap(view);
      tell('7');
      await t.pump();
      expect(t.testTextInput.hasAnyClients, isFalse);

      // In the field.
      await t.tap(view);
      show();
      await t.pump();
      expect(t.testTextInput.isVisible, isTrue);
      expect(t.testTextInput.editingState?['text'], '7');

      // Put away, it comes back for the field alone.
      t.testTextInput.hide();
      await t.tap(view);
      await t.pump();
      expect(t.testTextInput.isVisible, isFalse);
      await t.tap(view);
      show();
      await t.pump();
      expect(t.testTextInput.isVisible, isTrue);

      // Qt asks for it at every key too: not for one of a real keyboard.
      t.testTextInput.hide();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      show();
      await t.pump();
      expect(t.testTextInput.isVisible, isFalse);

      disable();
      await t.pump();
      expect(t.testTextInput.hasAnyClients, isFalse);

      // A tap that moves the cursor from a button into a field.
      await t.tap(view);
      enable();
      show();
      tell('', reason: ZwpTextInputV2UpdateState.enter);
      await t.pump();
      expect(t.testTextInput.isVisible, isTrue);
      expect(qt.failed, isFalse);
    });
  });

  testWidgets('a field clicked with a mouse opens no on-screen keyboard, '
      'so a real keyboard\'s keys go straight to the program', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.tap(find.byType(LinuxWindowView), kind: PointerDeviceKind.mouse);
    await t.pump();
    editField();
    await t.pump();
    expect(t.testTextInput.hasAnyClients, isFalse);

    // A tap with a finger then opens it.
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue);

    // And a click closes it again.
    await t.tap(find.byType(LinuxWindowView), kind: PointerDeviceKind.mouse);
    await t.pump();
    expect(t.testTextInput.hasAnyClients, isFalse);
  });

  testWidgets('a window takes the keyboard when it opens, without the '
      'on-screen keyboard', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.pump();
    expect(events(0), [
      [6],
    ], reason: 'the program heard its surface has the keyboard');
    editField();
    await t.pump();
    expect(t.testTextInput.hasAnyClients, isFalse);
  });

  testWidgets('keys an on-screen keyboard sends reach the program by what '
      'they mean', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    await simulateKeyDownEvent(
      LogicalKeyboardKey.backspace,
      physicalKey: PhysicalKeyboardKey.mediaPlayPause,
    );
    final key = program.events.lastWhere(
      (e) => e.objectId == 41 && e.opcode == 3,
    );
    expect(decodeArgs(WlKeyboard.iface.events[3].args, key.body, [])[2], 14);
  });

  testWidgets('a shortcut of the desktop over a program leaves no key held in '
      'it', (t) async {
    final apps = LinuxApps(compositor);
    final controller = DesktopController(apps);
    final preferences = DesktopPreferences();
    apps.attach(controller);
    addTearDown(() {
      controller.dispose();
      apps.dispose();
      preferences.dispose();
    });
    await t.pumpWidget(
      DesktopApp(
        localizationsDelegates: linuxAppsL10nDelegates,
        home: FluffyDesktop(controller: controller, preferences: preferences),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(LinuxWindowView), findsOneWidget);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyL);
    await t.pumpAndSettle();
    expect(find.byType(EditableText), findsOneWidget, reason: 'the launcher');
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyL);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(keys(), [(29, 1), (42, 1), (29, 0), (42, 0)]);
  });

  testWidgets('a key known only by its character types it', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    await simulateKeyDownEvent(
      LogicalKeyboardKey.slash,
      physicalKey: PhysicalKeyboardKey.mediaPlayPause,
      character: '?',
    );
    expect(keys(), [(42, 1), (53, 1), (53, 0), (42, 0)]);
  });

  testWidgets('a character no key types goes to the program\'s field as '
      'text', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    // A mouse, as the phone's touchpad is: no keyboard of its own opens.
    await t.tap(find.byType(LinuxWindowView), kind: PointerDeviceKind.mouse);
    await t.pump();
    editField();
    await t.pump();
    expect(t.testTextInput.hasAnyClients, isFalse);
    await simulateKeyDownEvent(
      LogicalKeyboardKey.keyA,
      physicalKey: PhysicalKeyboardKey.mediaPlayPause,
      character: '語',
    );
    expect(events(3), [
      ['語'],
    ]);
    expect(keys(), isEmpty);
  });

  testWidgets('Ctrl and a letter from a keyboard without scan codes are '
      'Ctrl and that letter', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LinuxWindowView(window: window),
      ),
    );
    await t.tap(find.byType(LinuxWindowView));
    await t.pump();
    const none = PhysicalKeyboardKey.mediaPlayPause;
    await simulateKeyDownEvent(
      LogicalKeyboardKey.controlLeft,
      physicalKey: PhysicalKeyboardKey.mediaStop,
    );
    // Ctrl leaves the letter without a character.
    await simulateKeyDownEvent(LogicalKeyboardKey.keyC, physicalKey: none);
    await simulateKeyUpEvent(LogicalKeyboardKey.keyC, physicalKey: none);
    await simulateKeyUpEvent(
      LogicalKeyboardKey.controlLeft,
      physicalKey: PhysicalKeyboardKey.mediaStop,
    );
    expect(keys(), [(29, 1), (46, 1), (46, 0), (29, 0)]);
  });

  test('text from the keyboard goes as keys to a window whose program '
      'has no field open, though another has', () {
    editField();
    final other = Program(server);
    openToplevel(other, 'Plain');
    other
      ..bind('wl_seat', 7, 40)
      ..request(40, WlSeat.iface, 1, [41]);
    final plain = compositor.windows.last..editText(commit: 'a');
    expect(plain.title, 'Plain');
    expect(program.count(43, 3), 0, reason: 'no text for the other field');
    final typed = [
      for (final e in other.events)
        if (e.objectId == 41 && e.opcode == 3)
          decodeArgs(WlKeyboard.iface.events[3].args, e.body, []).sublist(2),
    ];
    expect(typed, [
      [30, 1],
      [30, 0],
    ]);
  });
}
