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

Map<String, PainelBlock> colunas(List<PrStatus> prs) => {
  for (final (i, b) in prsBlocks(prs).indexed)
    b['title'] as String: PainelBlock.fromJson(b, index: i),
};

void main() {
  test('duas colunas, com as demais separadas em prontas e aguardando', () {
    final c = colunas([
      pr(1, blockers: ['conflict', 'ci_failed', 'unresolved_comments']),
      pr(2),
      pr(3, awaiting: true),
    ]);
    expect(c.keys, ['Com impeditivo', 'Sem impeditivo']);
    expect(c['Com impeditivo']!.level, PainelLevel.error);
    final blocked = c['Com impeditivo']!.sections.single.items.single;
    expect(blocked.tags, [
      'conflito com a base',
      'CI falhando: lint',
      '2 thread(s) aberta(s)',
    ]);
    expect(blocked.overline, 'api');
    expect(blocked.title, 'Titulo (#1)');
    expect(blocked.subtitle, 'feat/x1 → main');
    expect(blocked.url, 'https://github.com/pr/1');
    final demais = c['Sem impeditivo']!.sections;
    expect(demais.map((s) => s.title), [
      'Prontas para merge',
      'Aguardando review',
    ]);
    expect(demais[0].items.single.title, 'Titulo (#2)');
    expect(demais[1].items.single.title, 'Titulo (#3)');
    expect(demais[0].items.single.tags, isEmpty);
  });

  test('rascunho fica em Com impeditivo, em amarelo e com a etiqueta', () {
    final c = colunas([
      pr(1, blockers: ['draft', 'conflict']),
      pr(2, blockers: ['conflict']),
    ]);
    final items = c['Com impeditivo']!.sections.single.items;
    expect(items[0].level, PainelLevel.warning);
    expect(items[1].level, PainelLevel.error);
    expect(items[0].tags, [
      'em rascunho',
      'conflito com a base',
    ]);
  });

  test('coluna vazia continua, com mensagem', () {
    final c = colunas([pr(1)]);
    expect(c.keys, ['Com impeditivo', 'Sem impeditivo']);
    expect(c['Com impeditivo']!.message, 'Nenhuma PR.');
    expect(c['Sem impeditivo']!.sections.single.title, 'Prontas para merge');
  });

  test('nenhuma PR vira mensagem', () {
    expect(prsBlocks([]), [
      {'message': 'Nenhuma PR aberta.'},
    ]);
  });

  test('PR ilegível vai para Não consegui ler, com o erro em note', () {
    final c = colunas([
      pr(1),
      PrStatus.comErro(
        repo: 'minha-org/api',
        number: 9,
        url: 'https://github.com/pr/9',
        error: 'boom',
      ),
    ]);
    expect(c.keys.last, 'Não consegui ler');
    final item = c['Não consegui ler']!.sections.single.items.single;
    expect(item.title, 'PR #9');
    expect(item.note, 'boom');
  });
}
