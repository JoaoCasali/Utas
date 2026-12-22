import 'package:flutter_test/flutter_test.dart';
import 'package:utas/core/pr_scan.dart';
import 'package:utas/core/prs_painel.dart';
import 'package:utas/models/painel.dart';

PrStatus pr(
  int n, {
  List<String> blockers = const [],
  bool awaiting = false,
}) => PrStatus(
  repo: 'minha-org/api',
  number: n,
  title: 'Titulo',
  url: 'https://github.com/pr/$n',
  branch: 'feat/x$n',
  base: 'main',
  blockers: blockers,
  awaitingReview: awaiting,
  unresolvedThreads: 2,
  failedChecks: const ['lint'],
);

Map<String, Map<String, dynamic>> titles(Map<String, dynamic> block) => {
  for (final s in block['sections'] as List) s['title'] as String: s,
};

void main() {
  test('três seções, etiquetas só no impeditivo', () {
    final block = prsBlock([
      pr(1, blockers: ['conflict', 'ci_failed', 'unresolved_comments']),
      pr(2),
      pr(3, awaiting: true),
    ]);
    final s = titles(block);
    expect(s['Com impeditivo']!['level'], 'error');
    expect(s['Prontas para merge']!['level'], 'ok');
    expect(s['Aguardando review']!['level'], 'neutral');
    final blocked = (s['Com impeditivo']!['items'] as List).first as Map;
    expect(blocked['tags'], [
      'conflito com a base',
      'CI falhando: lint',
      '2 thread(s) aberta(s)',
    ]);
    expect(blocked['overline'], 'api');
    expect(blocked['title'], 'Titulo (#1)');
    expect(blocked['subtitle'], 'feat/x1 → main');
    expect(blocked['url'], 'https://github.com/pr/1');
    expect(((s['Prontas para merge']!['items'] as List).first as Map)['tags'],
        isEmpty);
    expect(((s['Aguardando review']!['items'] as List).first as Map)['tags'],
        isEmpty);
    PainelBlock.fromJson(block, index: 0);
  });

  test('seção vazia é omitida', () {
    expect(titles(prsBlock([pr(1)])).keys, ['Prontas para merge']);
  });

  test('nenhuma PR vira mensagem', () {
    final block = prsBlock([]);
    expect(block['message'], 'Nenhuma PR aberta.');
    expect(block.containsKey('sections'), isFalse);
    PainelBlock.fromJson(block, index: 0);
  });

  test('PR ilegível vai para Não consegui ler, com o erro em note', () {
    final block = prsBlock([
      pr(1),
      PrStatus.comErro(
        repo: 'minha-org/api',
        number: 9,
        url: 'https://github.com/pr/9',
        error: 'boom',
      ),
    ]);
    final s = titles(block);
    expect(s.keys, ['Prontas para merge', 'Não consegui ler']);
    final erro = s['Não consegui ler']!;
    expect(erro['level'], 'error');
    final item = (erro['items'] as List).single as Map;
    expect(item['title'], 'PR #9');
    expect(item['note'], 'boom');
    PainelBlock.fromJson(block, index: 0);
  });
}
