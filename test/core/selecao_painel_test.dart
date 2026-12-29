import 'package:flutter_test/flutter_test.dart';
import 'package:utas/core/selecao_painel.dart';
import 'package:utas/models/painel.dart';

Map<String, dynamic> _secao(List<Map<String, dynamic>> items) => {
  'items': items,
};

Painel _painel() => Painel.fromJson({
  'kind': 'painel',
  'blocks': [
    {
      'sections': [
        _secao([
          {'title': 'Um', 'url': 'u1'},
          {'title': 'Sem link'},
          {'title': 'Link vazio', 'url': ''},
        ]),
        _secao([
          {
            'title': 'Card',
            'url': 'u2',
            'details': [
              {'text': 'api #9', 'url': 'u9'},
            ],
          },
        ]),
      ],
    },
    {'message': 'Nada.'},
    {
      'sections': [
        _secao([
          {'title': 'Um de novo', 'url': 'u1'},
          {'title': 'Três\r\nem duas linhas', 'url': 'u3'},
        ]),
      ],
    },
  ],
});

void main() {
  test('os links são os dos itens, sem os dos detalhes', () {
    expect(urlsDoPainel(_painel()), {'u1', 'u2', 'u3'});
  });

  test('a cópia segue a ordem da tela, com uma linha por link', () {
    expect(
      textoSelecionados(_painel(), {'u3', 'u2', 'u1'}),
      'Um - u1\nCard - u2\nTrês em duas linhas - u3',
    );
  });

  test('só os selecionados entram', () {
    expect(textoSelecionados(_painel(), {'u2', 'u9'}), 'Card - u2');
    expect(textoSelecionados(_painel(), {}), '');
  });
}
