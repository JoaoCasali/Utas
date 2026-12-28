import 'dart:convert';
import 'dart:io';

/// Executa o GitHub CLI (`gh`) e devolve o `stdout`.
abstract class GhRunner {
  Future<String> run(List<String> args);
}

class GhNaoInstalado implements Exception {
  const GhNaoInstalado();

  @override
  String toString() =>
      'GitHub CLI (gh) não encontrado. Instale o GitHub CLI '
      '(https://cli.github.com) e rode `gh auth login`.';
}

class GhNaoAutenticado implements Exception {
  const GhNaoAutenticado();

  @override
  String toString() => 'GitHub CLI sem login. Rode `gh auth login`.';
}

class GhSemPermissao implements Exception {
  /// Escopos que faltam ao login, separados por vírgula.
  final String escopos;

  const GhSemPermissao(this.escopos);

  @override
  String toString() =>
      'O login do GitHub CLI não tem permissão para ler o board. '
      'Rode `gh auth refresh -s $escopos`.';
}

class GhDesatualizado implements Exception {
  const GhDesatualizado();

  @override
  String toString() =>
      'O GitHub CLI é antigo demais para filtrar os cards. Atualize para a '
      '2.87.0 ou mais nova (https://cli.github.com).';
}

/// O `gh` não conseguiu descobrir o dono do board. Ele responde assim a
/// quase qualquer falha da busca, até de rede.
class GhDonoNaoLido implements Exception {
  final String stderr;

  const GhDonoNaoLido(this.stderr);

  @override
  String toString() => '$stderr\nConfira o dono do board e a conexão.';
}

class GhFalhou implements Exception {
  final String stderr;

  const GhFalhou(this.stderr);

  @override
  String toString() => stderr.isEmpty ? 'O gh falhou.' : stderr;
}

/// Decide qual exceção um `gh` com código diferente de zero representa.
Exception classificarFalhaGh(String stderr) {
  final text = stderr.toLowerCase();
  // Antes do login: a mensagem de escopo também fala em "authentication".
  if (text.contains('missing required scopes')) {
    final escopos = RegExp(
      r'missing required scopes \[([a-z0-9_: ,]+)\]',
    ).firstMatch(text)?.group(1)?.replaceAll(' ', '');
    return GhSemPermissao(escopos ?? 'read:project');
  }
  if (text.contains('unknown flag: --query')) return const GhDesatualizado();
  if (text.contains('unknown owner type')) return GhDonoNaoLido(stderr.trim());
  if (text.contains('auth login') ||
      text.contains('not logged') ||
      text.contains('authentication')) {
    return const GhNaoAutenticado();
  }
  return GhFalhou(stderr.trim());
}

/// Caminhos candidatos do `gh`: o do PATH e, no macOS, os do Homebrew
/// (um app aberto pelo Finder não herda o PATH do terminal).
List<String> candidatosGh({bool? isMac}) => [
  'gh',
  if (isMac ?? Platform.isMacOS) ...[
    '/opt/homebrew/bin/gh',
    '/usr/local/bin/gh',
  ],
];

class ProcessGhRunner implements GhRunner {
  final bool? isMac;

  const ProcessGhRunner({this.isMac});

  @override
  Future<String> run(List<String> args) async {
    for (final exe in candidatosGh(isMac: isMac)) {
      final ProcessResult result;
      try {
        // O gh escreve UTF-8; sem isso o Windows decodifica pela página de código.
        result = await Process.run(
          exe,
          args,
          stdoutEncoding: utf8,
          stderrEncoding: utf8,
        );
      } on ProcessException {
        continue;
      }
      if (result.exitCode != 0) {
        throw classificarFalhaGh('${result.stderr}');
      }
      return '${result.stdout}';
    }
    throw const GhNaoInstalado();
  }
}
