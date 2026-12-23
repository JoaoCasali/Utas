import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'core/gh.dart';
import 'core/pasta_padrao.dart';
import 'services/single_instance.dart';
import 'services/utas_uri.dart';
import 'ui/app_colors.dart';
import 'ui/home_page.dart';

/// Uso:
///   utas                      → abre a tela inicial (escolher JSON)
///   utas apresentacao.json    → abre direto na apresentação
///   utas a.json b.json        → abre cada JSON em uma aba
///   utas utas:`caminho`       → endereço registrado no Windows (percent-encoding)
///
/// Com o Utas já aberto, `utas x.json` abre x.json numa aba da janela
/// existente em vez de abrir outra janela.
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final initialPaths =
      args.where((a) => !a.startsWith('-')).map(pathFromUtasArg).toList();

  // Antes do runApp: a janela só aparece depois do primeiro frame, então a
  // segunda instância sai sem nunca mostrar a sua.
  if (await SingleInstance.forwardToRunning(initialPaths)) exit(0);
  final instance = await SingleInstance.listen();
  await garantirPastaPadrao();

  runApp(UtasApp(
    initialPaths: initialPaths,
    openRequests: instance?.openRequests,
  ));
}

class UtasApp extends StatelessWidget {
  final List<String> initialPaths;

  /// Caminhos vindos de outras instâncias, que viram abas.
  final Stream<List<String>>? openRequests;

  /// Executor do GitHub CLI; os testes passam um falso.
  final GhRunner? gh;

  const UtasApp({
    super.key,
    this.initialPaths = const [],
    this.openRequests,
    this.gh,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Utas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.accent,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.accent,
          surface: AppColors.background,
          onSurface: AppColors.textPrimary,
        ),
        scaffoldBackgroundColor: AppColors.background,
        tooltipTheme: const TooltipThemeData(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.all(Radius.circular(6)),
            border: Border.fromBorderSide(BorderSide(color: AppColors.border)),
          ),
          textStyle: TextStyle(fontSize: 12, color: AppColors.textPrimary),
        ),
        textSelectionTheme: const TextSelectionThemeData(
          selectionColor: Color(0x4022c55e),
        ),
        useMaterial3: true,
      ),
      home: HomePage(
        initialPaths: initialPaths,
        openRequests: openRequests,
        gh: gh,
      ),
    );
  }
}
