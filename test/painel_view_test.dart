import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:utas/models/painel.dart';
import 'package:utas/ui/painel_view.dart';

Painel _painel() => Painel.fromJson({
  'kind': 'painel',
  'title': 'PRs abertas',
  'subtitle': '08/12/2026 09:00',
  'blocks': [
    {
      'title': 'Bloco A',
      'sections': [
        {
          'title': 'Com impeditivo',
          'level': 'error',
          'items': [
            {
              'overline': 'api',
              'title': 'Com link (#1)',
              'url': 'https://example.com/pr/1',
              'tags': ['conflito'],
            },
            {'title': 'Sem link (#2)'},
          ],
        },
      ],
    },
    {
      'title': 'Bloco B',
      'sections': [
        {
          'title': 'Coluna errada',
          'level': 'warning',
          'items': [
            {
              'title': 'Card (#3)',
              'url': 'https://example.com/card/3',
              'note': 'motivo',
              'details': [
                {'text': 'api #1 - OPEN', 'url': 'https://example.com/pr/1'},
                {'text': 'branch feat/x'},
              ],
            },
          ],
        },
      ],
    },
    {'title': 'Bloco C', 'message': 'Nenhuma PR aberta.'},
  ],
});

Future<List<Uri>> _pump(
  WidgetTester tester,
  Size size, {
  Painel? painel,
  VoidCallback? onReload,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final opened = <Uri>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: PainelView(
          painel: painel ?? _painel(),
          jsonPath: 'pasta/painel.json',
          updatedAt: DateTime(2026, 12, 27, 14, 5),
          onOpenLink: opened.add,
          onReload: onReload ?? () {},
        ),
      ),
    ),
  );
  return opened;
}

void main() {
  testWidgets('mostra título, subtítulo, seções com contagem e mensagem', (
    tester,
  ) async {
    await _pump(tester, const Size(1400, 900));
    expect(find.text('PRs abertas'), findsOneWidget);
    expect(
      find.textContaining('atualizado em 08/12/2026 09:00'),
      findsOneWidget,
    );
    expect(find.textContaining('27/12/2026'), findsNothing);
    expect(find.text('COM IMPEDITIVO'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('conflito'), findsOneWidget);
    expect(find.text('motivo'), findsOneWidget);
    expect(find.text('Nenhuma PR aberta.'), findsOneWidget);
  });

  testWidgets('sem data no subtítulo, a barra usa a do arquivo', (tester) async {
    await _pump(
      tester,
      const Size(1400, 900),
      painel: Painel.fromJson({
        'kind': 'painel',
        'subtitle': 'Time A',
        'blocks': [
          {'message': 'Nada.'},
        ],
      }),
    );
    expect(
      find.textContaining('atualizado em 27/12/2026 14:05 · Time A'),
      findsOneWidget,
    );
    expect(find.textContaining('painel.json'), findsOneWidget);
    // O caminho só aparece ao passar o mouse.
    expect(find.textContaining('pasta/'), findsNothing);
    expect(find.byTooltip('pasta/painel.json'), findsOneWidget);
  });

  testWidgets('barra completa cabe em janela estreita', (tester) async {
    await _pump(
      tester,
      // A fonte de teste é quase duas vezes mais larga que a real.
      const Size(640, 600),
      painel: Painel(
        title: 'Um título de painel bem comprido para a janela',
        source: PainelSource.fromJson({
          'type': 'github-prs',
          'refreshMinutes': 2,
        }),
        blocks: const [PainelBlock(message: 'Nada.')],
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('blocos lado a lado em janela larga', (tester) async {
    await _pump(tester, const Size(1400, 900));
    final a = tester.getTopLeft(find.text('Bloco A'));
    final b = tester.getTopLeft(find.text('Bloco B'));
    expect(a.dy, b.dy);
    expect(a.dx, lessThan(b.dx));
  });

  testWidgets('janela estreita empilha sem overflow', (tester) async {
    await _pump(tester, const Size(500, 900));
    final a = tester.getTopLeft(find.text('Bloco A'));
    final b = tester.getTopLeft(find.text('Bloco B'));
    expect(b.dy, greaterThan(a.dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('clique abre o link certo; item sem link não reage', (
    tester,
  ) async {
    final opened = await _pump(tester, const Size(1400, 900));
    await tester.tap(find.text('Com link (#1)'));
    expect(opened.last.toString(), 'https://example.com/pr/1');
    await tester.tap(find.text('Card (#3)'));
    expect(opened.last.toString(), 'https://example.com/card/3');
    opened.clear();
    await tester.tap(find.text('• api #1 - OPEN'));
    expect(opened.single.toString(), 'https://example.com/pr/1');
    opened.clear();
    await tester.tap(find.text('Sem link (#2)'));
    expect(opened, isEmpty);
    // Detalhe sem link não tem ação própria: o clique cai no item (o card).
    await tester.tap(find.text('• branch feat/x'));
    expect(opened.single.toString(), 'https://example.com/card/3');
  });

  testWidgets('cursor de clique só nos elementos com link', (tester) async {
    await _pump(tester, const Size(1400, 900));
    final regions = tester.widgetList<MouseRegion>(
      find.descendant(
        of: find.byKey(const ValueKey('painel-blocks')),
        matching: find.byType(MouseRegion),
      ),
    );
    final clickable = regions
        .where((r) => r.cursor == SystemMouseCursors.click)
        .length;
    // item 1, card, detalhe com link.
    expect(clickable, 3);
  });

  testWidgets('rola quando o conteúdo é maior que a janela', (tester) async {
    final items = [
      for (var i = 0; i < 30; i++) {'title': 'Item $i'},
    ];
    await _pump(
      tester,
      const Size(800, 300),
      painel: Painel.fromJson({
        'kind': 'painel',
        'blocks': [
          {
            'sections': [
              {'items': items},
            ],
          },
        ],
      }),
    );
    final scrollable = find.descendant(
      of: find.byKey(const ValueKey('painel-scroll')),
      matching: find.byType(Scrollable),
    );
    ScrollPosition position() =>
        tester.state<ScrollableState>(scrollable).position;
    expect(position().maxScrollExtent, greaterThan(0));
    expect(position().pixels, 0);
    await tester.drag(
      find.byKey(const ValueKey('painel-scroll')),
      const Offset(0, -3000),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();
    expect(position().pixels, greaterThan(0));
  });

  testWidgets('lado a lado, cada bloco rola sozinho', (tester) async {
    Map<String, dynamic> block(String name) => {
      'title': name,
      'sections': [
        {
          'items': [
            for (var i = 0; i < 30; i++) {'title': '$name $i'},
          ],
        },
      ],
    };
    await _pump(
      tester,
      const Size(1200, 400),
      painel: Painel.fromJson({
        'kind': 'painel',
        'title': 'Painel',
        'blocks': [block('A'), block('B')],
      }),
    );
    expect(find.byKey(const ValueKey('painel-scroll')), findsNothing);
    ScrollPosition position(int i) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byKey(ValueKey('painel-block-scroll-$i')),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    expect(position(0).maxScrollExtent, greaterThan(0));
    expect(position(1).maxScrollExtent, greaterThan(0));

    await tester.drag(
      find.byKey(const ValueKey('painel-block-scroll-0')),
      const Offset(0, -500),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();
    expect(position(0).pixels, greaterThan(0));
    expect(position(1).pixels, 0);
    // O cabeçalho do painel e o título dos blocos continuam visíveis.
    expect(find.text('Painel').hitTestable(), findsOneWidget);
    expect(find.text('B').hitTestable(), findsOneWidget);
  });

  Painel comFonte(Map<String, dynamic> source) => Painel(
    title: 'PRs abertas',
    source: PainelSource.fromJson(source),
    blocks: [
      PainelBlock.fromJson({'message': 'Nenhuma PR aberta.'}, index: 0),
    ],
  );

  testWidgets('fonte válida mostra a periodicidade, sem ícone', (tester) async {
    await _pump(
      tester,
      const Size(1400, 900),
      painel: comFonte({'type': 'github-prs'}),
    );
    expect(find.text('a cada 15 min'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber), findsNothing);
  });

  testWidgets('abaixo do mínimo mostra 5, ícone e tooltip', (tester) async {
    await _pump(
      tester,
      const Size(1400, 900),
      painel: comFonte({'type': 'github-prs', 'refreshMinutes': 2}),
    );
    expect(find.text('a cada 5 min'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber), findsOneWidget);
    expect(
      find.byTooltip(
        'Recarregar (F5)\nO JSON pede 2 min; o mínimo é 5 min.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('painel estático não mostra a periodicidade', (tester) async {
    await _pump(tester, const Size(1400, 900));
    expect(find.textContaining('a cada'), findsNothing);
    expect(find.byTooltip('Recarregar (F5)'), findsOneWidget);
  });

  testWidgets('recarregar: ícone na borda da barra, periodicidade à esquerda', (
    tester,
  ) async {
    var cliques = 0;
    await _pump(
      tester,
      const Size(1400, 900),
      painel: comFonte({'type': 'github-prs'}),
      onReload: () => cliques++,
    );
    final icone = tester.getRect(find.byIcon(Icons.refresh));
    final texto = tester.getRect(find.text('a cada 15 min'));
    expect(texto.right, lessThan(icone.left));
    expect(tester.getRect(find.byType(IconButton)).right, 1400 - 16);
    await tester.tap(find.byIcon(Icons.refresh));
    expect(cliques, 1);
  });

  Painel kanban() => Painel.fromJson({
    'kind': 'painel',
    'title': 'Kanban',
    'layout': 'kanban',
    'blocks': [
      {
        'title': 'Errada',
        'level': 'error',
        'sections': [
          {
            'items': [
              for (var i = 0; i < 30; i++) {'title': 'E $i'},
            ],
          },
        ],
      },
      {'title': 'Vazia', 'message': 'Nada aqui.'},
      {
        'title': 'Demais',
        'sections': [
          {
            'title': 'Prontas',
            'items': [
              {'title': 'P', 'url': 'https://example.com/p'},
            ],
          },
          {
            'title': 'Aguardando',
            'items': [
              {'title': 'G'},
            ],
          },
        ],
      },
    ],
  });

  testWidgets('kanban: colunas iguais, contagem, vazia visível e seções', (
    tester,
  ) async {
    final opened = await _pump(
      tester,
      const Size(1240, 600),
      painel: kanban(),
    );
    final xs = [
      for (final t in ['Errada', 'Vazia', 'Demais'])
        tester.getTopLeft(find.text(t)),
    ];
    expect(xs[0].dy, xs[2].dy);
    expect(xs[1].dx - xs[0].dx, closeTo(xs[2].dx - xs[1].dx, 0.01));
    expect(find.text('30'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Nada aqui.'), findsOneWidget);
    expect(find.text('PRONTAS'), findsOneWidget);
    expect(find.text('AGUARDANDO'), findsOneWidget);
    await tester.tap(find.text('P'));
    expect(opened.single.toString(), 'https://example.com/p');
    // A coluna rola sozinha, com o título fixo.
    await tester.drag(
      find.byKey(const ValueKey('painel-block-scroll-0')),
      const Offset(0, -400),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();
    expect(tester.getTopLeft(find.text('Errada')), xs[0]);
    expect(find.text('E 0').hitTestable(), findsNothing);
    expect(find.text('P').hitTestable(), findsOneWidget);
  });

  testWidgets('nota vazia não ocupa espaço', (tester) async {
    await _pump(
      tester,
      const Size(800, 600),
      painel: Painel.fromJson({
        'kind': 'painel',
        'blocks': [
          {
            'sections': [
              {
                'items': [
                  {'title': 'X', 'note': ''},
                ],
              },
            ],
          },
        ],
      }),
    );
    expect(find.text(''), findsNothing);
  });

  testWidgets('kanban em janela estreita rola para o lado, sem overflow', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 600), painel: kanban());
    expect(tester.takeException(), isNull);
    expect(find.text('Demais').hitTestable(), findsNothing);
    await tester.drag(
      find.byKey(const ValueKey('kanban-scroll')),
      const Offset(-900, 0),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump();
    expect(find.text('Demais').hitTestable(), findsOneWidget);
  });
}
