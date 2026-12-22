import 'dart:convert';
import 'dart:io';

import 'package:utas/core/utas_scan.dart';

/// Comando de terminal do Utas: consulta as PRs sem abrir a janela.
Future<void> main(List<String> args) async {
  // Títulos de PR têm acento; sem isso o Windows usa a página de código local.
  stdout.encoding = utf8;
  stderr.encoding = utf8;
  final code = await runUtasScan(args, out: stdout, err: stderr);
  await stdout.flush();
  await stderr.flush();
  exit(code);
}
