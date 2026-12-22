import 'pr_scan.dart';

const _labels = {
  'draft': 'em draft',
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

Map<String, dynamic> prItem(PrStatus pr, {required bool withReasons}) => {
  'overline': _repoName(pr.repo),
  'title': '${pr.title} (#${pr.number})',
  'subtitle': '${pr.branch} → ${pr.base}',
  'url': pr.url,
  'tags': withReasons ? reasons(pr) : <String>[],
};

Map<String, dynamic> _erroItem(PrStatus pr) => {
  'overline': _repoName(pr.repo),
  'title': pr.title,
  if (pr.url.isNotEmpty) 'url': pr.url,
  'note': pr.error,
};

/// Bloco "PRs abertas" no formato que `PainelBlock.fromJson` aceita.
Map<String, dynamic> prsBlock(List<PrStatus> prs) {
  final block = <String, dynamic>{'title': 'PRs abertas'};
  if (prs.isEmpty) {
    block['message'] = 'Nenhuma PR aberta.';
    return block;
  }
  final lidas = prs.where((p) => p.error == null).toList();
  final blocked = lidas.where((p) => p.blockers.isNotEmpty).toList();
  final ready = lidas
      .where((p) => p.blockers.isEmpty && !p.awaitingReview)
      .toList();
  final waiting = lidas
      .where((p) => p.blockers.isEmpty && p.awaitingReview)
      .toList();
  final erros = prs.where((p) => p.error != null).toList();

  Map<String, dynamic>? section(
    String title,
    String level,
    List<PrStatus> items,
    Map<String, dynamic> Function(PrStatus) build,
  ) {
    if (items.isEmpty) return null;
    return {'title': title, 'level': level, 'items': items.map(build).toList()};
  }

  block['sections'] = [
    ?section(
      'Com impeditivo',
      'error',
      blocked,
      (p) => prItem(p, withReasons: true),
    ),
    ?section(
      'Prontas para merge',
      'ok',
      ready,
      (p) => prItem(p, withReasons: false),
    ),
    ?section(
      'Aguardando review',
      'neutral',
      waiting,
      (p) => prItem(p, withReasons: false),
    ),
    ?section('Não consegui ler', 'error', erros, _erroItem),
  ];
  return block;
}
