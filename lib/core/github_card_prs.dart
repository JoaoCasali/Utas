/// Origem das PRs de um card: a issue dele no GitHub.
library;

import 'dart:convert';

import '../models/cards.dart';
import 'gh.dart';

const _issuePrsQuery =
    r'''query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){issue(number:$n){
assignees(first:20){nodes{login}}
closedByPullRequestsReferences(first:50,includeClosedPrs:true){nodes{...pr}}
timelineItems(last:100,itemTypes:[CROSS_REFERENCED_EVENT]){nodes{... on CrossReferencedEvent{source{...pr}}}}}}}
fragment pr on PullRequest{number title url state isDraft headRefName author{login} repository{name owner{login}}}''';

/// PRs ligadas à issue do card: as vinculadas e as que a citam. Das que só
/// citam, valem as de quem é responsável pelo card; as outras podem ser menção
/// de passagem. Só entram as dos repositórios de [owner], sem repetição.
Future<List<CardPr>> lerPrsDoCard(
  GhRunner gh,
  BoardCard card, {
  required String owner,
}) async {
  // https://github.com/<dono>/<repo>/issues/<numero>
  final [repoOwner, repo, _, number] = Uri.parse(card.url).pathSegments;
  final out = await gh.run([
    'api',
    'graphql',
    '-f',
    'query=$_issuePrsQuery',
    // Com -F, um repositório chamado "123" viraria número.
    '-f',
    'o=$repoOwner',
    '-f',
    'r=$repo',
    '-F',
    'n=$number',
  ]);
  final issue = (jsonDecode(out) as Map)['data']['repository']['issue'] as Map;
  List<Map> nodes(String field) =>
      ((issue[field] as Map?)?['nodes'] as List? ?? const [])
          .whereType<Map>()
          .toList();

  final people = {for (final a in nodes('assignees')) a['login'] as String};
  final cited = [
    for (final event in nodes('timelineItems'))
      // Uma citação que não vem de PR tem a origem vazia.
      if (event['source'] case final Map pr when pr['number'] != null)
        if (people.contains((pr['author'] as Map?)?['login'])) pr,
  ];

  final unicas = <(String, int), CardPr>{};
  for (final pr in [...nodes('closedByPullRequestsReferences'), ...cited]) {
    final repository = pr['repository'] as Map;
    final login = repository['owner']['login'] as String;
    if (login.toLowerCase() != owner.toLowerCase()) continue;
    final name = repository['name'] as String;
    final n = pr['number'] as int;
    unicas[(name, n)] = CardPr(
      repo: name,
      number: n,
      title: pr['title'] as String,
      url: pr['url'] as String,
      branch: pr['headRefName'] as String? ?? '',
      state: switch (pr['state']) {
        'MERGED' => PrState.merged,
        'CLOSED' => PrState.closed,
        _ => pr['isDraft'] == true ? PrState.draft : PrState.ready,
      },
    );
  }
  return unicas.values.toList()..sort((a, b) {
    final porRepo = a.repo.compareTo(b.repo);
    return porRepo != 0 ? porRepo : a.number.compareTo(b.number);
  });
}
