import 'dart:io';

import 'package:path/path.dart' as p;

/// Pasta padrão dos JSONs de painel.
///
/// Windows e Linux: `paineis` ao lado do executável. macOS:
/// `~/Library/Application Support/Utas/paineis`, que sobrevive à troca do app.
String pastaPadrao({String? exe, String? home, bool? isMac}) {
  if (isMac ?? Platform.isMacOS) {
    final h = home ?? Platform.environment['HOME'] ?? '';
    return p.join(h, 'Library', 'Application Support', 'Utas', 'paineis');
  }
  return p.join(p.dirname(exe ?? Platform.resolvedExecutable), 'paineis');
}

/// Cria a pasta padrão, se faltar, e devolve o caminho. Se não der para criar
/// (por exemplo, sem permissão), devolve o caminho mesmo assim.
Future<String> garantirPastaPadrao({String? pasta}) async {
  final path = pasta ?? pastaPadrao();
  try {
    await Directory(path).create(recursive: true);
  } on FileSystemException {
    // O chamador ainda pode usar o caminho; só não há pasta para abrir.
  }
  return path;
}
