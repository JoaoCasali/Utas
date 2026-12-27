import 'package:flutter_test/flutter_test.dart';
import 'package:utas/core/github_cards.dart';
import 'package:utas/models/cards.dart';
import 'package:utas/models/painel.dart';

import 'fake_gh.dart';

void main() {
  GithubCardsSource source({
    List<String> watch = const ['Em andamento', 'Em revisão'],
    Map<CardSituation, CardRule> rules = const {},
  }) => GithubCardsSource(
    refreshMinutes: 15,
    owner: 'minha-org',
    board: 3,
    watch: watch,
    rules: rules,
  );

  test('manda o dono, o número, o limite e o filtro', () async {
    final gh = FakeGh();
    await lerCards(gh, source());
    expect(gh.chamadas, [
      [
        'project', 'field-list', '3', '--owner', 'minha-org', //
        '--limit', '100', '--format', 'json',
      ],
      [
        'project', 'item-list', '3', '--owner', 'minha-org', //
        '--limit', '500', '--query',
        'assignee:@me is:issue status:"Em andamento","Em revisão"',
        '--format', 'json',
      ],
    ]);
  });

  test('filtra de novo por issue e coluna', () async {
    final gh = FakeGh(
      itens: [
        fakeItem(1),
        fakeItem(2, status: 'Entregue'),
        fakeItem(3, type: 'PullRequest'),
        {'status': 'Em andamento'},
        fakeItem(4, status: 'Em revisão'),
      ],
    );
    final cards = await lerCards(gh, source());
    expect([for (final c in cards) c.id], ['#1', '#4']);
    expect(cards.first.title, 'Card 1');
    expect(cards.first.url, 'https://github.com/minha-org/api/issues/1');
    expect(cards.last.column, 'Em revisão');
  });

  test('coluna com aspas fica só no filtro local', () async {
    final gh = FakeGh(colunas: ['A "B"'], itens: [fakeItem(1, status: 'A "B"')]);
    expect(await lerCards(gh, source(watch: ['A "B"'])), hasLength(1));
    expect(gh.chamadas.last, contains('assignee:@me is:issue'));
  });

  test('coluna inexistente em watch e nas regras, sem ler os cards', () async {
    final gh = FakeGh();
    await expectLater(
      lerCards(
        gh,
        source(
          watch: ['Fazendo'],
          rules: {CardSituation.merged: const CardRule(column: 'Pronto')},
        ),
      ),
      throwsA(
        isA<ColunasInexistentes>()
            .having((e) => e.nomes, 'nomes', ['Fazendo', 'Pronto'])
            .having(
              (e) => '$e',
              'texto',
              contains('"Em andamento", "Em revisão", "Entregue"'),
            ),
      ),
    );
    expect(gh.chamadas, hasLength(1));
  });

  test('board sem o campo Status é erro claro', () {
    expect(
      lerCards(FakeGh(colunas: null), source()),
      throwsA(isA<BoardSemStatus>()),
    );
  });
}
