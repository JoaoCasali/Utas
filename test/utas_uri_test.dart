import 'package:flutter_test/flutter_test.dart';
import 'package:utas/services/utas_uri.dart';

void main() {
  test('UTAS: maiúsculo', () {
    expect(pathFromUtasArg('UTAS:C%3A%5Ca%5Cb.json'), r'C:\a\b.json');
  });

  test('caminho com espaço e acento', () {
    final encoded = Uri.encodeComponent(r'C:\Users\João Silva\painel.json');
    expect(
      pathFromUtasArg('utas:$encoded'),
      r'C:\Users\João Silva\painel.json',
    );
  });

  test('utas:///C:/... e barra final', () {
    expect(pathFromUtasArg('utas:///C:/a%20b/x.json'), 'C:/a b/x.json');
    expect(pathFromUtasArg('utas://C%3A%5Cx.json/'), r'C:\x.json');
  });

  test('argumento comum passa intacto', () {
    expect(pathFromUtasArg(r'C:\a\utas:b.json'), r'C:\a\utas:b.json');
    expect(pathFromUtasArg('demo.json'), 'demo.json');
  });
}
