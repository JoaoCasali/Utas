import 'package:flutter_test/flutter_test.dart';
import 'package:utas/core/cards_regras.dart';
import 'package:utas/models/cards.dart';

void main() {
  CardPr pr(PrState state) => CardPr(
    repo: 'api',
    number: state.index,
    title: 't',
    url: 'u',
    branch: 'b',
    state: state,
  );

  const card = BoardCard(id: '#1', title: 't', url: 'u', column: 'A');

  final casos = {
    CardSituation.noPr: <PrState>[],
    CardSituation.draft: [PrState.draft, PrState.merged],
    CardSituation.ready: [PrState.ready, PrState.closed],
    CardSituation.mixed: [PrState.draft, PrState.ready],
    CardSituation.merged: [PrState.merged, PrState.closed],
    CardSituation.closed: [PrState.closed],
  };

  for (final MapEntry(key: situation, value: states) in casos.entries) {
    final prs = states.map(pr).toList();

    CardStatus com(CardRule? rule) =>
        avaliar(card, prs, {situation: ?rule});

    group(situation.name, () {
      test('é reconhecida', () => expect(situacaoDe(prs), situation));

      test('coluna certa', () {
        for (final level in [CardResult.error, CardResult.warning]) {
          final s = com(CardRule(column: 'A', level: level));
          expect(s.result, CardResult.ok);
          expect(s.reason, isEmpty);
          expect(s.expected, 'A');
          expect(s.situation, situation);
        }
      });

      test('coluna errada segue a gravidade', () {
        for (final level in [CardResult.error, CardResult.warning]) {
          final s = com(CardRule(column: 'B', level: level));
          expect(s.result, level);
          expect(s.expected, 'B');
          expect(s.reason, endsWith('; o card devia estar em B'));
        }
      });

      test('só gravidade: problema em qualquer coluna', () {
        final s = com(const CardRule(level: CardResult.warning));
        expect(s.result, CardResult.warning);
        expect(s.expected, isNull);
        expect(s.reason, isNotEmpty);
        expect(s.reason, isNot(contains('devia')));
      });

      test('sem regra vai para conferir', () {
        final s = com(null);
        expect(s.result, CardResult.warning);
        expect(s.reason, contains('sem regra para esta situação'));
      });
    });
  }
}
