import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:utas/ui/explicacao_markdown.dart';

/// Os trechos de texto pintados na tela, cada um com o estilo efetivo.
List<(String, TextStyle)> _runs(WidgetTester tester) {
  final runs = <(String, TextStyle)>[];
  void visit(InlineSpan span, TextStyle inherited) {
    if (span is! TextSpan) return;
    final style = inherited.merge(span.style);
    if (span.text != null) runs.add((span.text!, style));
    for (final child in span.children ?? const <InlineSpan>[]) {
      visit(child, style);
    }
  }

  for (final rich in tester.widgetList<RichText>(
    find.byWidgetPredicate((w) => w is RichText),
  )) {
    visit(rich.text, const TextStyle());
  }
  return runs;
}

TextStyle _styleOf(WidgetTester tester, String text) =>
    _runs(tester).firstWhere((r) => r.$1.contains(text)).$2;

Future<void> _pump(
  WidgetTester tester,
  String text, {
  void Function(Uri uri)? onOpenLink,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        body: SingleChildScrollView(
          child: ExplicacaoMarkdown(
            text: text,
            onOpenLink: onOpenLink ?? (_) {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('títulos em negrito, no tamanho certo e com a linha', (
    tester,
  ) async {
    await _pump(tester, '# Um\n\n## Dois\n\n### Três\n\n#### Quatro');

    for (final (title, size) in [
      ('Um', 32.0),
      ('Dois', 24.0),
      ('Três', 20.0),
      ('Quatro', 16.0),
    ]) {
      final style = _styleOf(tester, title);
      expect(style.fontSize, size, reason: title);
      expect(style.fontWeight, FontWeight.bold, reason: title);
    }
    // Só os níveis 1 a 3 têm a linha.
    expect(find.byType(Divider), findsNWidgets(3));
  });

  testWidgets('negrito, itálico, código no texto e citação', (tester) async {
    await _pump(tester, '**forte** *torto* `codigo`\n\n> citado');

    expect(_styleOf(tester, 'forte').fontWeight, FontWeight.bold);
    expect(_styleOf(tester, 'torto').fontStyle, FontStyle.italic);
    final code = _styleOf(tester, 'codigo');
    expect(code.fontFamily, 'Consolas');
    expect(code.fontSize, closeTo(13.5, 0.01));
    expect(code.color, const Color(0xff22c55e));
    expect(_styleOf(tester, 'citado').color, const Color(0xffd0d7de));
  });

  testWidgets('tocar num link chama a função com o endereço', (tester) async {
    final opened = <Uri>[];
    await _pump(
      tester,
      '[abrir](https://example.com/x)',
      onOpenLink: opened.add,
    );

    final style = _styleOf(tester, 'abrir');
    expect(style.color, const Color(0xff22c55e));
    expect(style.decoration, TextDecoration.underline);

    await tester.tapOnText(find.textRange.ofSubstring('abrir'));
    expect(opened, [Uri.parse('https://example.com/x')]);
  });

  testWidgets('cada nível de lista tem um marcador', (tester) async {
    await _pump(tester, '- um\n  - dois\n    - três\n\n1. primeiro');

    final markers = tester
        .widgetList<ListMarker>(find.byType(ListMarker))
        .map((m) => m.level)
        .toList();
    expect(markers, [0, 1, 2]);
    expect(find.text('1.'), findsOneWidget);
  });

  testWidgets('na tabela, só o cabeçalho sai em negrito', (tester) async {
    await _pump(tester, '| Cabeça | Outra |\n| --- | --- |\n| corpo | dado |');

    expect(_styleOf(tester, 'Cabeça').fontWeight, FontWeight.w600);
    final body = _styleOf(tester, 'corpo').fontWeight;
    expect(body == null || body == FontWeight.w400, isTrue, reason: '$body');
  });

  testWidgets('tabela larga não lança exceção', (tester) async {
    final header = List.generate(12, (i) => 'coluna$i').join(' | ');
    final marks = List.filled(12, '---').join(' | ');
    final row = List.filled(12, 'um texto bem comprido na célula').join(' | ');
    await _pump(tester, '| $header |\n| $marks |\n| $row |');

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(Table)).width, lessThanOrEqualTo(800));
  });

  testWidgets('negrito, código, link e marcas dentro das células', (
    tester,
  ) async {
    final opened = <Uri>[];
    await _pump(
      tester,
      '| A | B |\n| --- | --- |\n'
      '| **forte** `a|b` | [abrir](https://example.com/x) |\n'
      '| - | [ver][r] |\n\n'
      '[r]: https://example.com/r',
      onOpenLink: opened.add,
    );

    expect(_styleOf(tester, 'forte').fontWeight, FontWeight.bold);
    expect(_styleOf(tester, 'a|b').fontFamily, 'Consolas');
    expect(find.byType(ListMarker), findsNothing);
    await tester.tapOnText(find.textRange.ofSubstring('abrir'));
    await tester.tapOnText(find.textRange.ofSubstring('ver'));
    expect(opened, [
      Uri.parse('https://example.com/x'),
      Uri.parse('https://example.com/r'),
    ]);
  });

  const code = '```python\ndef soma(a, b):\n    return a + b\n```';
  const copied = 'def soma(a, b):\n    return a + b';

  /// Guarda o que o app manda para a área de transferência.
  List<String> mockClipboard(WidgetTester tester) {
    final written = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          written.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    return written;
  }

  testWidgets('bloco de código sem linguagem nem botão, com fonte de código', (
    tester,
  ) async {
    await _pump(tester, code);

    final style = _styleOf(tester, 'return');
    expect(style.fontFamily, 'Consolas');
    expect(style.fontFamilyFallback, ['Menlo', 'SF Mono', 'monospace']);
    expect(find.textContaining('python'), findsNothing);
    expect(find.byType(IconButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets(
    'selecionar e copiar um bloco de código mantém as quebras de linha',
    (tester) async {
      final written = mockClipboard(tester);
      await _pump(tester, code);

      await tester.tap(find.textContaining('soma'));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(written.single.replaceAll('\r\n', '\n'), copied);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('o menu do botão direito abre e copia', (tester) async {
    final written = mockClipboard(tester);
    await _pump(tester, 'palavra');

    Future<void> rightClick() async {
      final mouse = await tester.startGesture(
        tester.getCenter(find.textContaining('palavra')),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await mouse.up();
      await tester.pumpAndSettle();
    }

    // Sem seleção, o menu do Windows só oferece selecionar tudo.
    await rightClick();
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    if (find.text('Copy').evaluate().isEmpty) await rightClick();

    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(written, ['palavra']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  group('texto sem mudança de sentido', () {
    for (final (source, shown) in [
      (r'veja lista[0] aqui', r'veja lista[0] aqui'),
      (r'uma nota [1] solta', r'uma nota [1] solta'),
      (r'escape \(abc\) no meio', r'escape (abc) no meio'),
      (r'\(abc\) no começo', r'(abc) no começo'),
      (r'classe \[a-z\] no meio', r'[a-z]'),
      (r'\[a-z\] no começo', r'[a-z]'),
      (r'um List<String> aqui', r'um List<String> aqui'),
      (r'soma $x + $y$ aqui', r'soma $x + $y$ aqui'),
    ]) {
      testWidgets(source, (tester) async {
        await _pump(tester, source);
        final screen = _runs(tester).map((r) => r.$1).join();
        expect(screen, contains(shown));
      });
    }

    testWidgets('número com endereço definido continua sendo link', (
      tester,
    ) async {
      final opened = <Uri>[];
      await _pump(
        tester,
        'ver [1]\n\n[1]: https://example.com/a',
        onOpenLink: opened.add,
      );
      await tester.tapOnText(find.textRange.ofSubstring('1'));
      expect(opened, [Uri.parse('https://example.com/a')]);
    });
  });
}
