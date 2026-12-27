import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:utas/main.dart';
import 'package:utas/ui/barra_titulo.dart';
import 'package:utas/ui/explicacao_markdown.dart';

Map<String, dynamic> _painel(String title, String itemTitle) => {
  'kind': 'painel',
  'title': title,
  'blocks': [
    {
      'sections': [
        {
          'items': [
            {'title': itemTitle},
          ],
        },
      ],
    },
  ],
};

void main() {
  testWidgets('abre a tela inicial sem JSON', (tester) async {
    await tester.pumpWidget(const UtasApp());
    expect(find.text('Utas'), findsOneWidget);
  });

  group('abas', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('utas_widget');
    });

    tearDown(() => dir.deleteSync(recursive: true));

    File write(String name, Object json) =>
        File('${dir.path}${Platform.pathSeparator}$name')
          ..writeAsStringSync(jsonEncode(json));

    /// Espera o IO assíncrono do carregador terminar.
    Future<void> settle(WidgetTester tester) async {
      // O IO roda fora do relógio falso; os microtasks de volta, dentro dele.
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (i > 0 &&
            find.byType(CircularProgressIndicator).evaluate().isEmpty) {
          return;
        }
      }
    }

    final demo = File('examples/demo.json').absolute.path;

    testWidgets('painel e apresentação abrem em duas abas', (tester) async {
      final painel = write(
        'painel.json',
        _painel('Meu painel', 'Item do painel'),
      );
      await tester.pumpWidget(UtasApp(initialPaths: [painel.path, demo]));
      await settle(tester);

      // A primeira aba (o painel) fica ativa.
      expect(find.text('Item do painel'), findsOneWidget);
      expect(find.text('Próxima'), findsNothing);

      // Atalhos de etapa não fazem nada no painel.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(find.text('Item do painel'), findsOneWidget);

      await tester.tap(find.text('Tour pelo próprio Utas'));
      await tester.pump();
      expect(find.text('Item do painel'), findsNothing);
      expect(find.text('Próxima'), findsOneWidget);
    });

    testWidgets('a barra de título é igual no painel e na apresentação', (
      tester,
    ) async {
      final painel = write('painel.json', _painel('Meu painel', 'Item'));
      await tester.pumpWidget(UtasApp(initialPaths: [painel.path, demo]));
      await settle(tester);

      (Rect, Offset, TextStyle?, Rect) barra(String title) {
        final text = find.descendant(
          of: find.byType(BarraTitulo),
          matching: find.text(title),
        );
        return (
          tester.getRect(find.byType(BarraTitulo)),
          tester.getTopLeft(text),
          tester.widget<Text>(text).style,
          tester.getRect(find.byIcon(Icons.refresh)),
        );
      }

      final doPainel = barra('Meu painel');
      await tester.tap(find.text('Tour pelo próprio Utas'));
      await tester.pump();
      expect(barra('Tour pelo próprio Utas'), doPainel);
    });

    testWidgets('clique do meio fecha a aba, ativa ou não', (tester) async {
      final painel = write('painel.json', _painel('Meu painel', 'Item'));
      await tester.pumpWidget(UtasApp(initialPaths: [painel.path, demo]));
      await settle(tester);

      Future<void> cliqueDoMeio(String title) async {
        await tester.tap(
          find.text(title).first,
          buttons: kMiddleMouseButton,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
      }

      await cliqueDoMeio('Tour pelo próprio Utas');
      expect(find.text('Tour pelo próprio Utas'), findsNothing);
      expect(find.text('Item'), findsOneWidget);

      await cliqueDoMeio('Meu painel');
      expect(find.text('Abrir JSON'), findsOneWidget);
    });

    testWidgets(
      'clique do meio vale na altura toda da faixa de abas',
      (tester) async {
        for (final y in [2.0, 36.0]) {
          await tester.pumpWidget(
            UtasApp(key: ValueKey(y), initialPaths: [demo]),
          );
          await settle(tester);
          await tester.tapAt(
            Offset(60, y),
            buttons: kMiddleMouseButton,
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump();
          expect(find.text('Abrir JSON'), findsOneWidget, reason: 'y = $y');
        }
      },
      // No desktop os botões são menores, e a aba encolhia com eles.
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets('explicação com título, lista, tabela e código abre', (
      tester,
    ) async {
      final apresentacao = write('explicacao.json', {
        'title': 'Explicação completa',
        'root': '.',
        'steps': [
          {
            'text':
                '# Título\n\n- item\n  - subitem\n\n'
                '| Cabeça |\n| --- |\n| corpo |\n\n'
                '```dart\nfinal x = 1;\n```',
            'file': 'fonte.dart',
            'startLine': 1,
            'endLine': 1,
          },
        ],
      });
      File('${dir.path}${Platform.pathSeparator}fonte.dart')
          .writeAsStringSync('// fonte\n');
      await tester.pumpWidget(UtasApp(initialPaths: [apresentacao.path]));
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(ExplicacaoMarkdown), findsOneWidget);
      expect(find.textContaining('final x = 1;'), findsOneWidget);
    });

    testWidgets('F5 relê o painel alterado', (tester) async {
      final painel = write('painel.json', _painel('Meu painel', 'Antes'));
      await tester.pumpWidget(UtasApp(initialPaths: [painel.path]));
      await settle(tester);
      expect(find.text('Antes'), findsOneWidget);

      painel.writeAsStringSync(jsonEncode(_painel('Meu painel', 'Depois')));
      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await settle(tester);
      expect(find.text('Depois'), findsOneWidget);
      expect(find.text('Antes'), findsNothing);
    });

    testWidgets('erro de formato mostra a mensagem com o campo', (
      tester,
    ) async {
      final painel = write('ruim.json', {
        'kind': 'painel',
        'blocks': [
          {
            'sections': [
              {
                'items': [
                  {'subtitle': 'sem título'},
                ],
              },
            ],
          },
        ],
      });
      await tester.pumpWidget(UtasApp(initialPaths: [painel.path]));
      await settle(tester);
      expect(
        find.textContaining('blocks[0].sections[0].items[0].title'),
        findsOneWidget,
      );
    });
  });
}
