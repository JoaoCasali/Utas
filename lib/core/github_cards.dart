/// Origem dos cards: um board do GitHub Projects.
library;

import 'dart:convert';

import '../models/cards.dart';
import '../models/painel.dart';
import 'gh.dart';

/// O JSON cita colunas que o board não tem.
class ColunasInexistentes implements Exception {
  final List<String> nomes;
  final List<String> doBoard;

  const ColunasInexistentes(this.nomes, this.doBoard);

  String _lista(List<String> nomes) => nomes.map((n) => '"$n"').join(', ');

  @override
  String toString() =>
      'Coluna inexistente no board: ${_lista(nomes)}. '
      'Colunas do board: ${_lista(doBoard)}.';
}

/// O board não tem o campo `Status`, de onde saem as colunas.
class BoardSemStatus implements Exception {
  const BoardSemStatus();

  @override
  String toString() =>
      'O board não tem o campo "Status", usado para as colunas.';
}

/// Confere as colunas citadas em `watch` e nas regras e devolve os cards
/// (issues) atribuídos ao usuário nas colunas acompanhadas.
Future<List<BoardCard>> lerCards(GhRunner gh, GithubCardsSource source) async {
  await _conferirColunas(gh, source);

  // Um nome com aspas quebraria a consulta: aí só o filtro local vale.
  final status = source.watch.any((c) => c.contains('"'))
      ? ''
      : ' status:${source.watch.map((c) => '"$c"').join(',')}';
  final out = await gh.run([
    'project',
    'item-list',
    '${source.board}',
    '--owner',
    source.owner,
    '--limit',
    '500',
    '--query',
    'assignee:@me is:issue$status',
    '--format',
    'json',
  ]);
  final items = (jsonDecode(out) as Map<String, dynamic>)['items'] as List;
  return [
    for (final item in items)
      if (item['content'] case {
        'type': 'Issue',
        'number': final int number,
        'title': final String title,
        'url': final String url,
      })
        if (source.watch.contains(item['status']))
          BoardCard(
            id: '#$number',
            title: title.trim(),
            url: url,
            column: item['status'] as String,
          ),
  ];
}

Future<void> _conferirColunas(GhRunner gh, GithubCardsSource source) async {
  final out = await gh.run([
    'project',
    'field-list',
    '${source.board}',
    '--owner',
    source.owner,
    // O padrão são 30 campos, e o Status poderia ficar de fora.
    '--limit',
    '100',
    '--format',
    'json',
  ]);
  final fields = (jsonDecode(out) as Map<String, dynamic>)['fields'] as List;
  List<String>? colunas;
  for (final field in fields) {
    if (field['name'] == 'Status' && field['options'] is List) {
      colunas = [
        for (final o in field['options'] as List) o['name'] as String,
      ];
    }
  }
  if (colunas == null) throw const BoardSemStatus();

  final citadas = {
    ...source.watch,
    for (final rule in source.rules.values) ?rule.column,
  };
  final erradas = citadas.where((c) => !colunas!.contains(c)).toList();
  if (erradas.isNotEmpty) throw ColunasInexistentes(erradas, colunas);
}
