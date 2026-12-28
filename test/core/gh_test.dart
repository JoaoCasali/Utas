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

    test('falta de escopo vem antes do login, com o comando', () {
      final e = classificarFalhaGh(
        'error: your authentication token is missing required scopes '
        '[read:project]\n'
        'To request it, run:  gh auth refresh -s read:project\n',
      );
      expect(e, isA<GhSemPermissao>());
      expect('$e', contains('gh auth refresh -s read:project'));
    });

    test('escopo sem colchetes usa read:project', () {
      final e = classificarFalhaGh('missing required scopes');
      expect((e as GhSemPermissao).escopos, 'read:project');
    });

    test('unknown flag: --query pede a 2.87.0', () {
      final e = classificarFalhaGh('unknown flag: --query\n\nUsage: gh project');
      expect(e, isA<GhDesatualizado>());
      expect('$e', contains('2.87.0'));
    });

    test('unknown owner type mantém o texto e orienta', () {
      final e = classificarFalhaGh('unknown owner type\n');
      expect(e, isA<GhDonoNaoLido>());
      expect('$e', contains('unknown owner type'));
      expect('$e', contains('conexão'));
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
