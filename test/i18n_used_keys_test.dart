import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Iterable<String> _flat(Map<String, dynamic> d, [String p = '']) sync* {
  for (final e in d.entries) {
    if (e.value is Map<String, dynamic>) {
      yield* _flat(e.value as Map<String, dynamic>, '$p${e.key}.');
    } else {
      yield '$p${e.key}';
    }
  }
}

Set<String> _keys(String lang) {
  final out = <String>{};
  for (final f in Directory('assets/i18n/$lang').listFiles()) {
    final m = f.path.split('/').last.replaceAll('.json', '');
    final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    out.addAll(_flat(j, '$m.'));
  }
  return out;
}

extension on Directory {
  List<File> listFiles() => listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList();
}

void main() {
  test('every literal i18n key used in lib/ exists in id and en', () {
    final id = _keys('id');
    final en = _keys('en');
    final re = RegExp(
        r'''(?:i18n|\bt|tOr)\(\s*['"]([a-z_0-9]+\.[A-Za-z_0-9.]+)['"]''');
    final missing = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      for (final m in re.allMatches(f.readAsStringSync())) {
        final k = m.group(1)!;
        if (!id.contains(k) || !en.contains(k)) missing.add('${f.path}: $k');
      }
    }
    expect(missing, isEmpty);
  });
}
