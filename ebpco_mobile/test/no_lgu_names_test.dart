import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The generic app is ONE store build for every municipality: no real LGU's
/// name, seal, photo or form may be compiled in (the backend's
/// no-lgu-hardcoding guard, for the app). Every LGU fact comes from `GET /lgu`
/// at run time; tests use the sample LGU preset (San Jose, Batangas, made up
/// for development), which is the one place name allowed.
///
/// The names are assembled so this file does not itself contain them.
final _names = [
  ['cas', 'tilla'],
  ['sor', 'sogon'],
  ['teresa', '-rizal'],
  ['teresa', 'rizal'],
  ['tay', 'tay'],
  ['puerto ', 'princesa'],
  ['leg', 'azpi'],
  ['cumad', 'cad'],
].map((parts) => parts.join()).toList();

final _pattern = RegExp(_names.map(RegExp.escape).join('|'), caseSensitive: false);

/// The app's own text: its code, tests, manifest, store-facing names and
/// display strings. The Android package path (an internal identifier, not
/// shown anywhere) and the historical notes under docs/ are not scanned.
List<File> _scanned() => [
      for (final dir in ['lib', 'test'])
        ...Directory(dir).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')),
      File('pubspec.yaml'),
      File('android/app/src/main/AndroidManifest.xml'),
      File('ios/Runner/Info.plist'),
      ...Directory('android/app/src/main/res').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.xml')),
    ];

void main() {
  test('the guard catches what it is for, and not the sample preset', () {
    expect(_pattern.hasMatch(['Municipality of ', 'Cas', 'tilla'].join()), isTrue);
    expect(_pattern.hasMatch('Municipality of San Jose, Batangas'), isFalse);
  });

  test('no real LGU is named in the app\'s code, tests, manifest or display strings', () {
    final found = <String>[];
    for (final file in _scanned()) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_pattern.hasMatch(lines[i])) found.add('${file.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(found, isEmpty);
  });

  test('no bundled file is named for an LGU', () {
    final files = Directory('assets').listSync(recursive: true).map((f) => f.path).where(_pattern.hasMatch).toList();
    expect(files, isEmpty);
  });
}
