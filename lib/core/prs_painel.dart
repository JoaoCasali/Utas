import 'pr_scan.dart';

const _labels = {
  'draft': 'em rascunho',
  'conflict': 'conflito com a base',
  'behind': 'branch desatualizada',
  'ci_failed': 'CI falhando',
  'changes_requested': 'changes requested',
  'unresolved_comments': 'comentários não resolvidos',
};

/// Motivos legíveis dos impeditivos de uma PR.
List<String> reasons(PrStatus pr) => [
  for (final b in pr.blockers)
    if (b == 'unresolved_comments')
      '${pr.unresolvedThreads} thread(s) aberta(s)'
    else if (b == 'ci_failed')
      'CI falhando: ${pr.failedChecks.join(', ')}'
    else
      _labels[b] ?? b,
];

String _repoName(String repo) => repo.split('/').last;

Map<String, dynamic> prItem(PrStatus pr) => {
  'overline': _repoName(pr.repo),
  'title': '${pr.title} (#${pr.number})',
  'subtitle': '${pr.branch} → ${pr.base}',
  'url': pr.url,
  // Rascunho em amarelo, para se destacar dos outros impeditivos.
  if (pr.blockers.contains('draft')) 'level': 'warning',
  'tags': reasons(pr),
};

Map<String, dynamic> _erroItem(PrStatus pr) => {
  'overline': _repoName(pr.repo),
  'title': pr.title,
  if (pr.url.isNotEmpty) 'url': pr.url,
  'note': pr.error,
};

/// Colunas do kanban das PRs, no formato que `PainelBlock.fromJson` aceita.
/// As duas primeiras aparecem mesmo vazias; "Não consegui ler", só com falha.
List<Map<String, dynamic>> prsBlocks(List<PrStatus> prs) {
  if (prs.isEmpty) {
    return [
      {'message': 'Nenhuma PR aberta.'},
    ];
  }

  List<PrStatus> onde(bool Function(PrStatus) teste) =>
      prs.where((p) => p.error == null && teste(p)).toList();

  Map<String, dynamic>? section(
    String? title,
    String level,
    List<PrStatus> items, [
    Map<String, dynamic> Function(PrStatus) build = prItem,
  ]) {
    if (items.isEmpty) return null;
    return {'title': title, 'level': level, 'items': items.map(build).toList()};
  }

  Map<String, dynamic> column(
    String title,
    String level,
    List<Map<String, dynamic>?> sections,
  ) {
    final cheias = sections.nonNulls.toList();
    return {
      'title': title,
      'level': level,
      if (cheias.isEmpty) 'message': 'Nenhuma PR.' else 'sections': cheias,
    };
  }

  final erros = prs.where((p) => p.error != null).toList();
  return [
    column('Com impeditivo', 'error', [
      section(null, 'error', onde((p) => p.blockers.isNotEmpty)),
    ]),
    column('Sem impeditivo', 'ok', [
      section(
        'Prontas para merge',
        'ok',
        onde((p) => p.blockers.isEmpty && !p.awaitingReview),
      ),
      section(
        'Aguardando review',
        'neutral',
        onde((p) => p.blockers.isEmpty && p.awaitingReview),
      ),
    ]),
    if (erros.isNotEmpty)
      column('Não consegui ler', 'error', [
        section(null, 'error', erros, _erroItem),
      ]),
  ];
}
