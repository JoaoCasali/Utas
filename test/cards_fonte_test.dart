import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:utas/core/gh.dart';
import 'package:utas/main.dart';

import 'core/fake_gh.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('utas_cards'));
  tearDown(() => dir.deleteSync(recursive: true));

  String write({String ready = 'Em revisão', int? refreshMinutes}) {
    final f = File('${dir.path}${Platform.pathSeparator}cards.json')
      ..writeAsStringSync(
        jsonEncode({
          'kind': 'painel',
          'source': {
            'type': 'github-cards',
            'owner': 'minha-org',
            'board': 1,
            'refreshMinutes': ?refreshMinutes,
            'watch': ['Em andamento'],
            'rules': {
              'ready': {'column': ready},
            },
          },
        }),
      );
    return f.path;
  }

  FakeGh gh() => FakeGh(
    itens: [fakeItem(1)],
    issues: {
      'minha-org/api#1': fakeIssue(linked: [fakeIssuePr(5)]),
    },
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (i > 0 && find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        return;
      }
    }
  }

  Future<void> abre(WidgetTester tester, String path, FakeGh fake) async {
    await tester.pumpWidget(UtasApp(initialPaths: [path], gh: fake));
    await settle(tester);
  }

  Future<void> recarrega(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await settle(tester);
  }

  /// Desmonta a tela para cancelar os timers das abas.
  Future<void> encerra(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  int buscas(FakeGh fake) =>
      fake.chamadas.where((c) => c.contains('item-list')).length;

  testWidgets('abrir o JSON mostra as três colunas', (tester) async {
    await abre(tester, write(), gh());
    expect(find.text('Coluna errada'), findsOneWidget);
    expect(find.text('Para conferir'), findsOneWidget);
    expect(find.text('Coluna certa'), findsOneWidget);
    expect(find.text('Card 1 (#1)'), findsOneWidget);
    expect(find.text('a cada 15 min'), findsOneWidget);
    await encerra(tester);
  });

  testWidgets('sem cards, mostra a mensagem', (tester) async {
    await abre(tester, write(), FakeGh());
    expect(find.text('Nenhum card seu nessas colunas.'), findsOneWidget);
    expect(find.text('Coluna errada'), findsNothing);
    await encerra(tester);
  });

  testWidgets('F5 e o timer leem o board de novo', (tester) async {
    final fake = gh();
    await abre(tester, write(refreshMinutes: 7), fake);
    fake.itens = [fakeItem(2)];
    await recarrega(tester);
    expect(find.text('Card 2 (#2)'), findsOneWidget);
    expect(find.text('Card 1 (#1)'), findsNothing);
    expect(buscas(fake), 2);
    await tester.pump(const Duration(minutes: 7));
    await settle(tester);
    expect(buscas(fake), 3);
    await encerra(tester);
  });

  testWidgets('falha na atualização mantém os dados com a hora', (
    tester,
  ) async {
    final fake = gh();
    await abre(tester, write(), fake);
    fake.falhaGeral = const GhFalhou('rede fora');
    await recarrega(tester);
    expect(find.text('Card 1 (#1)'), findsOneWidget);
    expect(
      find.textContaining(
        RegExp(r'Não consegui atualizar: rede fora\. Dados de \d\d:\d\d\.'),
      ),
      findsOneWidget,
    );
    await encerra(tester);
  });

  testWidgets('trocar a regra no arquivo e recarregar muda o resultado', (
    tester,
  ) async {
    await abre(tester, write(), gh());
    expect(find.textContaining('devia estar em Em revisão'), findsWidgets);
    write(ready: 'Em andamento');
    await recarrega(tester);
    expect(find.textContaining('devia estar em'), findsNothing);
    await encerra(tester);
  });

  testWidgets('coluna inexistente depois de uma carga boa tira os cards', (
    tester,
  ) async {
    await abre(tester, write(), gh());
    write(ready: 'Revisao');
    await recarrega(tester);
    expect(find.text('Card 1 (#1)'), findsNothing);
    expect(
      find.textContaining('Coluna inexistente no board: "Revisao"'),
      findsOneWidget,
    );
    await encerra(tester);
  });

  testWidgets('sem permissão, mostra o comando', (tester) async {
    await abre(
      tester,
      write(),
      FakeGh(falhaGeral: const GhSemPermissao('read:project')),
    );
    expect(
      find.textContaining('gh auth refresh -s read:project'),
      findsWidgets,
    );
    await encerra(tester);
  });
}
