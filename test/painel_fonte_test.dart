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

  setUp(() => dir = Directory.systemTemp.createTempSync('utas_fonte'));
  tearDown(() => dir.deleteSync(recursive: true));

  String write(Map<String, dynamic> source, {String name = 'prs.json'}) {
    final f = File('${dir.path}${Platform.pathSeparator}$name')
      ..writeAsStringSync(
        jsonEncode({'kind': 'painel', 'source': source}),
      );
    return f.path;
  }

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

  Future<void> encerra(WidgetTester tester) async {
    // Desmonta a tela para cancelar os timers das abas.
    await tester.pumpWidget(const SizedBox());
  }

  FakeGh gh() => FakeGh(
    prs: [
      {'repo': 'org/api', 'number': 1, 'review': 'APPROVED'},
    ],
  );

  testWidgets('abrir o JSON com fonte mostra as PRs e a hora', (tester) async {
    final fake = gh();
    await tester.pumpWidget(
      UtasApp(initialPaths: [write({'type': 'github-prs'})], gh: fake),
    );
    await settle(tester);
    expect(find.text('Titulo 1 (#1)'), findsOneWidget);
    expect(find.text('PRONTAS PARA MERGE'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'\d\d/\d\d/\d{4} \d\d:\d\d')),
      findsOneWidget,
    );
    expect(find.text('a cada 15 min'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber), findsNothing);
    await encerra(tester);
  });

  testWidgets('refreshMinutes 2 mostra 5 com ícone e tooltip', (tester) async {
    await tester.pumpWidget(
      UtasApp(
        initialPaths: [write({'type': 'github-prs', 'refreshMinutes': 2})],
        gh: gh(),
      ),
    );
    await settle(tester);
    expect(find.text('a cada 5 min'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber), findsOneWidget);
    expect(
      find.byTooltip(
        'Recarregar (F5)\nO JSON pede 2 min; o mínimo é 5 min.',
      ),
      findsOneWidget,
    );
    await encerra(tester);
  });

  testWidgets('F5 busca de novo', (tester) async {
    final fake = gh();
    await tester.pumpWidget(
      UtasApp(initialPaths: [write({'type': 'github-prs'})], gh: fake),
    );
    await settle(tester);
    expect(fake.buscas, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await settle(tester);
    expect(fake.buscas, 2);
    await encerra(tester);
  });

  testWidgets('o timer busca no intervalo', (tester) async {
    final fake = gh();
    await tester.pumpWidget(
      UtasApp(
        initialPaths: [write({'type': 'github-prs', 'refreshMinutes': 7})],
        gh: fake,
      ),
    );
    await settle(tester);
    expect(fake.buscas, 1);
    await tester.pump(const Duration(minutes: 6));
    expect(fake.buscas, 1);
    await tester.pump(const Duration(minutes: 1));
    await settle(tester);
    expect(fake.buscas, 2);
    await encerra(tester);
  });

  testWidgets('falha na segunda busca mantém os dados e cita a hora', (
    tester,
  ) async {
    final fake = gh();
    await tester.pumpWidget(
      UtasApp(initialPaths: [write({'type': 'github-prs'})], gh: fake),
    );
    await settle(tester);
    fake.falhaGeral = const GhFalhou('rede fora');
    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await settle(tester);
    expect(find.text('Titulo 1 (#1)'), findsOneWidget);
    expect(
      find.textContaining(
        RegExp(r'Não consegui atualizar: rede fora\. Dados de \d\d:\d\d\.'),
      ),
      findsOneWidget,
    );
    await encerra(tester);
  });

  testWidgets('falha na primeira busca mostra a mensagem de ação', (
    tester,
  ) async {
    final fake = FakeGh(falhaGeral: const GhNaoInstalado());
    await tester.pumpWidget(
      UtasApp(initialPaths: [write({'type': 'github-prs'})], gh: fake),
    );
    await settle(tester);
    expect(find.textContaining('https://cli.github.com'), findsWidgets);
    await encerra(tester);
  });

  testWidgets('a atualização mantém na seleção o que continua no painel', (
    tester,
  ) async {
    Map<String, dynamic> pr(int number, String? review) => {
      'repo': 'org/api',
      'number': number,
      'review': review,
    };
    final fake = FakeGh(prs: [pr(1, 'APPROVED'), pr(2, 'APPROVED')]);
    await tester.pumpWidget(
      UtasApp(initialPaths: [write({'type': 'github-prs'})], gh: fake),
    );
    await settle(tester);
    await tester.tap(find.text('Titulo 1 (#1)'));
    await tester.tap(find.text('Titulo 2 (#2)'));
    await tester.pump();
    expect(find.text('Copiar (2)'), findsOneWidget);

    // A 1 muda de seção e a 2 sai do painel.
    fake.prs
      ..clear()
      ..add(pr(1, null));
    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await settle(tester);
    expect(find.text('PRONTAS PARA MERGE'), findsNothing);
    expect(find.text('Copiar (1)'), findsOneWidget);

    fake.falhaGeral = const GhFalhou('rede fora');
    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await settle(tester);
    expect(find.textContaining('Não consegui atualizar'), findsOneWidget);
    expect(find.text('Copiar (1)'), findsOneWidget);
    await encerra(tester);
  });

  testWidgets('fechar a aba cancela o timer', (tester) async {
    final fake = gh();
    await tester.pumpWidget(
      UtasApp(initialPaths: [write({'type': 'github-prs'})], gh: fake),
    );
    await settle(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(const Duration(minutes: 30));
    await settle(tester);
    expect(fake.buscas, 1);
    await encerra(tester);
  });
}
