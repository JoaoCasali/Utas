import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:utas/models/painel.dart';
import 'package:utas/ui/app_colors.dart';
import 'package:utas/ui/barra_titulo.dart';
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
  Set<String>? selected,
  bool copied = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final opened = <Uri>[];
  final marcados = selected ?? <String>{};
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => PainelView(
            painel: painel ?? _painel(),
            jsonPath: 'pasta/painel.json',
            updatedAt: DateTime(2026, 12, 27, 14, 5),
            onOpenLink: opened.add,
            onReload: onReload ?? () {},
            selected: marcados,
            copied: copied,
            onCopy: () {},
            onClear: () => setState(marcados.clear),
            onToggle: (url) => setState(() {
              if (!marcados.remove(url)) marcados.add(url);
            }),
          ),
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

  testWidgets('topo: copiar e limpar só com seleção', (tester) async {
    await _pump(tester, const Size(1400, 900));
    expect(find.textContaining('Copiar ('), findsNothing);
    expect(find.byTooltip('Limpar seleção (Esc)'), findsNothing);
    expect(find.text('Copiado'), findsNothing);

    await tester.tap(find.text('Com link (#1)'));
    await tester.tap(find.text('Card (#3)'));
    await tester.pump();
    expect(find.text('Copiar (2)'), findsOneWidget);
    await tester.tap(find.byTooltip('Limpar seleção (Esc)'));
    await tester.pump();
    expect(find.textContaining('Copiar ('), findsNothing);
    expect(find.byTooltip('Limpar seleção (Esc)'), findsNothing);
  });

  testWidgets('topo: "Copiado" no lugar dos botões', (tester) async {
    await _pump(tester, const Size(1400, 900), copied: true);
    expect(find.text('Copiado'), findsOneWidget);
    expect(find.textContaining('Copiar ('), findsNothing);
  });

  testWidgets('barra com os botões cabe em janela estreita', (tester) async {
    await _pump(
      tester,
      const Size(640, 600),
      selected: {'a', 'b', 'c'},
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
    expect(find.text('Copiar (3)').hitTestable(), findsOneWidget);
    expect(
      find.byTooltip('Limpar seleção (Esc)').hitTestable(),
      findsOneWidget,
    );
    expect(tester.getRect(find.byIcon(Icons.refresh)).right, lessThan(640));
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

  /// Caixa do item que mostra [title].
  BoxDecoration caixa(WidgetTester tester, String title) =>
      tester
              .widget<Container>(
                find
                    .ancestor(
                      of: find.text(title),
                      matching: find.byType(Container),
                    )
                    .first,
              )
              .decoration!
          as BoxDecoration;

  bool destacado(WidgetTester tester, String title) =>
      (caixa(tester, title).border! as Border).top.color == AppColors.accent;

  Finder botaoAbrir(String title) => find.descendant(
    of: find
        .ancestor(of: find.text(title), matching: find.byType(Container))
        .first,
    matching: find.byTooltip('Abrir no navegador'),
  );

  testWidgets('clique seleciona e desmarca, sem abrir o navegador', (
    tester,
  ) async {
    final selected = <String>{};
    final opened = await _pump(
      tester,
      const Size(1400, 900),
      selected: selected,
    );
    final fundo = caixa(tester, 'Com link (#1)').color;
    final antes = tester.getRect(find.text('Com link (#1)'));
    await tester.tap(find.text('Com link (#1)'));
    await tester.pump();
    expect(selected, {'https://example.com/pr/1'});
    expect(destacado(tester, 'Com link (#1)'), isTrue);
    expect(caixa(tester, 'Com link (#1)').color, isNot(fundo));
    expect(tester.getRect(find.text('Com link (#1)')), antes);

    // Outra coluna, ao mesmo tempo.
    await tester.tap(find.text('Card (#3)'));
    await tester.pump();
    expect(destacado(tester, 'Card (#3)'), isTrue);
    expect(selected, hasLength(2));

    await tester.tap(find.text('Com link (#1)'));
    await tester.pump();
    expect(destacado(tester, 'Com link (#1)'), isFalse);
    expect(selected, {'https://example.com/card/3'});

    await tester.tap(find.text('Sem link (#2)'));
    await tester.pump();
    expect(selected, hasLength(1));
    expect(destacado(tester, 'Sem link (#2)'), isFalse);
    expect(opened, isEmpty);
  });

  testWidgets('PR dentro do card abre; linha sem link seleciona o card', (
    tester,
  ) async {
    final selected = <String>{};
    final opened = await _pump(
      tester,
      const Size(1400, 900),
      selected: selected,
    );
    await tester.tap(find.text('• api #1 - OPEN'));
    expect(opened.single.toString(), 'https://example.com/pr/1');
    expect(selected, isEmpty);
    opened.clear();
    await tester.tap(find.text('• branch feat/x'));
    expect(opened, isEmpty);
    expect(selected, {'https://example.com/card/3'});
  });

  testWidgets('itens com o mesmo link são destacados juntos', (tester) async {
    final selected = <String>{};
    await _pump(
      tester,
      const Size(1400, 900),
      selected: selected,
      painel: Painel.fromJson({
        'kind': 'painel',
        'blocks': [
          {
            'sections': [
              {
                'items': [
                  {'title': 'A', 'url': 'https://example.com/x'},
                  {'title': 'B', 'url': 'https://example.com/x'},
                ],
              },
            ],
          },
        ],
      }),
    );
    await tester.tap(find.text('A'));
    await tester.pump();
    expect(destacado(tester, 'A'), isTrue);
    expect(destacado(tester, 'B'), isTrue);
    expect(selected, hasLength(1));
  });

  testWidgets('botão abre o link sem mudar a seleção; sem link, não há', (
    tester,
  ) async {
    final selected = <String>{};
    final opened = await _pump(
      tester,
      const Size(1400, 900),
      selected: selected,
    );
    expect(find.byTooltip('Abrir no navegador'), findsNWidgets(2));
    expect(botaoAbrir('Sem link (#2)'), findsNothing);
    await tester.tap(botaoAbrir('Com link (#1)'));
    await tester.pump();
    expect(opened.single.toString(), 'https://example.com/pr/1');
    expect(selected, isEmpty);
    // Na lateral direita do item, no alto.
    final botao = tester.getRect(botaoAbrir('Card (#3)'));
    final titulo = tester.getRect(find.text('Card (#3)'));
    expect(botao.left, greaterThan(titulo.right));
    expect(botao.size, const Size(28, 28));
    expect(botao.top - titulo.top, lessThan(10));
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

  testWidgets('recarregar: ícone e periodicidade num botão só, na borda da barra', (
    tester,
  ) async {
    var cliques = 0;
    await _pump(
      tester,
      const Size(1400, 900),
      painel: comFonte({'type': 'github-prs'}),
      selected: {'a'},
      onReload: () => cliques++,
    );
    final icone = tester.getRect(find.byIcon(Icons.refresh));
    final texto = tester.getRect(find.text('a cada 15 min'));
    final botao = tester.getRect(
      find.ancestor(
        of: find.text('a cada 15 min'),
        matching: find.byType(BotaoBarra),
      ),
    );
    final limpar = tester.getRect(find.byTooltip('Limpar seleção (Esc)'));
    expect(icone.right, lessThan(texto.left));
    expect(limpar.right, lessThanOrEqualTo(botao.left));
    expect(botao.right, 1400 - 16);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.tap(find.text('a cada 15 min'));
    expect(cliques, 2);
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
    final selected = <String>{};
    final opened = await _pump(
      tester,
      const Size(1240, 600),
      painel: kanban(),
      selected: selected,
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
    await tester.pump();
    expect(selected, {'https://example.com/p'});
    expect(destacado(tester, 'P'), isTrue);
    expect(opened, isEmpty);
    await tester.tap(botaoAbrir('P'));
    expect(opened.single.toString(), 'https://example.com/p');
    expect(selected, hasLength(1));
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
