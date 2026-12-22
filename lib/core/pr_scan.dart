import 'dart:convert';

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
const _pendentes = {
  'IN_PROGRESS',
  'QUEUED',
  'PENDING',
  'WAITING',
  'EXPECTED',
};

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

Future<PrStatus> _scanOne(GhRunner gh, String full, int number) async {
  final parts = full.split('/');
  final out = await gh.run([
    'pr',
    'view',
    '$number',
    '-R',
    full,
    '--json',
    'number,title,url,isDraft,headRefName,baseRefName,mergeable,'
        'mergeStateStatus,reviewDecision,statusCheckRollup,comments',
  ]);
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
  final threads = await _unresolvedThreads(
    gh,
    parts[0],
    parts[1],
    d['number'] as int,
  );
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
  final report = <PrStatus>[];
  for (final raw in list) {
    final full = raw['repository']['nameWithOwner'] as String;
    final number = raw['number'] as int;
    try {
      report.add(await _scanOne(gh, full, number));
    } on GhNaoInstalado {
      rethrow;
    } on GhNaoAutenticado {
      rethrow;
    } catch (e) {
      report.add(
        PrStatus.comErro(
          repo: full,
          number: number,
          url: raw['url'] as String? ?? '',
          error: '$e',
        ),
      );
    }
  }
  return report;
}
