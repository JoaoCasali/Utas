import 'package:flutter/painting.dart';
import 'package:path/path.dart' as p;
import 'package:re_highlight/languages/all.dart';
import 'package:re_highlight/re_highlight.dart';

/// Converte código-fonte em uma lista de linhas já coloridas, para
/// renderização virtualizada (uma linha por item de lista).
class CodeHighlighter {
  CodeHighlighter._() {
    _highlight.registerLanguages(builtinAllLanguages);
  }

  static final CodeHighlighter instance = CodeHighlighter._();

  final Highlight _highlight = Highlight();

  static const Map<String, String> _extensionToLanguage = {
    'dart': 'dart',
    'ts': 'typescript',
    'tsx': 'typescript',
    'mts': 'typescript',
    'cts': 'typescript',
    'js': 'javascript',
    'jsx': 'javascript',
    'mjs': 'javascript',
    'cjs': 'javascript',
    'py': 'python',
    'rb': 'ruby',
    'rs': 'rust',
    'go': 'go',
    'java': 'java',
    'kt': 'kotlin',
    'kts': 'kotlin',
    'swift': 'swift',
    'cs': 'csharp',
    'c': 'c',
    'h': 'c',
    'cpp': 'cpp',
    'cc': 'cpp',
    'hpp': 'cpp',
    'php': 'php',
    'sql': 'sql',
    'json': 'json',
    'yaml': 'yaml',
    'yml': 'yaml',
    'xml': 'xml',
    'html': 'xml',
    'htm': 'xml',
    'vue': 'xml',
    'svelte': 'xml',
    'css': 'css',
    'scss': 'scss',
    'less': 'less',
    'md': 'markdown',
    'sh': 'bash',
    'bash': 'bash',
    'zsh': 'bash',
    'ps1': 'powershell',
    'psm1': 'powershell',
    'toml': 'ini',
    'ini': 'ini',
    'gradle': 'gradle',
    'lua': 'lua',
    'r': 'r',
    'scala': 'scala',
    'ex': 'elixir',
    'exs': 'elixir',
    'erl': 'erlang',
    'hs': 'haskell',
    'clj': 'clojure',
    'fs': 'fsharp',
    'pl': 'perl',
    'proto': 'protobuf',
    'graphql': 'graphql',
    'gql': 'graphql',
  };

  static const Map<String, String> _fileNameToLanguage = {
    'dockerfile': 'dockerfile',
    'makefile': 'makefile',
    'cmakelists.txt': 'cmake',
  };

  String? languageFor(String filePath) {
    final name = p.basename(filePath).toLowerCase();
    final byName = _fileNameToLanguage[name];
    if (byName != null) return byName;
    final ext = p.extension(name).replaceFirst('.', '');
    final lang = _extensionToLanguage[ext] ?? ext;
    return _highlight.getLanguage(lang) != null ? lang : null;
  }

  /// Retorna uma lista de [TextSpan], um por linha do arquivo.
  List<TextSpan> highlightLines(
    List<String> lines, {
    required String filePath,
    required TextStyle baseStyle,
    required Map<String, TextStyle> theme,
  }) {
    final language = languageFor(filePath);
    if (language == null) {
      return [for (final l in lines) TextSpan(text: l, style: baseStyle)];
    }

    final code = lines.join('\n');
    TextSpan? span;
    try {
      final result = _highlight.highlight(code: code, language: language);
      final renderer = TextSpanRenderer(baseStyle, theme);
      result.render(renderer);
      span = renderer.span;
    } catch (_) {
      span = null;
    }
    if (span == null) {
      return [for (final l in lines) TextSpan(text: l, style: baseStyle)];
    }

    final out = _splitIntoLines(span, baseStyle);
    // Garante o mesmo número de linhas do arquivo.
    while (out.length < lines.length) {
      out.add(TextSpan(text: '', style: baseStyle));
    }
    return out.length > lines.length ? out.sublist(0, lines.length) : out;
  }

  /// Achata a árvore de spans (herdando estilos) e quebra em `\n`.
  List<TextSpan> _splitIntoLines(TextSpan root, TextStyle baseStyle) {
    final lines = <List<TextSpan>>[[]];

    void visit(InlineSpan span, TextStyle inherited) {
      if (span is! TextSpan) return;
      final style = inherited.merge(span.style);
      final text = span.text;
      if (text != null && text.isNotEmpty) {
        final parts = text.split('\n');
        for (var i = 0; i < parts.length; i++) {
          if (i > 0) lines.add([]);
          if (parts[i].isNotEmpty) {
            lines.last.add(TextSpan(text: parts[i], style: style));
          }
        }
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        visit(child, style);
      }
    }

    visit(root, baseStyle);
    return [for (final l in lines) TextSpan(children: l, style: baseStyle)];
  }
}
