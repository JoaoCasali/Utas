import 'dart:math' as math;

/// Roda [tarefa] para cada item, até [teto] de cada vez, e devolve os
/// resultados na ordem dos itens. Uma exceção para a fila e sobe.
Future<List<R>> emFila<T, R>(
  List<T> itens,
  int teto,
  Future<R> Function(T item) tarefa,
) async {
  final resultados = List<R?>.filled(itens.length, null);
  var proximo = 0;

  Future<void> operario() async {
    while (proximo < itens.length) {
      final i = proximo++;
      try {
        resultados[i] = await tarefa(itens[i]);
      } catch (_) {
        proximo = itens.length;
        rethrow;
      }
    }
  }

  await Future.wait([
    for (var w = 0; w < math.min(teto, itens.length); w++) operario(),
  ]);
  return resultados.cast<R>();
}
