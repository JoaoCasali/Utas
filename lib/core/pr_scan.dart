import 'dart:convert';
import 'dart:math' as math;

import 'gh.dart';

/// Situação de uma PR aberta, com as mesmas chaves do antigo `scan.py`.
class PrStatus {
  final String repo;
  final int number;
  final String title;
  final String url;
  final String branch;
  final String base;
  final String? mergeable;
  final String? mergeState;
  final String? reviewDecision;
  final int unresolvedThreads;
  final List<String> failedChecks;
  final List<String> pendingChecks;
  final List<String> blockers;
  final bool awaitingReview;

  /// Preenchido quando não foi possível ler a PR.
  final String? error;

  const PrStatus({
    required this.repo,
    required this.number,
    required this.title,
    this.url = '',
    this.branch = '',
    this.base = '',
    this.mergeable,
    this.mergeState,
    this.reviewDecision,
    this.unresolvedThreads = 0,
    this.failedChecks = const [],
    this.pendingChecks = const [],
    this.blockers = const [],
    this.awaitingReview = false,
    this.error,
  });

  factory PrStatus.comErro({
    required String repo,
    required int number,
    required String url,
    required String error,
  }) => PrStatus(
    repo: repo,
    number: number,
    title: 'PR #$number',
    url: url,
    error: error,
  );

  Map<String, dynamic> toJson() => {
    'repo': repo,
    'number': number,
    'title': title,
    'url': url,
    'branch': branch,
    'base': base,
    'mergeable': mergeable,
    'merge_state': mergeState,
    'review_decision': reviewDecision,
    'unresolved_threads': unresolvedThreads,
    'failed_checks': failedChecks,
    'pending_checks': pendingChecks,
    'blockers': blockers,
    'awaiting_review': awaitingReview,
    if (error != null) 'error': error,
  };
}

const _threadsQuery =
    r'''query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){pullRequest(number:$n){
reviewThreads(first:100){nodes{isResolved isOutdated comments(first:1){nodes{author{login} path}}}}}}}''';

const _falhas = {
  'FAILURE',
  'TIMED_OUT',
  'CANCELLED',
  'ERROR',
  'ACTION_REQUIRED',
  'STARTUP_FAILURE',
};
const _pendentes = {'IN_PROGRESS', 'QUEUED', 'PENDING', 'WAITING', 'EXPECTED'};

/// Separa os checks que falharam dos que ainda rodam.
(List<String>, List<String>) classifyChecks(List<dynamic>? rollup) {
  final failed = <String>[];
  final pending = <String>[];
  for (final c in rollup ?? const []) {
    if (c is! Map) continue;
    final name = (c['name'] ?? c['context'])?.toString() ?? '';
    final raw = c['conclusion'] ?? c['state'] ?? c['status'];
    final state = raw is String && raw.isNotEmpty ? raw : null;
    if (state != null && _falhas.contains(state)) {
      failed.add(name);
    } else if (state == null || _pendentes.contains(state)) {
      pending.add(name);
    }
  }
  return (failed, pending);
}

Future<int> _unresolvedThreads(
  GhRunner gh,
  String owner,
  String repo,
  int number,
) async {
  final out = await gh.run([
    'api',
    'graphql',
    '-f',
    'query=$_threadsQuery',
    '-F',
    'o=$owner',
    '-F',
    'r=$repo',
    '-F',
    'n=$number',
  ]);
  final data = jsonDecode(out) as Map<String, dynamic>;
  final nodes =
      data['data']['repository']['pullRequest']['reviewThreads']['nodes']
          as List;
  return nodes.where((t) => t['isResolved'] != true).length;
}

/// Espera os dois juntos; se algum falhar, sobe o primeiro erro.
Future<(A, B)> _emParalelo<A, B>(Future<A> a, Future<B> b) async {
  await Future.wait<Object?>([a, b]);
  return (await a, await b);
}

/// Quantas PRs são lidas ao mesmo tempo (cada uma são dois `gh`). O teto
/// evita abrir dezenas de processos de uma vez e o limite de uso do GitHub.
const maxPrsEmParalelo = 6;

Future<PrStatus> _scanOne(GhRunner gh, String full, int number) async {
  final parts = full.split('/');
  final (out, threads) = await _emParalelo(
    gh.run([
      'pr',
      'view',
      '$number',
      '-R',
      full,
      '--json',
      'number,title,url,isDraft,headRefName,baseRefName,mergeable,'
          'mergeStateStatus,reviewDecision,statusCheckRollup,comments',
    ]),
    _unresolvedThreads(gh, parts[0], parts[1], number),
  );
  final d = jsonDecode(out) as Map<String, dynamic>;
  final (failed, pending) = classifyChecks(
    d['statusCheckRollup'] as List<dynamic>?,
  );
  final mergeable = d['mergeable'] as String?;
  final mergeState = d['mergeStateStatus'] as String?;
  final decision = d['reviewDecision'] as String?;
  final blockers = <String>[];
  if (d['isDraft'] == true) blockers.add('draft');
  if (mergeable == 'CONFLICTING' || mergeState == 'DIRTY') {
    blockers.add('conflict');
  }
  if (mergeState == 'BEHIND') blockers.add('behind');
  if (failed.isNotEmpty) blockers.add('ci_failed');
  if (decision == 'CHANGES_REQUESTED') blockers.add('changes_requested');
  if (threads > 0) blockers.add('unresolved_comments');
  return PrStatus(
    repo: full,
    number: d['number'] as int,
    title: d['title'] as String,
    url: d['url'] as String,
    branch: d['headRefName'] as String,
    base: d['baseRefName'] as String,
    mergeable: mergeable,
    mergeState: mergeState,
    reviewDecision: decision,
    unresolvedThreads: threads,
    failedChecks: failed,
    pendingChecks: pending,
    blockers: blockers,
    awaitingReview:
        (decision == null || decision == '' || decision == 'REVIEW_REQUIRED') &&
        blockers.isEmpty,
  );
}

/// Busca as PRs abertas do usuário e lê a situação de cada uma.
///
/// Lê até [maxPrsEmParalelo] PRs por vez e devolve na ordem da listagem.
/// Falha ao listar sobe como exceção; falha numa PR vira um [PrStatus] com
/// `error`, sem derrubar as outras.
Future<List<PrStatus>> scanPrs(GhRunner gh, {String? owner}) async {
  final out = await gh.run([
    'search',
    'prs',
    '--author',
    '@me',
    '--state',
    'open',
    '--limit',
    '100',
    '--json',
    'number,repository,url',
    if (owner != null && owner.isNotEmpty) ...['--owner', owner],
  ]);
  final list = jsonDecode(out) as List;
  final report = List<PrStatus?>.filled(list.length, null);
  var next = 0;

  Future<void> worker() async {
    while (next < list.length) {
      final i = next++;
      final raw = list[i];
      final full = raw['repository']['nameWithOwner'] as String;
      final number = raw['number'] as int;
      try {
        report[i] = await _scanOne(gh, full, number);
      } catch (e) {
        if (e is GhNaoInstalado || e is GhNaoAutenticado) {
          next = list.length; // Nenhuma outra PR vai funcionar.
          rethrow;
        }
        report[i] = PrStatus.comErro(
          repo: full,
          number: number,
          url: raw['url'] as String? ?? '',
          error: '$e',
        );
      }
    }
  }

  await Future.wait([
    for (var w = 0; w < math.min(maxPrsEmParalelo, list.length); w++) worker(),
  ]);
  return report.cast<PrStatus>();
}
