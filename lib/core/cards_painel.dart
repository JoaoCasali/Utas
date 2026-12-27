import '../models/cards.dart';

const _estados = {
  PrState.draft: 'rascunho',
  PrState.ready: 'pronta',
  PrState.merged: 'mergeada',
  PrState.closed: 'fechada',
};

Map<String, dynamic> _cardItem(CardStatus c) {
  final expected = c.expected;
  return {
    'overline': expected == null || expected == c.card.column
        ? c.card.column
        : '${c.card.column} → devia estar em $expected',
    'title': '${c.card.title} (${c.card.id})',
    'url': c.card.url,
    'level': c.result.name,
    if (c.reason.isNotEmpty) 'note': c.reason,
    'details': [
      for (final p in c.prs)
        {
          'text': '${p.repo} #${p.number} — ${_estados[p.state]}',
          'url': p.url,
        },
    ],
  };
}

/// Colunas do kanban dos cards, no formato que `PainelBlock.fromJson` aceita.
/// As três aparecem mesmo vazias; sem nenhum card, só a mensagem.
List<Map<String, dynamic>> cardsBlocks(List<CardStatus> cards) {
  if (cards.isEmpty) {
    return [
      {'message': 'Nenhum card seu nessas colunas.'},
    ];
  }

  Map<String, dynamic> column(String title, CardResult result) {
    final items = [
      for (final c in cards)
        if (c.result == result) _cardItem(c),
    ];
    return {
      'title': title,
      'level': result.name,
      if (items.isEmpty)
        'message': 'Nenhum card.'
      else
        'sections': [
          {'level': result.name, 'items': items},
        ],
    };
  }

  return [
    column('Coluna errada', CardResult.error),
    column('Para conferir', CardResult.warning),
    column('Coluna certa', CardResult.ok),
  ];
}
