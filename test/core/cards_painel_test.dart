import 'package:flutter_test/flutter_test.dart';
import 'package:utas/core/cards_painel.dart';
import 'package:utas/models/cards.dart';
import 'package:utas/models/painel.dart';

void main() {
  CardStatus status(
    int n,
    CardResult result, {
    String? expected,
    String reason = '',
    List<CardPr> prs = const [],
  }) => CardStatus(
    card: BoardCard(
      id: '#$n',
      title: 'Card $n',
      url: 'https://x/$n',
      column: 'Em revisão',
    ),
    result: result,
    expected: expected,
    reason: reason,
    prs: prs,
  );

  List<PainelBlock> blocks(List<CardStatus> cards) => [
    for (final (i, b) in cardsBlocks(cards).indexed)
      PainelBlock.fromJson(b, index: i),
  ];

  test('três colunas com os itens', () {
    final [errada, conferir, certa] = blocks([
      status(
        1,
        CardResult.error,
        expected: 'Em andamento',
        reason: 'motivo',
        prs: const [
          CardPr(
            repo: 'api',
            number: 9,
            title: 't',
            url: 'https://x/pr/9',
            branch: 'b',
            state: PrState.draft,
          ),
        ],
      ),
      status(2, CardResult.warning),
      status(3, CardResult.ok, expected: 'Em revisão'),
    ]);
    expect(
      [errada.title, conferir.title, certa.title],
      ['Coluna errada', 'Para conferir', 'Coluna certa'],
    );
    expect(
      [errada.level, conferir.level, certa.level],
      [PainelLevel.error, PainelLevel.warning, PainelLevel.ok],
    );
    final item = errada.sections.single.items.single;
    expect(item.overline, 'Em revisão → devia estar em Em andamento');
    expect(item.title, 'Card 1 (#1)');
    expect(item.url, 'https://x/1');
    expect(item.note, 'motivo');
    expect(item.level, PainelLevel.error);
    expect(item.details.single.text, 'api #9 — rascunho');
    expect(item.details.single.url, 'https://x/pr/9');
    expect(conferir.sections.single.items.single.overline, 'Em revisão');
    expect(certa.sections.single.items.single.overline, 'Em revisão');
    expect(certa.sections.single.items.single.note, isNull);
  });

  test('coluna vazia continua na tela', () {
    final b = blocks([status(1, CardResult.ok)]);
    expect(b, hasLength(3));
    expect(b.first.message, 'Nenhum card.');
  });

  test('sem cards, só a mensagem', () {
    expect(blocks([]).single.message, 'Nenhum card seu nessas colunas.');
  });
}
