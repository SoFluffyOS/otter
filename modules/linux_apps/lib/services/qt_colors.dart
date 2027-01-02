import 'package:otter_linux_apps/services/own_files.dart';

/// KDE's color file. Qt reads it by itself when `QT_QPA_PLATFORMTHEME` is
/// `kde`, without a package of KDE's, and KDE's own programs do too. It has
/// neither a light nor a dark to ask for, only colors: these are close to
/// those of GTK's programs, so that they fit beside each other.
String qtColors({required bool dark}) {
  final (
    :window,
    :view,
    :button,
    :text,
    :quiet,
    :link,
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
DecorationFocus=$_accent
DecorationHover=$_accent
ForegroundActive=$link
ForegroundInactive=$quiet
ForegroundLink=$link
ForegroundNegative=$bad
ForegroundNeutral=$warning
ForegroundNormal=$text
ForegroundPositive=$good
ForegroundVisited=$visited
''';
  return [
    '''
$ownFileMark
[General]
ColorScheme=Otter

[Icons]
Theme=${dark ? 'breeze-dark' : 'breeze'}

[KDE]
SingleClick=false
widgetStyle=Fusion
''',
    for (final name in ['Window', 'Header', 'Complementary'])
      group(name, window, button, text),
    group('View', view, window, text),
    group('Button', button, window, text),
    group('Tooltip', button, window, text),
    '''

[Colors:Selection]
BackgroundAlternate=$_accent
BackgroundNormal=$_accent
ForegroundInactive=$_white
ForegroundLink=$_white
ForegroundNormal=$_white
ForegroundVisited=$_white
''',
  ].join();
}

const _accent = '53,132,228', _white = '255,255,255';

const _dark = (
  window: '42,42,44',
  view: '30,30,32',
  button: '58,58,61',
  text: '238,238,240',
  quiet: '154,154,160',
  link: '120,174,237',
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
  link: '27,106,203',
  visited: '119,80,160',
  bad: '192,28,40',
  warning: '156,110,3',
  good: '27,133,83',
);
