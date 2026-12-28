/// Situação das PRs de um card e o que as regras dizem sobre ela.
library;

import '../models/cards.dart';

const _porExtenso = {
  CardSituation.noPr: 'nenhuma PR encontrada',
  CardSituation.draft: 'PRs abertas em rascunho',
  CardSituation.ready: 'PRs abertas prontas para revisão',
  CardSituation.mixed: 'há PR aberta em rascunho e outra pronta',
  CardSituation.merged: 'PRs mergeadas, nenhuma aberta',
  CardSituation.closed: 'só há PR fechada sem merge',
};

/// PRs abertas prevalecem sobre mergeadas, e mergeadas sobre fechadas.
CardSituation situacaoDe(List<CardPr> prs) {
  final states = prs.map((p) => p.state).toSet();
  final draft = states.contains(PrState.draft);
  final ready = states.contains(PrState.ready);
  if (draft && ready) return CardSituation.mixed;
  if (draft) return CardSituation.draft;
  if (ready) return CardSituation.ready;
  if (states.contains(PrState.merged)) return CardSituation.merged;
  if (states.contains(PrState.closed)) return CardSituation.closed;
  return CardSituation.noPr;
}

CardStatus avaliar(
  BoardCard card,
  List<CardPr> prs,
  Map<CardSituation, CardRule> rules,
) {
  final situation = situacaoDe(prs);
  final rule = rules[situation];
  final expected = rule?.column;
  final CardResult result;
  var reason = _porExtenso[situation]!;
  if (rule == null) {
    result = CardResult.warning;
    reason += '; sem regra para esta situação';
  } else if (expected == card.column) {
    result = CardResult.ok;
    reason = '';
  } else {
    result = rule.level;
    if (expected != null) reason += '; o card devia estar em $expected';
  }
  return CardStatus(
    card: card,
    prs: prs,
    situation: situation,
    result: result,
    expected: expected,
    reason: reason,
  );
}
