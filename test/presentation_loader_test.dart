import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:utas/core/gh.dart';
import 'package:utas/models/cards.dart';
import 'package:utas/models/painel.dart';
import 'package:utas/services/presentation_loader.dart';

import 'core/fake_gh.dart';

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

  group('Painel com fonte (parse)', () {
    Painel parse(Map<String, dynamic> m) =>
        Painel.fromJson({'kind': 'painel', ...m});

    test('padrão de 15 minutos, sem ajuste', () {
      final p = parse({
        'source': {'type': 'github-prs'},
      });
      expect(p.source!.refreshMinutes, 15);
      expect(p.source!.requestedMinutes, isNull);
      expect(p.source!.ajustadoAoMinimo, isFalse);
      expect(p.blocks, isEmpty);
    });

    test('valor válido é mantido; owner é lido', () {
      final p = parse({
        'source': {'type': 'github-prs', 'refreshMinutes': 30, 'owner': 'org'},
      });
      expect(p.source!.refreshMinutes, 30);
      expect(p.source!.ajustadoAoMinimo, isFalse);
      expect((p.source! as GithubPrsSource).owner, 'org');
    });

    test('abaixo do mínimo vira 5 e marca o ajuste', () {
      final p = parse({
        'source': {'type': 'github-prs', 'refreshMinutes': 2},
      });
      expect(p.source!.refreshMinutes, 5);
      expect(p.source!.requestedMinutes, 2);
      expect(p.source!.ajustadoAoMinimo, isTrue);
    });

    test('type desconhecido cita o campo', () {
      expect(
        () => parse({
          'source': {'type': 'jira'},
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('source.type desconhecido'),
          ),
        ),
      );
    });

    test('fonte com blocks é erro', () {
      expect(
        () => parse({
          'source': {'type': 'github-prs'},
          'blocks': [
            {'message': 'x'},
          ],
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('source e blocks'),
          ),
        ),
      );
    });

    test('sem fonte e sem blocks continua erro', () {
      expect(() => parse({}), throwsFormatException);
    });

    test('refreshMinutes inválido é erro', () {
      expect(
        () => parse({
          'source': {'type': 'github-prs', 'refreshMinutes': 0},
        }),
        throwsFormatException,
      );
    });
  });

  group('Fonte de cards (parse)', () {
    Map<String, dynamic> fonte([Map<String, dynamic> extra = const {}]) => {
      'type': 'github-cards',
      'owner': 'minha-org',
      'board': 1,
      'watch': ['Em andamento'],
      'rules': {
        'noPr': {'column': 'Em andamento'},
        'closed': {'level': 'warning'},
      },
      ...extra,
    };

    GithubCardsSource parse(Map<String, dynamic> source) =>
        Painel.fromJson({'kind': 'painel', 'source': source}).source!
            as GithubCardsSource;

    Matcher erro(String trecho) => throwsA(
      isA<FormatException>().having(
        (e) => e.message,
        'message',
        contains(trecho),
      ),
    );

    test('fonte válida, com o intervalo padrão', () {
      final s = parse(fonte());
      expect(s.owner, 'minha-org');
      expect(s.board, 1);
      expect(s.watch, ['Em andamento']);
      expect(s.refreshMinutes, 15);
      expect(s.rules[CardSituation.noPr]!.column, 'Em andamento');
      expect(s.rules[CardSituation.noPr]!.level, CardResult.error);
      expect(s.rules[CardSituation.closed]!.column, isNull);
      expect(s.rules[CardSituation.closed]!.level, CardResult.warning);
    });

    test('rules pode omitir tudo; intervalo abaixo do mínimo vira 5', () {
      final s = parse(fonte({'rules': <String, dynamic>{}, 'refreshMinutes': 1}));
      expect(s.rules, isEmpty);
      expect(s.refreshMinutes, 5);
      expect(s.ajustadoAoMinimo, isTrue);
    });

    test('cada erro de validação cita o campo', () {
      final casos = <Map<String, dynamic>, String>{
        {'owner': null}: 'source.owner',
        {'owner': '@me'}: 'login',
        {'board': null}: 'source.board',
        {'board': 0}: 'source.board',
        {'board': '1'}: 'source.board',
        {'watch': null}: 'source.watch',
        {'watch': <String>[]}: 'source.watch',
        {
          'watch': [1],
        }: 'source.watch',
        {'rules': null}: 'source.rules',
        {
          'rules': {'aberta': <String, dynamic>{}},
        }: 'source.rules.aberta',
        {
          'rules': {'draft': <String, dynamic>{}},
        }: 'source.rules.draft',
        {
          'rules': {
            'draft': {'level': 'ok'},
          },
        }: 'source.rules.draft.level',
        {
          'rules': {
            'draft': {'colum': 'X', 'level': 'error'},
          },
        }: 'source.rules.draft.colum',
        {
          'rules': {
            'draft': {'column': ''},
          },
        }: 'source.rules.draft.column',
      };
      for (final MapEntry(:key, :value) in casos.entries) {
        expect(() => parse(fonte(key)), erro(value), reason: '$key');
      }
    });

    test('os exemplos são lidos', () {
      Painel le(String path) => Painel.fromJson(
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
      );
      expect(le('examples/prs.json').source, isA<GithubPrsSource>());
      expect(le('examples/cards.json').source, isA<GithubCardsSource>());
    });
  });

  group('Carga de painel com fonte', () {
    Future<String> grava(Map<String, dynamic> m) async {
      final f = File(p.join(dir.path, 'prs.json'));
      await f.writeAsString(jsonEncode({'kind': 'painel', ...m}));
      return f.path;
    }

    final hora = DateTime(2026, 12, 8, 9, 5);

    test('busca as PRs e compõe o painel', () async {
      final path = await grava({
        'source': {'type': 'github-prs'},
      });
      final gh = FakeGh(
        prs: [
          {'repo': 'org/api', 'number': 1},
        ],
      );
      final d = await DocumentLoader.load(path, gh: gh, now: () => hora)
          as LoadedPainel;
      expect(d.painel.title, 'PRs abertas');
      expect(d.painel.subtitle, '08/12/2026 09:05');
      expect(d.fetchedAt, hora);
      expect(d.source!.refreshMinutes, 15);
      expect(d.painel.layout, PainelLayout.kanban);
      expect(d.painel.blocks, hasLength(2));
      final sections = d.painel.blocks.last.sections;
      expect(sections.single.title, 'Aguardando review');
      expect(sections.single.items.single.title, 'Titulo 1 (#1)');
    });

    test('usa o título do JSON e repassa o dono', () async {
      final path = await grava({
        'title': 'Minhas PRs',
        'source': {'type': 'github-prs', 'owner': 'org'},
      });
      final gh = FakeGh();
      final d = await DocumentLoader.load(path, gh: gh, now: () => hora)
          as LoadedPainel;
      expect(d.painel.title, 'Minhas PRs');
      expect(d.painel.blocks.single.message, 'Nenhuma PR aberta.');
      expect(gh.chamadas.first, containsAllInOrder(['--owner', 'org']));
    });

    test('gh ausente sobe com a mensagem de ação', () async {
      final path = await grava({
        'source': {'type': 'github-prs'},
      });
      final gh = FakeGh(falhaGeral: const GhNaoInstalado());
      expect(
        DocumentLoader.load(path, gh: gh),
        throwsA(isA<GhNaoInstalado>()),
      );
    });

    test('layout: padrão, kanban com nível e valor inválido', () async {
      Future<Painel> le(Map<String, dynamic> m) async =>
          (await DocumentLoader.load(await grava(m)) as LoadedPainel).painel;
      final blocks = [
        {'title': 'A', 'level': 'error', 'message': 'oi'},
      ];
      expect((await le({'blocks': blocks})).layout, PainelLayout.blocos);
      final k = await le({'layout': 'kanban', 'blocks': blocks});
      expect(k.layout, PainelLayout.kanban);
      expect(k.blocks.single.level, PainelLevel.error);
      expect(
        le({'layout': 'x', 'blocks': blocks}),
        throwsA(isA<FormatException>()),
      );
    });

    test('painel estático não chama o gh', () async {
      final path = await grava({
        'blocks': [
          {'message': 'oi'},
        ],
      });
      final gh = FakeGh();
      final d = await DocumentLoader.load(path, gh: gh) as LoadedPainel;
      expect(d.source, isNull);
      expect(d.fetchedAt, isNull);
      expect(d.updatedAt, isNotNull);
      expect(gh.chamadas, isEmpty);
    });
  });
}
