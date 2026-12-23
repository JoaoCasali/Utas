import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:utas/core/notificacao.dart';
import 'package:utas/services/utas_uri.dart';

void main() {
  final caminho = p.absolute('painel prs.json');

  test('toast só tem launch com o protocolo registrado', () {
    expect(
      toastXml('oi', path: caminho, registrado: false),
      isNot(contains('launch=')),
    );
    expect(toastXml('oi'), isNot(contains('launch=')));
    final xml = toastXml('oi', path: caminho, registrado: true);
    expect(xml, contains('activationType="protocol"'));
    expect(xml, contains('launch="utas:'));
  });

  test('a mensagem é escapada', () {
    expect(toastXml('a<b & "c"'), contains('a&lt;b &amp; "c"'));
  });

  test('endereço com espaço e acento dá a volta por pathFromUtasArg', () {
    final path = p.absolute(p.join('Usuário João', 'meu painel.json'));
    expect(pathFromUtasArg(utasUrl(path)), path);
    final xml = toastXml('oi', path: path, registrado: true);
    final launch = RegExp(r'launch="([^"]+)"').firstMatch(xml)!.group(1)!;
    expect(pathFromUtasArg(launch), path);
  });

  test('-execute só com o Utas encontrado', () {
    expect(macNotifierArgs('oi', path: caminho), isNot(contains('-execute')));
    expect(
      macNotifierArgs('oi', utasExe: '/Applications/Utas'),
      isNot(contains('-execute')),
    );
    final args = macNotifierArgs(
      'oi',
      path: '/tmp/a b.json',
      utasExe: '/Applications/Utas.app/Contents/MacOS/Utas',
    );
    expect(args, contains('-execute'));
    expect(
      args[args.indexOf('-execute') + 1],
      "/Applications/Utas.app/Contents/MacOS/Utas '${p.absolute('/tmp/a b.json')}'",
    );
  });

  test('encontrarUtas usa UTAS_EXE e ignora arquivo que não existe', () {
    final tmp = Directory.systemTemp.createTempSync('utas_exe');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final exe = File(p.join(tmp.path, 'utas.exe'))..writeAsStringSync('');
    expect(
      encontrarUtas(env: {'UTAS_EXE': exe.path, 'PATH': ''}, isWindows: true),
      exe.path,
    );
    expect(
      encontrarUtas(
        env: {'UTAS_EXE': p.join(tmp.path, 'nao.exe'), 'PATH': ''},
        exe: p.join(tmp.path, 'x', 'utas-scan.exe'),
        isWindows: true,
      ),
      isNull,
    );
    expect(
      encontrarUtas(
        env: {'PATH': ''},
        exe: p.join(tmp.path, 'utas-scan.exe'),
        isWindows: true,
      ),
      exe.path,
    );
  });
}
