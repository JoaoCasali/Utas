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

class GhFalhou implements Exception {
  final String stderr;

  const GhFalhou(this.stderr);

  @override
  String toString() => stderr.isEmpty ? 'O gh falhou.' : stderr;
}

/// Decide qual exceção um `gh` com código diferente de zero representa.
Exception classificarFalhaGh(String stderr) {
  final text = stderr.toLowerCase();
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
