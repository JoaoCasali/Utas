import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:utas/core/pasta_padrao.dart';

void main() {
  test('Windows: paineis ao lado do executável', () {
    expect(
      pastaPadrao(exe: p.join('C:', 'Apps', 'Utas', 'utas.exe'), isMac: false),
      p.join('C:', 'Apps', 'Utas', 'paineis'),
    );
  });

  test('macOS: Application Support do usuário', () {
    expect(
      pastaPadrao(home: '/Users/ana', isMac: true),
      p.join('/Users/ana', 'Library', 'Application Support', 'Utas', 'paineis'),
    );
  });

  test('garantirPastaPadrao cria a pasta', () async {
    final tmp = await Directory.systemTemp.createTemp('utas_pasta');
    addTearDown(() => tmp.delete(recursive: true));
    final alvo = p.join(tmp.path, 'a', 'paineis');
    final path = await garantirPastaPadrao(pasta: alvo);
    expect(path, alvo);
    expect(Directory(path).existsSync(), isTrue);
  });
}
