import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib/core/ e lib/models/ não importam Flutter', () {
    final arquivos = Directory('lib/core')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    expect(arquivos, isNotEmpty);
    for (final f in arquivos) {
      final texto = f.readAsStringSync();
      expect(
        RegExp(r'''import\s+['"]package:flutter/''').hasMatch(texto),
        isFalse,
        reason: '${f.path} importa Flutter',
      );
    }
  });
}
