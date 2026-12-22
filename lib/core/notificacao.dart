import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

const _titulo = 'Utas';

/// Endereço `utas:` com o caminho absoluto em percent-encoding.
String utasUrl(String path) => 'utas:${Uri.encodeComponent(p.absolute(path))}';

/// XML do toast do Windows. O clique só abre o Utas se o protocolo `utas:`
/// estiver [registrado] (o instalador faz isso).
String toastXml(String message, {String? path, bool registrado = false}) {
  const attr = HtmlEscape(HtmlEscapeMode.attribute);
  const element = HtmlEscape(HtmlEscapeMode.element);
  final launch = path != null && registrado
      ? ' activationType="protocol" launch="${attr.convert(utasUrl(path))}"'
      : '';
  return '<toast$launch><visual><binding template="ToastGeneric">'
      '<text>$_titulo</text><text>${element.convert(message)}</text>'
      '</binding></visual></toast>';
}

String _shellQuote(String s) {
  if (s.isEmpty) return "''";
  if (RegExp(r'^[\w@%+=:,./-]+$').hasMatch(s)) return s;
  return "'${s.replaceAll("'", "'\"'\"'")}'";
}

/// Argumentos do `terminal-notifier` (macOS). O clique só abre o Utas se
/// [utasExe] foi encontrado.
List<String> macNotifierArgs(String message, {String? path, String? utasExe}) =>
    [
      '/opt/homebrew/bin/terminal-notifier',
      '-title',
      _titulo,
      '-message',
      message,
      '-group',
      'utas',
      if (path != null && utasExe != null) ...[
        '-execute',
        '${_shellQuote(utasExe)} ${_shellQuote(p.absolute(path))}',
      ],
    ];

/// `UTAS_EXE` (se o arquivo existir), o `utas` do PATH ou o app ao lado deste
/// executável. `null` se não achar.
String? encontrarUtas({
  Map<String, String>? env,
  String? exe,
  bool? isWindows,
}) {
  final e = env ?? Platform.environment;
  final windows = isWindows ?? Platform.isWindows;
  final fromEnv = e['UTAS_EXE'];
  if (fromEnv != null && File(fromEnv).existsSync()) return fromEnv;
  final nomes = windows ? ['utas.exe'] : ['utas', 'Utas'];
  final dirs = [
    ...?e['PATH']?.split(windows ? ';' : ':'),
    p.dirname(exe ?? Platform.resolvedExecutable),
  ];
  for (final dir in dirs) {
    if (dir.isEmpty) continue;
    for (final nome in nomes) {
      final f = p.join(dir, nome);
      if (File(f).existsSync()) return f;
    }
  }
  return null;
}

/// O instalador registra o protocolo `utas:` em HKCU.
Future<bool> protocoloRegistrado() async {
  if (!Platform.isWindows) return false;
  try {
    final r = await Process.run('reg', [
      'query',
      r'HKCU\Software\Classes\utas',
    ]);
    return r.exitCode == 0;
  } catch (_) {
    return false;
  }
}

/// Notificação do sistema: `terminal-notifier` no macOS, toast pelo
/// PowerShell no Windows. Nunca lança exceção.
Future<void> notificar(String message, {String? path}) async {
  try {
    if (Platform.isMacOS) {
      final args = macNotifierArgs(
        message,
        path: path,
        utasExe: encontrarUtas(),
      );
      await Process.run(args.first, args.sublist(1));
    } else if (Platform.isWindows) {
      final xml = toastXml(
        message,
        path: path,
        registrado: await protocoloRegistrado(),
      );
      const ps =
          '[Windows.UI.Notifications.ToastNotificationManager,Windows.UI.Notifications,ContentType=WindowsRuntime]>\$null;'
          '[Windows.Data.Xml.Dom.XmlDocument,Windows.Data.Xml.Dom.XmlDocument,ContentType=WindowsRuntime]>\$null;'
          '\$x=New-Object Windows.Data.Xml.Dom.XmlDocument;\$x.LoadXml(\$env:UTAS_TOAST);'
          r"$app='{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe';"
          '[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier(\$app)'
          '.Show([Windows.UI.Notifications.ToastNotification]::new(\$x))';
      await Process.run(
        'powershell',
        ['-NoProfile', '-NonInteractive', '-Command', ps],
        environment: {'UTAS_TOAST': xml},
      );
    }
  } catch (_) {
    // A notificação nunca derruba o aviso.
  }
}
