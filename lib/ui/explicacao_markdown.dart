import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_highlight/styles/a11y-dark.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/code_highlighter.dart';
import 'app_colors.dart';

const _monoFamily = 'Consolas';
const _monoFallback = ['Menlo', 'SF Mono', 'monospace'];
const _textStyle = TextStyle(fontSize: 15, height: 1.6);
const _codeStyle = TextStyle(
  fontFamily: _monoFamily,
  fontFamilyFallback: _monoFallback,
  fontSize: 16,
);

// Tema sem o fundo do 'root', que daria lugar ao cinza do bloco.
final _codeTheme = Map.of(a11YDarkTheme)..remove('root');

Future<void> _launchInBrowser(Uri uri) async {
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

TextStyle _heading(double size, double lineHeight) => TextStyle(
  fontSize: size,
  height: lineHeight / size,
  fontWeight: FontWeight.bold,
  color: Colors.white,
);

/// Espaço acima da linha embaixo dos títulos de nível 1 a 3.
const _headingDividerSpace = [4.8, 3.6, 2.4];

const _styleSheet = GptMarkdownStyleSheet(
  inlineCode: InlineCodeStyle(
    fontFamily: _monoFamily,
    fontFamilyFallback: _monoFallback,
    fontSizeFactor: 0.9,
    color: AppColors.accent,
    backgroundColor: AppColors.surface,
    borderWidth: 0,
  ),
  link: LinkStyle(
    color: AppColors.accent,
    hoverColor: AppColors.accent,
    decoration: TextDecoration.underline,
  ),
  blockQuote: BlockQuoteStyle(
    barWidth: 4,
    barColor: Color(0xffd0d7de),
    padding: EdgeInsets.fromLTRB(16, 2, 0, 2),
    textStyle: TextStyle(color: Color(0xffd0d7de)),
  ),
  table: TableStyle(
    borderColor: AppColors.border,
    headerBackground: AppColors.surface,
    headerTextStyle: TextStyle(fontWeight: FontWeight.w600),
    // Tabela larga quebra o texto nas células, em vez de rolar.
    overflow: TableOverflow.wrap,
  ),
);

/// Texto em Markdown da explicação de uma etapa, selecionável.
class ExplicacaoMarkdown extends StatelessWidget {
  final String text;

  /// Chamado ao clicar num link. O padrão abre o endereço no navegador.
  final void Function(Uri uri) onOpenLink;

  const ExplicacaoMarkdown({
    super.key,
    required this.text,
    this.onOpenLink = _launchInBrowser,
  });

  void _open(String url, String title) {
    final uri = Uri.tryParse(url);
    if (uri != null) onOpenLink(uri);
  }

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: GptMarkdownTheme(
        gptThemeData: GptMarkdownThemeData(
          brightness: Brightness.dark,
          h1: _heading(32, 40),
          h2: _heading(24, 30),
          h3: _heading(20, 25),
          h4: _heading(16, 20),
          h5: _heading(16, 20),
          h6: _heading(16, 20),
          linkColor: AppColors.accent,
          linkHoverColor: AppColors.accent,
          hrLineColor: Colors.white,
          hrLineThickness: 2,
        ),
        child: GptMarkdown(
          text,
          style: _textStyle,
          html: false,
          styleSheet: _styleSheet,
          onLinkTap: _open,
          codeBuilder: (context, language, code, closed) =>
              _CodeBlock(language: language, code: code),
          // Citações de IA e fórmulas do pacote voltam a ser texto comum.
          inlineSourceTagBuilder: _sourceTag,
          inlineLatexBuilder: (d) =>
              TextSpan(text: '(${d.source})', style: d.style),
          blockLatexBuilder: (d) => Text('[${d.source}]', style: d.style),
          headingBuilder: (context, level, content, style) =>
              _Heading(level: level, child: content),
          unOrderedListBuilder: (context, child, config) =>
              _ListItem(child: child),
          orderedListBuilder: (context, number, child, config) =>
              _ListItem(number: number, child: child),
        ),
      ),
    );
  }
}

InlineSpan _sourceTag(SourceTagBuildDetails d) {
  final onTap = d.onTap;
  // Com `[1]: endereço` no texto, o número é um link e precisa abrir.
  if (onTap == null) return TextSpan(text: '[${d.id}]', style: d.style);
  return TappableTextSpan(
    text: d.id,
    onTap: onTap,
    style: d.style.copyWith(
      color: AppColors.accent,
      decoration: TextDecoration.underline,
    ),
  );
}

/// Bloco de código num único texto, para a cópia manter as quebras de linha.
class _CodeBlock extends StatelessWidget {
  final String language;
  final String code;

  const _CodeBlock({required this.language, required this.code});

  @override
  Widget build(BuildContext context) {
    final name = language.trim().split(RegExp(r'\s+')).first.toLowerCase();
    final lines = CodeHighlighter.instance.highlightLines(
      code.trimRight().split('\n'),
      filePath: 'x.${name.isEmpty ? 'dart' : name}',
      baseStyle: _codeStyle,
      theme: _codeTheme,
    );
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Color(0xff555555),
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text.rich(
          TextSpan(
            style: _codeStyle,
            children: [
              for (final (i, line) in lines.indexed) ...[
                if (i > 0) const TextSpan(text: '\n'),
                line,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final int level;
  final Widget child;

  const _Heading({required this.level, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        child,
        if (level <= _headingDividerSpace.length)
          Padding(
            padding: EdgeInsets.only(top: _headingDividerSpace[level - 1]),
            child: const Divider(height: 1, color: Color(0xffd7dde3)),
          ),
      ],
    );
  }
}

/// Item de lista: marcador numa coluna de 32 px. Sem número, o marcador muda
/// com o nível, contado pelos itens acima na árvore.
class _ListItem extends StatelessWidget {
  final String? number;
  final Widget child;

  const _ListItem({this.number, required this.child});

  @override
  Widget build(BuildContext context) {
    var level = 0;
    context.visitAncestorElements((element) {
      if (element.widget is _ListItem) level++;
      return true;
    });
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 32,
            child: number == null
                ? Padding(
                    padding: const EdgeInsets.only(top: 10.5),
                    child: Center(child: ListMarker(level: level)),
                  )
                : SelectionContainer.disabled(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 1),
                      child: Text(
                        '$number.',
                        textAlign: TextAlign.right,
                        style: _textStyle,
                      ),
                    ),
                  ),
          ),
          Flexible(child: child),
        ],
      ),
    );
  }
}

/// Marcador de 6 px: cheio no 1º nível, vazado no 2º, quadrado do 3º em diante.
@visibleForTesting
class ListMarker extends StatelessWidget {
  final int level;

  const ListMarker({super.key, required this.level});

  @override
  Widget build(BuildContext context) {
    const color = AppColors.textPrimary;
    return Container(
      width: 6,
      height: 6,
      decoration: switch (level) {
        0 => const BoxDecoration(shape: BoxShape.circle, color: color),
        1 => BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color),
        ),
        _ => const BoxDecoration(color: color),
      },
    );
  }
}
