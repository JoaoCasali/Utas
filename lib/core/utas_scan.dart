import 'dart:convert';
import 'dart:io';

import '../models/painel.dart';
import 'cards_scan.dart';
import 'gh.dart';
import 'notificacao.dart';
import 'pasta_padrao.dart' as pasta_padrao;
import 'pr_scan.dart';

const usoUtasScan = '''Uso: utas-scan <comando>

  prs [--owner X]        imprime em JSON as PRs abertas e seus impeditivos
  cards <painel.json>    imprime em JSON os cards do painel, já conferidos
  notify <painel.json>   notifica o resumo das PRs do painel com fonte
  pasta                  cria e imprime a pasta padrão dos JSONs''';

typedef Notificador = Future<void> Function(String message, {String? path});

/// Corpo do `utas-scan`. Devolve o código de saída.
Future<int> runUtasScan(
  List<String> args, {
  GhRunner? gh,
  required StringSink out,
  required StringSink err,
  Notificador? notifier,
  Future<String> Function()? pastaFn,
}) async {
  if (args.isEmpty) {
    err.writeln(usoUtasScan);
    return 64;
  }
  final runner = gh ?? const ProcessGhRunner();
  final notify = notifier ?? notificar;
  final rest = args.sublist(1);
  switch (args.first) {
    case 'prs':
      final String? owner;
      if (rest.isEmpty) {
        owner = null;
      } else if (rest.length == 2 && rest[0] == '--owner') {
        owner = rest[1];
      } else if (rest.length == 1 && rest[0].startsWith('--owner=')) {
        owner = rest[0].substring('--owner='.length);
      } else {
        err.writeln(usoUtasScan);
        return 64;
      }
      try {
        final prs = await scanPrs(runner, owner: owner);
        out.writeln(
          const JsonEncoder.withIndent('  ').convert([
            for (final p in prs) p.toJson(),
          ]),
        );
        return 0;
      } catch (e) {
        err.writeln('$e');
        return 1;
      }
    case 'cards':
      if (rest.length != 1) {
        err.writeln(usoUtasScan);
        return 64;
      }
      return _cards(rest.single, runner, out, err);
    case 'notify':
      if (rest.length != 1) {
        err.writeln(usoUtasScan);
        return 64;
      }
      return _notify(rest.single, runner, notify, out, err);
    case 'pasta':
      if (rest.isNotEmpty) {
        err.writeln(usoUtasScan);
        return 64;
      }
      out.writeln(await (pastaFn ?? pasta_padrao.garantirPastaPadrao)());
      return 0;
    default:
      err.writeln(usoUtasScan);
      return 64;
  }
}

Future<PainelSource> _lerFonte(String path) async {
  final decoded = jsonDecode(await File(path).readAsString());
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('O JSON deve ser um objeto na raiz.');
  }
  final source = Painel.fromJson(decoded).source;
  if (source == null) {
    throw const FormatException('O painel não tem "source".');
  }
  return source;
}

Future<int> _cards(
  String path,
  GhRunner gh,
  StringSink out,
  StringSink err,
) async {
  try {
    final source = await _lerFonte(path);
    if (source is! GithubCardsSource) {
      throw const FormatException(
        'O painel não tem uma fonte de cards ("type": "github-cards").',
      );
    }
    final cards = await scanCards(gh, source);
    out.writeln(
      const JsonEncoder.withIndent('  ').convert([
        for (final c in cards) c.toJson(),
      ]),
    );
    return 0;
  } catch (e) {
    err.writeln('$e');
    return 1;
  }
}

Future<int> _notify(
  String path,
  GhRunner gh,
  Notificador notify,
  StringSink out,
  StringSink err,
) async {
  String falha(Object e) {
    final text = '$e';
    return 'Falhou: ${text.length > 120 ? text.substring(0, 120) : text}';
  }

  try {
    final source = await _lerFonte(path);
    if (source is! GithubPrsSource) {
      // Curta: o aviso corta a mensagem em 120 caracteres.
      const recusa = 'O notify só aceita painel de PRs, não de cards.';
      await notify(falha(recusa));
      err.writeln(recusa);
      return 1;
    }
    final prs = (await scanPrs(
      gh,
      owner: source.owner,
    )).where((p) => p.error == null).toList();
    final blocked = prs.where((p) => p.blockers.isNotEmpty).length;
    final msg = blocked > 0
        ? '$blocked PR(s) com impeditivo de ${prs.length} abertas'
        : 'Nenhum impeditivo em ${prs.length} PR(s) abertas';
    await notify(msg, path: path);
    out.writeln(msg);
    return 0;
  } catch (e) {
    await notify(falha(e));
    err.writeln('$e');
    return 1;
  }
}
