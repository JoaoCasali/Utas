import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:utas/core/gh.dart';
import 'package:utas/core/utas_scan.dart';
import 'package:utas/services/presentation_loader.dart';

import 'fake_gh.dart';

void main() {
  late Directory dir;
  late StringBuffer out;
  late StringBuffer err;
  late List<(String, String?)> avisos;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('utas_scan');
    out = StringBuffer();
    err = StringBuffer();
    avisos = [];
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<int> run(List<String> args, {FakeGh? gh}) => runUtasScan(
    args,
    gh: gh ?? FakeGh(),
    out: out,
    err: err,
    notifier: (m, {path}) async => avisos.add((m, path)),
    pastaFn: () async => p.join(dir.path, 'paineis'),
  );

  String painel(Map<String, dynamic> source) {
    final f = File(p.join(dir.path, 'prs.json'))
      ..writeAsStringSync(jsonEncode({'kind': 'painel', 'source': source}));
    return f.path;
  }

  FakeGh dois() => FakeGh(
    prs: [
      {'repo': 'org/a', 'number': 1, 'isDraft': true},
      {'repo': 'org/b', 'number': 2},
      {'repo': 'org/c', 'number': 3},
    ],
    falhas: {'org/c#3'},
  );

  test('prs imprime JSON válido, com error nas ilegíveis', () async {
    expect(await run(['prs'], gh: dois()), 0);
    final list = jsonDecode(out.toString()) as List;
    expect(list, hasLength(3));
    expect(list[0]['blockers'], ['draft']);
    expect(list[2]['error'], 'boom');
  });

  test('prs --owner repassa o dono', () async {
    final gh = FakeGh();
    expect(await run(['prs', '--owner', 'org'], gh: gh), 0);
    expect(gh.chamadas.first, containsAllInOrder(['--owner', 'org']));
  });

  test('prs com gh ausente sai com 1 e a mensagem no stderr', () async {
    final gh = FakeGh(falhaGeral: const GhNaoInstalado());
    expect(await run(['prs'], gh: gh), 1);
    expect(err.toString(), contains('cli.github.com'));
    expect(out.toString(), isEmpty);
  });

  test('pasta imprime o caminho', () async {
    expect(await run(['pasta']), 0);
    expect(out.toString().trim(), p.join(dir.path, 'paineis'));
  });

  Map<String, dynamic> fonteCards() => {
    'type': 'github-cards',
    'owner': 'minha-org',
    'board': 1,
    'watch': ['Em andamento'],
    'rules': {
      'ready': {'column': 'Em revisão'},
    },
  };

  FakeGh board() => FakeGh(
    itens: [fakeItem(1), fakeItem(2)],
    issues: {
      'minha-org/api#1': fakeIssue(linked: [fakeIssuePr(5)]),
    },
  );

  test('cards imprime uma entrada por card', () async {
    expect(await run(['cards', painel(fonteCards())], gh: board()), 0);
    final list = jsonDecode(out.toString()) as List;
    expect(list, hasLength(2));
    expect(list.first, {
      'id': '#1',
      'title': 'Card 1',
      'url': 'https://github.com/minha-org/api/issues/1',
      'column': 'Em andamento',
      'expected': 'Em revisão',
      'situation': 'ready',
      'result': 'error',
      'reason':
          'PRs abertas prontas para revisão; o card devia estar em Em revisão',
      'prs': [
        {
          'repo': 'api',
          'number': 5,
          'title': 'PR 5',
          'url': 'https://github.com/minha-org/api/pull/5',
          'branch': 'feat/x',
          'state': 'ready',
        },
      ],
    });
    expect(list.last['situation'], 'noPr');
    expect(list.last['expected'], isNull);
  });

  test('cards e o painel dão o mesmo resultado', () async {
    final path = painel(fonteCards());
    expect(await run(['cards', path], gh: board()), 0);
    final terminal = jsonDecode(out.toString()) as List;
    final loaded =
        await DocumentLoader.load(path, gh: board()) as LoadedPainel;
    final tela = {
      for (final block in loaded.painel.blocks)
        for (final section in block.sections)
          for (final item in section.items)
            item.url: (item.level.name, item.note),
    };
    expect(tela, {
      for (final c in terminal) c['url']: (c['result'], c['reason']),
    });
  });

  test('cards recusa um painel sem fonte de cards', () async {
    final gh = FakeGh();
    expect(await run(['cards', painel({'type': 'github-prs'})], gh: gh), 1);
    expect(err.toString(), contains('fonte de cards'));
    expect(out.toString(), isEmpty);
    expect(gh.chamadas, isEmpty);
  });

  test('cards com falha do gh ou coluna inexistente sai com 1', () async {
    final path = painel(fonteCards());
    final semLogin = FakeGh(falhaGeral: const GhNaoAutenticado());
    expect(await run(['cards', path], gh: semLogin), 1);
    expect(err.toString(), contains('gh auth login'));
    expect(await run(['cards', path], gh: FakeGh(colunas: ['Outra'])), 1);
    expect(err.toString(), contains('Coluna inexistente'));
    expect(out.toString(), isEmpty);
  });

  test('notify recusa a fonte de cards antes de chamar o gh', () async {
    final gh = FakeGh();
    expect(await run(['notify', painel(fonteCards())], gh: gh), 1);
    expect(avisos.single.$1, contains('só aceita painel de PRs'));
    expect(avisos.single.$1.length, lessThan(110));
    expect(gh.chamadas, isEmpty);
  });

  test('uso inválido sai com 64', () async {
    expect(await run(['cards']), 64);
    expect(await run(['cards', 'a', 'b']), 64);
    expect(await run([]), 64);
    expect(await run(['xyz']), 64);
    expect(await run(['notify']), 64);
    expect(await run(['prs', '--foo']), 64);
    expect(err.toString(), contains('Uso: utas-scan'));
  });

  test('notify conta só as lidas e notifica com o caminho', () async {
    final path = painel({'type': 'github-prs'});
    expect(await run(['notify', path], gh: dois()), 0);
    expect(avisos.single.$1, '1 PR(s) com impeditivo de 2 abertas');
    expect(avisos.single.$2, path);
  });

  test('notify sem impeditivo', () async {
    final path = painel({'type': 'github-prs', 'owner': 'org'});
    final gh = FakeGh(
      prs: [
        {'repo': 'org/a', 'number': 1},
      ],
    );
    expect(await run(['notify', path], gh: gh), 0);
    expect(avisos.single.$1, 'Nenhum impeditivo em 1 PR(s) abertas');
    expect(gh.chamadas.first, containsAllInOrder(['--owner', 'org']));
  });

  test('notify com falha notifica a falha e sai com 1', () async {
    final path = painel({'type': 'github-prs'});
    final gh = FakeGh(falhaGeral: const GhNaoAutenticado());
    expect(await run(['notify', path], gh: gh), 1);
    expect(avisos.single.$1, startsWith('Falhou: '));
    expect(avisos.single.$2, isNull);
  });
}
