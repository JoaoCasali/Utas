import 'package:flutter_test/flutter_test.dart';
import 'package:utas/core/gh.dart';

void main() {
  group('classificarFalhaGh', () {
    test('auth login vira GhNaoAutenticado', () {
      expect(
        classificarFalhaGh('To get started with GitHub CLI, run: gh auth login'),
        isA<GhNaoAutenticado>(),
      );
    });

    test('not logged vira GhNaoAutenticado', () {
      expect(
        classificarFalhaGh('You are not logged into any GitHub hosts.'),
        isA<GhNaoAutenticado>(),
      );
    });

    test('authentication vira GhNaoAutenticado', () {
      expect(
        classificarFalhaGh('Authentication failed'),
        isA<GhNaoAutenticado>(),
      );
    });

    test('o resto vira GhFalhou com o stderr', () {
      final e = classificarFalhaGh('  rede fora do ar\n');
      expect(e, isA<GhFalhou>());
      expect((e as GhFalhou).stderr, 'rede fora do ar');
    });
  });

  test('mensagens de ação', () {
    expect(const GhNaoInstalado().toString(), contains('https://cli.github.com'));
    expect(const GhNaoAutenticado().toString(), contains('gh auth login'));
  });

  test('candidatos: Homebrew só no macOS', () {
    expect(candidatosGh(isMac: false), ['gh']);
    expect(candidatosGh(isMac: true), contains('/opt/homebrew/bin/gh'));
    expect(candidatosGh(isMac: true), contains('/usr/local/bin/gh'));
  });

}
