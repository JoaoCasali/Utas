import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:utas/models/painel.dart';
import 'package:utas/services/presentation_loader.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('utas_test');
    await Directory(p.join(dir.path, 'src')).create();
    await File(p.join(dir.path, 'src', 'a.dart')).writeAsString(
        ['// 1', '// 2', 'void foo() {', '  bar();', '}', '// 6'].join('\n'));
  });

  tearDown(() => dir.delete(recursive: true));

  Future<LoadedPresentation> loadWith(Map<String, dynamic> step) async {
    final json = File(p.join(dir.path, 'p.json'));
    await json.writeAsString(jsonEncode({
      'steps': [step]
    }));
    return PresentationLoader.load(json.path);
  }

  test('resolve caminho relativo à pasta do JSON e mantém linhas', () async {
    final l = await loadWith({
      'text': 'x', 'file': 'src/a.dart', 'startLine': 3, 'endLine': 5,
      'snippet': 'void foo() {\n  bar();\n}',
    });
    final s = l.steps.single;
    expect(s.lines, isNotNull);
    expect((s.startLine, s.endLine), (3, 5));
    expect(s.warnings, isEmpty);
  });

  test('realoca trecho que mudou de lugar', () async {
    final l = await loadWith({
      'text': 'x', 'file': 'src/a.dart', 'startLine': 1, 'endLine': 3,
      'snippet': 'void foo() {\n  bar();\n}',
    });
    final s = l.steps.single;
    expect((s.startLine, s.endLine), (3, 5));
    expect(s.warnings.single, contains('mudou de lugar'));
  });

  test('avisa quando snippet não existe', () async {
    final l = await loadWith({
      'text': 'x', 'file': 'src/a.dart', 'startLine': 3, 'endLine': 5,
      'snippet': 'naoExiste();',
    });
    expect(l.steps.single.warnings.single, contains('não foi encontrado'));
  });

  test('avisa quando arquivo não existe', () async {
    final l = await loadWith(
        {'text': 'x', 'file': 'nada.dart', 'startLine': 1, 'endLine': 1});
    expect(l.steps.single.lines, isNull);
    expect(l.steps.single.warnings, isNotEmpty);
  });

  test('rejeita endLine < startLine', () async {
    expect(
      () => loadWith(
          {'text': 'x', 'file': 'src/a.dart', 'startLine': 4, 'endLine': 2}),
      throwsFormatException,
    );
  });

  group('DocumentLoader', () {
    Future<LoadedDocument> loadDoc(Map<String, dynamic> doc) async {
      final json = File(p.join(dir.path, 'd.json'));
      await json.writeAsString(jsonEncode(doc));
      return DocumentLoader.load(json.path);
    }

    const step = {
      'text': 'x',
      'file': 'src/a.dart',
      'startLine': 3,
      'endLine': 5,
    };

    Matcher formatError(String text) => throwsA(
      isA<FormatException>().having(
        (e) => e.message,
        'message',
        contains(text),
      ),
    );

    test('sem kind abre como apresentação', () async {
      final d = await loadDoc({
        'steps': [step],
      });
      expect(d, isA<LoadedPresentation>());
    });

    test('kind apresentacao abre como apresentação', () async {
      final d = await loadDoc({
        'kind': 'apresentacao',
        'steps': [step],
      });
      expect(d, isA<LoadedPresentation>());
    });

    test('kind painel abre como painel e herda o nível da seção', () async {
      final d = await loadDoc({
        'kind': 'painel',
        'title': 'PRs',
        'blocks': [
          {
            'sections': [
              {
                'level': 'error',
                'items': [
                  {'title': 'a'},
                  {'title': 'b', 'level': 'ok'},
                ],
              },
              {
                'items': [
                  {'title': 'c'},
                ],
              },
            ],
          },
        ],
      });
      final painel = (d as LoadedPainel).painel;
      expect(painel.title, 'PRs');
      final sections = painel.blocks.single.sections;
      expect(sections[0].items[0].level, PainelLevel.error);
      expect(sections[0].items[1].level, PainelLevel.ok);
      expect(sections[1].level, PainelLevel.neutral);
      expect(sections[1].items.single.level, PainelLevel.neutral);
    });

    test('kind desconhecido é erro', () async {
      await expectLater(
        loadDoc({
          'kind': 'xis',
          'steps': [step],
        }),
        formatError('"kind" desconhecido: xis'),
      );
    });

    test('item sem título diz o caminho do campo', () async {
      await expectLater(
        loadDoc({
          'kind': 'painel',
          'blocks': [
            {
              'sections': [
                {
                  'items': [
                    {'title': 'a'},
                  ],
                },
                {
                  'items': [
                    {'title': 'a'},
                    {'title': 'a'},
                    {'subtitle': 'sem título'},
                  ],
                },
              ],
            },
          ],
        }),
        formatError('blocks[0].sections[1].items[2].title é obrigatório'),
      );
    });

    test('bloco sem seções nem mensagem é erro', () async {
      await expectLater(
        loadDoc({
          'kind': 'painel',
          'blocks': [
            {'title': 'vazio'},
          ],
        }),
        formatError('blocks[0]'),
      );
    });

    test('nível inválido é erro', () async {
      await expectLater(
        loadDoc({
          'kind': 'painel',
          'blocks': [
            {
              'sections': [
                {
                  'level': 'azul',
                  'items': [
                    {'title': 'a'},
                  ],
                },
              ],
            },
          ],
        }),
        formatError('blocks[0].sections[0].level'),
      );
    });

    test('bloco só com mensagem é válido', () async {
      final d = await loadDoc({
        'kind': 'painel',
        'blocks': [
          {'message': 'Nenhuma PR aberta.'},
        ],
      });
      expect(
        (d as LoadedPainel).painel.blocks.single.message,
        'Nenhuma PR aberta.',
      );
    });
  });
}
