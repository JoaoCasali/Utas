/// Tipos neutros do painel de cards: não dependem de onde os cards e as PRs
/// vêm nem de como são mostrados.
library;

/// Card de um board.
class BoardCard {
  /// Identificador de exibição (no GitHub, `#<número>` da issue).
  final String id;
  final String title;
  final String url;

  /// Coluna onde o card está.
  final String column;

  const BoardCard({
    required this.id,
    required this.title,
    required this.url,
    required this.column,
  });
}

enum PrState { draft, ready, merged, closed }

/// PR ligada a um card.
class CardPr {
  final String repo;
  final int number;
  final String title;
  final String url;
  final String branch;
  final PrState state;

  const CardPr({
    required this.repo,
    required this.number,
    required this.title,
    required this.url,
    required this.branch,
    required this.state,
  });

  Map<String, dynamic> toJson() => {
    'repo': repo,
    'number': number,
    'title': title,
    'url': url,
    'branch': branch,
    'state': state.name,
  };
}

/// Situação das PRs de um card.
enum CardSituation { noPr, draft, ready, mixed, merged, closed }

/// Resultado da conferência; nas regras, só `warning` e `error` são gravidades.
enum CardResult { ok, warning, error }

/// Regra de uma situação: a coluna esperada e a gravidade de estar fora dela.
/// Sem coluna, a situação é um problema em qualquer lugar.
class CardRule {
  final String? column;
  final CardResult level;

  const CardRule({this.column, this.level = CardResult.error});
}

/// Card já conferido.
class CardStatus {
  final BoardCard card;
  final List<CardPr> prs;

  /// `null` quando não deu para ler as PRs.
  final CardSituation? situation;
  final CardResult result;

  /// Coluna que a regra pede, se ela pedir uma.
  final String? expected;

  /// Vazio quando o card está certo.
  final String reason;

  const CardStatus({
    required this.card,
    this.prs = const [],
    this.situation,
    required this.result,
    this.expected,
    this.reason = '',
  });

  Map<String, dynamic> toJson() => {
    'id': card.id,
    'title': card.title,
    'url': card.url,
    'column': card.column,
    'expected': expected,
    'situation': situation?.name,
    'result': result.name,
    'reason': reason,
    'prs': [for (final p in prs) p.toJson()],
  };
}
