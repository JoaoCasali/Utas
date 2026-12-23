import 'dart:convert';

import 'package:utas/core/gh.dart';

/// `gh` falso: PRs por "repo#número" com os campos do `pr view`.
class FakeGh implements GhRunner {
  final List<Map<String, dynamic>> prs;
  final Map<String, int> threads;
  final Set<String> falhas;
  Object? falhaGeral;
  final List<List<String>> chamadas = [];

  /// Demora de cada `pr view`, por "repo#número".
  final Map<String, Duration> demoras;
  int _lendo = 0;

  /// Maior número de `pr view` rodando ao mesmo tempo.
  int picoDeLeituras = 0;

  FakeGh({
    this.prs = const [],
    this.threads = const {},
    this.falhas = const {},
    this.falhaGeral,
    this.demoras = const {},
  });

  int get buscas => chamadas.where((c) => c.first == 'search').length;

  @override
  Future<String> run(List<String> args) async {
    chamadas.add(args);
    if (falhaGeral != null) throw falhaGeral!;
    if (args[0] == 'search') {
      return jsonEncode([
        for (final p in prs)
          {
            'number': p['number'],
            'url': p['url'] ?? 'https://x/${p['repo']}/${p['number']}',
            'repository': {'nameWithOwner': p['repo']},
          },
      ]);
    }
    if (args[0] == 'pr') {
      final key = '${args[4]}#${args[2]}';
      _lendo++;
      if (_lendo > picoDeLeituras) picoDeLeituras = _lendo;
      // Sem demora, só cede a vez: um timer não dispara no relógio dos testes
      // de widget.
      final demora = demoras[key];
      await (demora == null
          ? Future<void>.value()
          : Future<void>.delayed(demora));
      _lendo--;
      if (falhas.contains(key)) throw const GhFalhou('boom');
      final p = prs.firstWhere((p) => '${p['repo']}#${p['number']}' == key);
      return jsonEncode({
        'number': p['number'],
        'title': p['title'] ?? 'Titulo ${p['number']}',
        'url': p['url'] ?? 'https://x/${p['repo']}/${p['number']}',
        'isDraft': p['isDraft'] ?? false,
        'headRefName': p['head'] ?? 'feat/a',
        'baseRefName': 'main',
        'mergeable': p['mergeable'] ?? 'MERGEABLE',
        'mergeStateStatus': p['mergeState'] ?? 'CLEAN',
        'reviewDecision': p['review'],
        'statusCheckRollup': p['checks'] ?? [],
        'comments': [],
      });
    }
    if (args[0] == 'api') {
      final repo = args.firstWhere((a) => a.startsWith('r=')).substring(2);
      final owner = args.firstWhere((a) => a.startsWith('o=')).substring(2);
      final n = args.firstWhere((a) => a.startsWith('n=')).substring(2);
      final count = threads['$owner/$repo#$n'] ?? 0;
      return jsonEncode({
        'data': {
          'repository': {
            'pullRequest': {
              'reviewThreads': {
                'nodes': [
                  for (var i = 0; i < count; i++) {'isResolved': false},
                  {'isResolved': true},
                ],
              },
            },
          },
        },
      });
    }
    throw StateError('chamada inesperada: $args');
  }
}
