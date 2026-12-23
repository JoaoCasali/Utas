import 'package:flutter_test/flutter_test.dart';
import 'package:utas/core/gh.dart';
import 'package:utas/core/pr_scan.dart';

import 'fake_gh.dart';

Future<PrStatus> um(Map<String, dynamic> pr, {int threads = 0}) async {
  final full = 'org/repo';
  final gh = FakeGh(
    prs: [
      {'repo': full, 'number': 1, ...pr},
    ],
    threads: {'$full#1': threads},
  );
  return (await scanPrs(gh)).single;
}

void main() {
  test('PR limpa não tem impeditivo e aguarda review', () async {
    final s = await um({});
    expect(s.blockers, isEmpty);
    expect(s.awaitingReview, isTrue);
  });

  test('aprovada não aguarda review', () async {
    final s = await um({'review': 'APPROVED'});
    expect(s.blockers, isEmpty);
    expect(s.awaitingReview, isFalse);
  });

  test('draft', () async {
    expect((await um({'isDraft': true})).blockers, ['draft']);
  });

  test('conflito por CONFLICTING e por DIRTY', () async {
    expect((await um({'mergeable': 'CONFLICTING'})).blockers, ['conflict']);
    expect((await um({'mergeState': 'DIRTY'})).blockers, ['conflict']);
  });

  test('behind', () async {
    expect((await um({'mergeState': 'BEHIND'})).blockers, ['behind']);
  });

  test('CI falhando', () async {
    final s = await um({
      'checks': [
        {'name': 'build', 'conclusion': 'FAILURE'},
        {'name': 'lint', 'conclusion': 'SUCCESS'},
      ],
    });
    expect(s.blockers, ['ci_failed']);
    expect(s.failedChecks, ['build']);
  });

  test('CI pendente não bloqueia', () async {
    final s = await um({
      'checks': [
        {'name': 'build', 'status': 'IN_PROGRESS'},
        {'context': 'ext', 'state': 'PENDING'},
      ],
    });
    expect(s.blockers, isEmpty);
    expect(s.pendingChecks, ['build', 'ext']);
  });

  test('changes requested', () async {
    final s = await um({'review': 'CHANGES_REQUESTED'});
    expect(s.blockers, ['changes_requested']);
    expect(s.awaitingReview, isFalse);
  });

  test('threads não resolvidas', () async {
    final s = await um({}, threads: 2);
    expect(s.blockers, ['unresolved_comments']);
    expect(s.unresolvedThreads, 2);
  });

  test('BLOCKED + REVIEW_REQUIRED sem blocker aguarda review', () async {
    final s = await um({'mergeState': 'BLOCKED', 'review': 'REVIEW_REQUIRED'});
    expect(s.blockers, isEmpty);
    expect(s.awaitingReview, isTrue);
  });

  test('--owner é repassado', () async {
    final gh = FakeGh();
    await scanPrs(gh, owner: 'minha-org');
    final args = gh.chamadas.first;
    expect(args, containsAllInOrder(['--owner', 'minha-org']));
    final sem = FakeGh();
    await scanPrs(sem);
    expect(sem.chamadas.first, isNot(contains('--owner')));
  });

  test('falha numa PR não derruba as outras', () async {
    final gh = FakeGh(
      prs: [
        {'repo': 'org/a', 'number': 1},
        {'repo': 'org/b', 'number': 2},
      ],
      falhas: {'org/a#1'},
    );
    final r = await scanPrs(gh);
    expect(r[0].error, 'boom');
    expect(r[0].title, 'PR #1');
    expect(r[0].blockers, isEmpty);
    expect(r[1].error, isNull);
    expect(r[1].title, 'Titulo 2');
  });

  test('lê em paralelo, com teto, e mantém a ordem da listagem', () async {
    final gh = FakeGh(
      prs: [
        for (var i = 1; i <= 15; i++) {'repo': 'org/a', 'number': i},
      ],
      // A primeira é a mais lenta: termina depois das seguintes.
      demoras: {'org/a#1': const Duration(milliseconds: 50)},
    );
    final r = await scanPrs(gh);
    expect(r.map((p) => p.number), [for (var i = 1; i <= 15; i++) i]);
    expect(gh.picoDeLeituras, maxPrsEmParalelo);
  });

  test('gh ausente na listagem sobe', () {
    final gh = FakeGh(falhaGeral: const GhNaoInstalado());
    expect(scanPrs(gh), throwsA(isA<GhNaoInstalado>()));
  });

  test('toJson usa as chaves do scan.py', () async {
    final json = (await um({})).toJson();
    expect(json.keys, [
      'repo',
      'number',
      'title',
      'url',
      'branch',
      'base',
      'mergeable',
      'merge_state',
      'review_decision',
      'unresolved_threads',
      'failed_checks',
      'pending_checks',
      'blockers',
      'awaiting_review',
    ]);
  });

  test('classifyChecks', () {
    final (f, p) = classifyChecks([
      {'name': 'a', 'conclusion': 'TIMED_OUT'},
      {'name': 'b', 'conclusion': null, 'status': 'QUEUED'},
      {'name': 'c', 'conclusion': 'SUCCESS'},
      {'name': 'd'},
    ]);
    expect(f, ['a']);
    expect(p, ['b', 'd']);
    final (f2, p2) = classifyChecks(null);
    expect(f2, isEmpty);
    expect(p2, isEmpty);
  });
}
