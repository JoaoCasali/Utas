import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/cards_painel.dart';
import '../core/cards_scan.dart';
import '../core/gh.dart';
import '../core/github_cards.dart';
import '../core/pr_scan.dart';
import '../core/prs_painel.dart';
import '../models/painel.dart';
import '../models/presentation.dart';

/// Documento do Utas carregado do disco: apresentação ou painel.
sealed class LoadedDocument {
  final String jsonPath;

  const LoadedDocument({required this.jsonPath});
}

/// Painel carregado do disco.
class LoadedPainel extends LoadedDocument {
  final Painel painel;

  /// Fonte de dados do JSON, se ele tiver uma.
  PainelSource? get source => painel.source;

  /// Hora da busca, quando o painel vem de uma fonte.
  final DateTime? fetchedAt;

  /// Hora em que o JSON foi gravado, quando os blocos vêm prontos nele.
  final DateTime? modifiedAt;

  /// Hora dos dados: a da busca ou a do arquivo.
  DateTime? get updatedAt => fetchedAt ?? modifiedAt;

  const LoadedPainel({
    required super.jsonPath,
    required this.painel,
    this.fetchedAt,
    this.modifiedAt,
  });
}

/// Apresentação carregada do disco, com os arquivos de código já lidos
/// e os intervalos de linha validados/corrigidos.
class LoadedPresentation extends LoadedDocument {
  /// Pasta base (absoluta) usada para resolver os caminhos das etapas.
  final String root;
  final Presentation presentation;
  final List<ResolvedStep> steps;

  const LoadedPresentation({
    required super.jsonPath,
    required this.root,
    required this.presentation,
    required this.steps,
  });
}

class ResolvedStep {
  final PresentationStep step;

  /// Caminho absoluto do arquivo.
  final String filePath;

  /// Linhas do arquivo, ou `null` se não foi possível ler.
  final List<String>? lines;

  /// Intervalo efetivo a destacar (1-based, inclusivo). Pode diferir do JSON
  /// se o trecho foi reencontrado via `snippet`.
  final int startLine;
  final int endLine;

  /// Avisos para mostrar ao usuário (arquivo ausente, trecho movido etc.).
  final List<String> warnings;

  const ResolvedStep({
    required this.step,
    required this.filePath,
    required this.lines,
    required this.startLine,
    required this.endLine,
    required this.warnings,
  });
}

/// `dd/MM/yyyy HH:mm`.
String formatarDataHora(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// Lê o JSON uma vez e despacha pelo campo `kind`: ausente ou `apresentacao`
/// → apresentação; `painel` → painel.
class DocumentLoader {
  /// [gh] e [now] existem para os testes.
  static Future<LoadedDocument> load(
    String jsonPath, {
    GhRunner? gh,
    DateTime Function()? now,
  }) async {
    final (absJson, decoded) = await _readJson(jsonPath);
    final kind = decoded['kind'];
    switch (kind) {
      case null:
      case 'apresentacao':
        return PresentationLoader._fromMap(absJson, decoded);
      case 'painel':
        final painel = Painel.fromJson(decoded);
        final source = painel.source;
        if (source == null) {
          return LoadedPainel(
            jsonPath: absJson,
            painel: painel,
            modifiedAt: await File(absJson).lastModified(),
          );
        }
        final runner = gh ?? const ProcessGhRunner();
        final String defaultTitle;
        final List<Map<String, dynamic>> blocks;
        final bool kanban;
        switch (source) {
          case GithubPrsSource():
            final prs = await scanPrs(runner, owner: source.owner);
            defaultTitle = 'PRs abertas';
            blocks = prsBlocks(prs);
            kanban = prs.isNotEmpty;
          case GithubCardsSource():
            defaultTitle = 'Meus cards';
            var achou = false;
            List<Map<String, dynamic>> lidos;
            try {
              final cards = await scanCards(runner, source);
              lidos = cardsBlocks(cards);
              achou = cards.isNotEmpty;
            } on ColunasInexistentes catch (e) {
              // Não é falha de atualização: os cards antigos saem da tela.
              lidos = [
                {'message': '$e'},
              ];
            }
            blocks = lidos;
            kanban = achou;
        }
        final fetchedAt = (now ?? DateTime.now)();
        final title = decoded['title'];
        return LoadedPainel(
          jsonPath: absJson,
          fetchedAt: fetchedAt,
          painel: Painel(
            title: title is String && title.trim().isNotEmpty
                ? title
                : defaultTitle,
            subtitle: formatarDataHora(fetchedAt),
            source: source,
            layout: kanban ? PainelLayout.kanban : PainelLayout.blocos,
            blocks: [
              for (final (i, block) in blocks.indexed)
                PainelBlock.fromJson(block, index: i),
            ],
          ),
        );
      default:
        throw FormatException('"kind" desconhecido: $kind');
    }
  }

  static Future<(String, Map<String, dynamic>)> _readJson(
      String jsonPath) async {
    final absJson = p.normalize(p.absolute(jsonPath));
    final file = File(absJson);
    if (!await file.exists()) {
      throw FileSystemException('Arquivo não encontrado', absJson);
    }

    final raw = await file.readAsString();
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('O JSON deve ser um objeto na raiz.');
    }
    return (absJson, decoded);
  }
}

class PresentationLoader {
  static Future<LoadedPresentation> load(String jsonPath) async {
    final (absJson, decoded) = await DocumentLoader._readJson(jsonPath);
    return _fromMap(absJson, decoded);
  }

  static Future<LoadedPresentation> _fromMap(
      String absJson, Map<String, dynamic> decoded) async {
    final presentation = Presentation.fromJson(decoded);

    final jsonDir = p.dirname(absJson);
    final root = presentation.root == null
        ? jsonDir
        : p.normalize(p.isAbsolute(presentation.root!)
            ? presentation.root!
            : p.join(jsonDir, presentation.root!));

    final cache = <String, List<String>?>{};
    final steps = <ResolvedStep>[];
    for (final step in presentation.steps) {
      final path = p.normalize(
          p.isAbsolute(step.file) ? step.file : p.join(root, step.file));
      final lines = cache.containsKey(path)
          ? cache[path]
          : (cache[path] = await _readLines(path));
      steps.add(_resolve(step, path, lines));
    }

    return LoadedPresentation(
      jsonPath: absJson,
      root: root,
      presentation: presentation,
      steps: steps,
    );
  }

  static Future<List<String>?> _readLines(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: true);
      return const LineSplitter().convert(text);
    } catch (_) {
      return null;
    }
  }

  static ResolvedStep _resolve(
      PresentationStep step, String path, List<String>? lines) {
    final warnings = <String>[];
    if (lines == null) {
      warnings.add('Não foi possível ler o arquivo: $path');
      return ResolvedStep(
        step: step,
        filePath: path,
        lines: null,
        startLine: step.startLine,
        endLine: step.endLine,
        warnings: warnings,
      );
    }

    var start = step.startLine;
    var end = step.endLine;

    final snippet = step.snippet;
    if (snippet != null && snippet.trim().isNotEmpty) {
      final relocated = _relocate(lines, snippet, start, end);
      if (relocated == null) {
        warnings.add('O trecho esperado (snippet) não foi encontrado no '
            'arquivo. O código pode ter mudado depois da apresentação.');
      } else if (relocated.$1 != start || relocated.$2 != end) {
        warnings.add('O trecho mudou de lugar: linhas $start–$end no JSON, '
            'agora em ${relocated.$1}–${relocated.$2}.');
        start = relocated.$1;
        end = relocated.$2;
      }
    }

    if (start > lines.length) {
      warnings.add('Linha inicial $start além do fim do arquivo '
          '(${lines.length} linhas).');
      start = lines.isEmpty ? 1 : lines.length;
    }
    if (end > lines.length) {
      if (start <= lines.length) {
        warnings.add('Linha final $end além do fim do arquivo '
            '(${lines.length} linhas).');
      }
      end = lines.isEmpty ? 1 : lines.length;
    }

    return ResolvedStep(
      step: step,
      filePath: path,
      lines: lines,
      startLine: start,
      endLine: end,
      warnings: warnings,
    );
  }

  /// Procura o `snippet` no arquivo, ignorando indentação e linhas vazias.
  /// Retorna o intervalo (1-based) onde ele está, preferindo a ocorrência mais
  /// próxima da linha original. `null` se não encontrar.
  static (int, int)? _relocate(
      List<String> lines, String snippet, int start, int end) {
    final wanted = const LineSplitter()
        .convert(snippet)
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (wanted.isEmpty) return (start, end);

    final normalized = lines.map((l) => l.trim()).toList();

    (int, int)? best;
    var bestDistance = 1 << 30;
    for (var i = 0; i < normalized.length; i++) {
      if (normalized[i] != wanted.first) continue;
      // Casa as demais linhas do snippet pulando linhas vazias do arquivo.
      var j = i;
      var k = 0;
      while (j < normalized.length && k < wanted.length) {
        if (normalized[j].isEmpty) {
          j++;
          continue;
        }
        if (normalized[j] != wanted[k]) break;
        j++;
        k++;
      }
      if (k != wanted.length) continue;

      final candidate = (i + 1, j); // j já é exclusivo → vira 1-based inclusivo
      final distance = (candidate.$1 - start).abs();
      if (distance < bestDistance) {
        best = candidate;
        bestDistance = distance;
      }
    }
    if (best == null) return null;
    // Trecho continua no lugar: mantém o intervalo original da IA.
    if (best.$1 == start) return (start, end);
    // Trecho moveu: desloca preservando o tamanho original do intervalo.
    final length = end - start;
    return (best.$1, best.$1 + length);
  }
}
