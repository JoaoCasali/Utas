import 'package:flutter_test/flutter_test.dart';
import 'package:utas/core/cards_scan.dart';
import 'package:utas/core/gh.dart';
import 'package:utas/models/cards.dart';
import 'package:utas/models/painel.dart';

import 'fake_gh.dart';

/// Falha só na leitura das PRs; o board é lido normalmente.
class _FalhaNasIssues extends FakeGh {
  final Exception erro;

  _FalhaNasIssues(this.erro) : super(itens: [fakeItem(1), fakeItem(2)]);

  @override
  Future<String> run(List<String> args) {
    if (args.first == 'api') throw erro;
    return super.run(args);
  }
}

void main() {
  const source = GithubCardsSource(
    refreshMinutes: 15,
    owner: 'minha-org',
    board: 1,
    watch: ['Em andamento'],
    rules: {CardSituation.ready: CardRule(column: 'Em revisão')},
  );

  test('junta cards, PRs e regras, na ordem do board', () async {
    final gh = FakeGh(
      itens: [fakeItem(2), fakeItem(1)],
      issues: {
        'minha-org/api#2': fakeIssue(linked: [fakeIssuePr(5)]),
      },
      demoras: {'minha-org/api#2': const Duration(milliseconds: 10)},
    );
    final cards = await scanCards(gh, source);
    expect([for (final c in cards) c.card.id], ['#2', '#1']);
    expect(cards.first.result, CardResult.error);
    expect(cards.first.expected, 'Em revisão');
    expect(cards.last.situation, CardSituation.noPr);
  });

  test('falha num card vira aviso e não derruba os outros', () async {
    final gh = FakeGh(
      itens: [fakeItem(1), fakeItem(2)],
      falhas: {'minha-org/api#1'},
    );
    final cards = await scanCards(gh, source);
    expect(cards.first.result, CardResult.warning);
    expect(cards.first.situation, isNull);
    expect(cards.first.reason, 'não consegui ler as PRs do card: boom');
    expect(cards.last.situation, CardSituation.noPr);
  });

  test('gh ausente, deslogado ou sem permissão interrompe tudo', () async {
    for (final erro in [
      const GhNaoInstalado(),
      const GhNaoAutenticado(),
      const GhSemPermissao('read:project'),
    ]) {
      await expectLater(
        scanCards(_FalhaNasIssues(erro), source),
        throwsA(same(erro)),
      );
    }
  });

  test('lê no máximo $maxCardsEmParalelo cards por vez', () async {
    final gh = FakeGh(
      itens: [for (var i = 0; i < 20; i++) fakeItem(i)],
      demoras: {
        for (var i = 0; i < 20; i++)
          'minha-org/api#$i': const Duration(milliseconds: 5),
      },
    );
    expect(await scanCards(gh, source), hasLength(20));
    expect(gh.picoDeLeituras, maxCardsEmParalelo);
  });
}
