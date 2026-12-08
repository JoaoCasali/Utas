/// Converte um argumento `utas:<caminho em percent-encoding>` (endereço
/// registrado no Windows) no caminho do arquivo. Qualquer outro argumento
/// passa intacto.
String pathFromUtasArg(String arg) {
  final match = RegExp(r'^utas:', caseSensitive: false).firstMatch(arg);
  if (match == null) return arg;
  var rest = arg.substring(match.end);
  if (rest.startsWith('//')) rest = rest.substring(2);
  while (rest.endsWith('/')) {
    rest = rest.substring(0, rest.length - 1);
  }
  // `utas:///C:/x` vira `/C:/x` depois de tirar `//`; o Windows não quer a
  // barra inicial antes da letra do disco.
  final decoded = Uri.decodeComponent(rest);
  return RegExp(r'^/[A-Za-z]:[\/]').hasMatch(decoded)
      ? decoded.substring(1)
      : decoded;
}
