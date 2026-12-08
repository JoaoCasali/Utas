/// Formato do JSON de apresentação gerado pela IA.
///
/// Veja `schema/utas.schema.json` para a especificação formal.
class Presentation {
  final String title;

  /// Pasta base para resolver caminhos relativos dos `steps[].file`.
  /// Se for relativa, é resolvida a partir da pasta do próprio JSON.
  final String? root;

  final List<PresentationStep> steps;

  const Presentation({required this.title, this.root, required this.steps});

  factory Presentation.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['steps'];
    if (rawSteps is! List || rawSteps.isEmpty) {
      throw const FormatException('"steps" deve ser uma lista não vazia.');
    }
    return Presentation(
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? json['title'] as String
          : 'Apresentação',
      root: json['root'] as String?,
      steps: [
        for (var i = 0; i < rawSteps.length; i++)
          PresentationStep.fromJson(rawSteps[i], index: i),
      ],
    );
  }
}

class PresentationStep {
  /// Explicação em Markdown.
  final String text;

  /// Caminho do arquivo (absoluto ou relativo a `root`).
  final String file;

  /// Linhas 1-based, inclusivas.
  final int startLine;
  final int endLine;

  /// Trecho esperado nas linhas indicadas. Opcional; usado para
  /// reencontrar o trecho caso o arquivo tenha mudado depois do JSON.
  final String? snippet;

  /// Título curto opcional da etapa.
  final String? title;

  const PresentationStep({
    required this.text,
    required this.file,
    required this.startLine,
    required this.endLine,
    this.snippet,
    this.title,
  });

  factory PresentationStep.fromJson(dynamic json, {required int index}) {
    String where(String field) => 'steps[$index].$field';

    if (json is! Map<String, dynamic>) {
      throw FormatException('steps[$index] deve ser um objeto.');
    }
    final text = json['text'];
    final file = json['file'];
    final start = json['startLine'];
    final end = json['endLine'];

    if (text is! String) throw FormatException('${where('text')} é obrigatório (string).');
    if (file is! String || file.isEmpty) {
      throw FormatException('${where('file')} é obrigatório (string).');
    }
    if (start is! int || start < 1) {
      throw FormatException('${where('startLine')} deve ser inteiro >= 1.');
    }
    if (end is! int || end < start) {
      throw FormatException('${where('endLine')} deve ser inteiro >= startLine.');
    }

    return PresentationStep(
      text: text,
      file: file,
      startLine: start,
      endLine: end,
      snippet: json['snippet'] as String?,
      title: json['title'] as String?,
    );
  }
}
