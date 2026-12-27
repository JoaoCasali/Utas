import 'dart:convert';

import 'package:utas/core/gh.dart';

/// `gh` falso: PRs por "repo#número" com os campos do `pr view`; para os cards,
/// os itens do board, as colunas e as issues por "dono/repo#número".
class FakeGh implements GhRunner {
  final List<Map<String, dynamic>> prs;
  final Map<String, int> threads;
  final Set<String> falhas;
  Object? falhaGeral;
  final List<List<String>> chamadas = [];

  /// Itens do board, como o `project item-list` os devolve.
  List<Map<String, dynamic>> itens;

  /// Opções do campo Status; `null` para um board sem o campo.
  List<String>? colunas;

  /// PRs de cada issue, por "dono/repo#número" (veja [fakeIssue]).
  final Map<String, Map<String, dynamic>> issues;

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
    this.itens = const [],
    this.colunas = const ['Em andamento', 'Em revisão', 'Entregue'],
    this.issues = const {},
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
    if (args[0] == 'project' && args[1] == 'field-list') {
      return jsonEncode({
        'fields': [
          {'name': 'Title'},
          if (colunas != null)
            {
              'name': 'Status',
              'options': [
                for (final c in colunas!) {'name': c},
              ],
            },
        ],
      });
    }
    if (args[0] == 'project' && args[1] == 'item-list') {
      return jsonEncode({'items': itens});
    }
    if (args[0] == 'api' && args.any((a) => a.contains('issue(number:'))) {
      String arg(String name) =>
          args.firstWhere((a) => a.startsWith('$name=')).substring(2);
      final key = '${arg('o')}/${arg('r')}#${arg('n')}';
      _lendo++;
      if (_lendo > picoDeLeituras) picoDeLeituras = _lendo;
      final demora = demoras[key];
      await (demora == null
          ? Future<void>.value()
          : Future<void>.delayed(demora));
      _lendo--;
      if (falhas.contains(key)) throw const GhFalhou('boom');
      return jsonEncode({
        'data': {
          'repository': {'issue': issues[key] ?? fakeIssue()},
        },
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

/// Item do board com uma issue de `minha-org/api`.
Map<String, dynamic> fakeItem(
  int number, {
  String status = 'Em andamento',
  String repo = 'minha-org/api',
  String type = 'Issue',
}) => {
  'status': status,
  'content': {
    'type': type,
    'number': number,
    'title': 'Card $number',
    'url': 'https://github.com/$repo/issues/$number',
    'repository': repo,
  },
};

/// PR como a consulta da issue a devolve.
Map<String, dynamic> fakeIssuePr(
  int number, {
  String state = 'OPEN',
  bool draft = false,
  String? author = 'eu',
  String owner = 'minha-org',
  String repo = 'api',
}) => {
  'number': number,
  'title': 'PR $number',
  'url': 'https://github.com/$owner/$repo/pull/$number',
  'state': state,
  'isDraft': draft,
  'headRefName': 'feat/x',
  'author': author == null ? null : {'login': author},
  'repository': {
    'name': repo,
    'owner': {'login': owner},
  },
};

/// Issue atribuída a "eu", com as PRs vinculadas e as que a citam.
Map<String, dynamic> fakeIssue({
  List<Map<String, dynamic>?> linked = const [],
  List<Map<String, dynamic>?> cited = const [],
}) => {
  'assignees': {
    'nodes': [
      {'login': 'eu'},
    ],
  },
  'closedByPullRequestsReferences': {'nodes': linked},
  'timelineItems': {
    'nodes': [
      for (final p in cited) p == null ? null : {'source': p},
    ],
  },
};
