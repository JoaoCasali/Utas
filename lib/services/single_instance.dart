import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Garante uma janela só do Utas por usuário: a primeira instância escuta numa
/// porta de loopback; as seguintes mandam para ela os JSONs que receberam
/// (que viram abas) e encerram antes de mostrar a janela.
///
/// Debug e Release usam portas diferentes, para o `flutter run` não entregar
/// os arquivos ao Utas de Release aberto no dia a dia.
class SingleInstance {
  static const int port = kDebugMode ? 47318 : 47317;
  static const _hello = 'utas-1';
  static const _maxMessage = 64 * 1024;
  static const _window = MethodChannel('utas/window');

  final ServerSocket _server;
  final _requests = StreamController<List<String>>.broadcast();

  SingleInstance._(this._server) {
    _server.listen(_handle);
  }

  /// Caminhos (absolutos) enviados por outras instâncias.
  Stream<List<String>> get openRequests => _requests.stream;

  /// Tenta entregar [paths] a uma instância já aberta. Retorna `true` se ela
  /// confirmou o recebimento; neste caso, este processo deve sair.
  static Future<bool> forwardToRunning(List<String> paths) async {
    final Socket socket;
    try {
      socket = await Socket.connect(InternetAddress.loopbackIPv4, port,
          timeout: const Duration(milliseconds: 300));
    } catch (_) {
      return false;
    }
    try {
      _allowForeground();
      final absolute = paths.map((x) => p.normalize(p.absolute(x))).toList();
      socket.write('${jsonEncode({'hello': _hello, 'paths': absolute})}\n');
      await socket.flush();
      final reply = await utf8.decoder
          .bind(socket)
          .transform(const LineSplitter())
          .first
          .timeout(const Duration(seconds: 2));
      return reply == 'ok';
    } catch (_) {
      return false;
    } finally {
      socket.destroy();
    }
  }

  /// Passa a escutar como instância principal. Retorna `null` se a porta já
  /// estiver em uso (por outro programa, ou numa corrida entre duas
  /// instâncias abrindo juntas); o app segue normalmente, só sem instância
  /// única.
  static Future<SingleInstance?> listen() async {
    try {
      final server =
          await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
      return SingleInstance._(server);
    } catch (_) {
      return null;
    }
  }

  void _handle(Socket socket) {
    final buffer = BytesBuilder(copy: false);
    late final StreamSubscription<Uint8List> sub;
    sub = socket.listen(
      (chunk) {
        buffer.add(chunk);
        if (buffer.length > _maxMessage) {
          sub.cancel();
          socket.destroy();
          return;
        }
        final bytes = buffer.toBytes();
        final newline = bytes.indexOf(10);
        if (newline < 0) return;
        sub.cancel();
        _answer(socket, bytes.sublist(0, newline));
      },
      onError: (_) => socket.destroy(),
      cancelOnError: true,
    );
  }

  Future<void> _answer(Socket socket, List<int> line) async {
    try {
      final msg = jsonDecode(utf8.decode(line));
      if (msg is! Map || msg['hello'] != _hello || msg['paths'] is! List) {
        socket.destroy();
        return;
      }
      final paths = (msg['paths'] as List).whereType<String>().toList();
      socket.write('ok\n');
      await socket.flush();
      _requests.add(paths);
      await focusWindow();
    } catch (_) {
      // Mensagem malformada: ignora.
    } finally {
      socket.destroy();
    }
  }

  /// Traz a janela para a frente (restaura se estiver minimizada).
  static Future<void> focusWindow() async {
    try {
      await _window.invokeMethod<void>('focus');
    } on MissingPluginException {
      // Plataforma sem o canal nativo (ex.: testes): ignora.
    }
  }

  /// No Windows, só o processo em primeiro plano pode trazer outra janela
  /// para a frente. Quem foi aberto pelo terminal tem essa permissão e a cede
  /// à instância principal.
  static void _allowForeground() {
    if (!Platform.isWindows) return;
    try {
      final allow = DynamicLibrary.open('user32.dll').lookupFunction<
          Int32 Function(Uint32), int Function(int)>(
        'AllowSetForegroundWindow',
      );
      allow(0xFFFFFFFF); // ASFW_ANY
    } catch (_) {}
  }
}
