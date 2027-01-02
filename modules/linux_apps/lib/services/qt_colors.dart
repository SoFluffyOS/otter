import 'dart:ui';

import 'package:otter_linux_apps/services/own_files.dart';

/// KDE's color file. Qt reads it by itself when `QT_QPA_PLATFORMTHEME` is
/// `kde`, without a package of KDE's. It has neither a light nor a dark to ask
/// for, only colors: these are close to those of GTK's programs, so that they
/// fit beside each other, with Otter's own [accent].
String qtColors({required bool dark, required Color accent}) =>
    '''
$ownFileMark
[General]
ColorScheme=Otter

[Icons]
Theme=${dark ? 'breeze-dark' : 'breeze'}

[KDE]
SingleClick=false
widgetStyle=Fusion
${_groups(dark: dark, accent: accent)}''';

/// The same colors as one of the schemes of KDE's own programs. They don't
/// look at the file above: they take the scheme called `BreezeDark` or
/// `BreezeLight`, and change between them while they are open.
String kdeScheme({required bool dark, required Color accent}) =>
    '''
$ownFileMark
[General]
Name=Otter ${dark ? 'Dark' : 'Light'}
${_groups(dark: dark, accent: accent)}''';

String _groups({required bool dark, required Color accent}) {
  final selected = _rgb(accent);
  final onSelected = _rgb(_readableOn(accent));
  final (
    :window,
    :view,
    :button,
    :text,
    :quiet,
    :visited,
    :bad,
    :warning,
    :good,
  ) = dark
      ? _dark
      : _light;
  String group(String name, String background, String other, String text) =>
      '''

[Colors:$name]
BackgroundAlternate=$other
BackgroundNormal=$background
DecorationFocus=$selected
DecorationHover=$selected
ForegroundActive=$selected
ForegroundInactive=$quiet
ForegroundLink=$selected
ForegroundNegative=$bad
ForegroundNeutral=$warning
ForegroundNormal=$text
ForegroundPositive=$good
ForegroundVisited=$visited
''';
  return [
    for (final name in ['Window', 'Header', 'Complementary'])
      group(name, window, button, text),
    group('View', view, window, text),
    group('Button', button, window, text),
    group('Tooltip', button, window, text),
    '''

[Colors:Selection]
BackgroundAlternate=$selected
BackgroundNormal=$selected
ForegroundInactive=$onSelected
ForegroundLink=$onSelected
ForegroundNormal=$onSelected
ForegroundVisited=$onSelected
''',
  ].join();
}

String _rgb(Color color) => [
  for (final part in [color.r, color.g, color.b]) (part * 255).round(),
].join(',');

/// White or nearly black, whichever stands out more from [color].
Color _readableOn(Color color) {
  const white = Color(0xffffffff), black = Color(0xff1e1e20);
  final light = color.computeLuminance() + .05;
  return 1.05 / light >= light / (black.computeLuminance() + .05)
      ? white
      : black;
}

const _dark = (
  window: '42,42,44',
  view: '30,30,32',
  button: '58,58,61',
  text: '238,238,240',
  quiet: '154,154,160',
  visited: '190,150,240',
  bad: '255,123,99',
  warning: '248,228,92',
  good: '143,240,164',
);

const _light = (
  window: '246,245,244',
  view: '255,255,255',
  button: '235,235,237',
  text: '46,52,54',
  quiet: '112,112,118',
  visited: '119,80,160',
  bad: '192,28,40',
  warning: '156,110,3',
  good: '27,133,83',
);
