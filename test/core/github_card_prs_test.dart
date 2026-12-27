import 'package:flutter_test/flutter_test.dart';
import 'package:utas/core/github_card_prs.dart';
import 'package:utas/models/cards.dart';

import 'fake_gh.dart';

void main() {
  const card = BoardCard(
    id: '#7',
    title: 'Card',
    url: 'https://github.com/minha-org/123/issues/7',
    column: 'Em revisão',
  );

  Future<List<CardPr>> ler({
    List<Map<String, dynamic>?> linked = const [],
    List<Map<String, dynamic>?> cited = const [],
    FakeGh? gh,
  }) => lerPrsDoCard(
    gh ??
        FakeGh(
          issues: {
            'minha-org/123#7': fakeIssue(linked: linked, cited: cited),
          },
        ),
    card,
    owner: 'Minha-Org',
  );

  test('tira dono, repositório e número da URL, sem converter texto', () async {
    final gh = FakeGh();
    await ler(gh: gh);
    expect(
      gh.chamadas.single,
      containsAllInOrder([
        '-f', 'o=minha-org', '-f', 'r=123', '-F', 'n=7', //
      ]),
    );
  });

  test('junta as que citam e as vinculadas, sem repetir', () async {
    final prs = await ler(
      cited: [fakeIssuePr(1), fakeIssuePr(2)],
      linked: [fakeIssuePr(2)],
    );
    expect([for (final p in prs) p.number], [1, 2]);
    expect(prs.first.title, 'PR 1');
    expect(prs.first.branch, 'feat/x');
  });

  test('estados', () async {
    final prs = await ler(
      cited: [
        fakeIssuePr(1, draft: true),
        fakeIssuePr(2),
        fakeIssuePr(3, state: 'MERGED'),
        fakeIssuePr(4, state: 'CLOSED', draft: true),
      ],
    );
    expect([for (final p in prs) p.state], PrState.values);
  });

  test('citação de outra pessoa ou outro dono não conta; vínculo de outro '
      'autor conta', () async {
    final prs = await ler(
      cited: [
        fakeIssuePr(1, author: 'outra'),
        fakeIssuePr(2, owner: 'fora'),
      ],
      linked: [
        fakeIssuePr(3, author: 'outra'),
        fakeIssuePr(4, owner: 'fora'),
      ],
    );
    expect([for (final p in prs) p.number], [3]);
  });

  test('vários repositórios, em ordem de repositório e número', () async {
    final prs = await ler(
      linked: [
        fakeIssuePr(9, repo: 'web'),
        fakeIssuePr(5),
        fakeIssuePr(2, repo: 'web'),
        fakeIssuePr(5, repo: 'web'),
      ],
    );
    expect(
      [for (final p in prs) '${p.repo}#${p.number}'],
      ['api#5', 'web#2', 'web#5', 'web#9'],
    );
  });

  test('tolera nó nulo, origem que não é PR e autor nulo', () async {
    final prs = await ler(
      linked: [null, fakeIssuePr(1, author: null)],
      cited: [null, {}, fakeIssuePr(2, author: null)],
    );
    expect([for (final p in prs) p.number], [1]);
  });
}
