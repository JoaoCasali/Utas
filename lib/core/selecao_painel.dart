/// Regras da seleção de itens de um painel. A identidade de um item é o link:
/// título e coluna podem mudar entre atualizações; o link, não.
library;

import '../models/painel.dart';

/// Link que identifica o item; `null` se ele não for selecionável.
String? linkDoItem(PainelItem item) {
  final url = item.url;
  return url == null || url.trim().isEmpty ? null : url;
}

Iterable<PainelItem> _itens(Painel painel) sync* {
  for (final block in painel.blocks) {
    for (final section in block.sections) {
      yield* section.items;
    }
  }
}

/// Links dos itens do painel, sem contar os dos detalhes.
Set<String> urlsDoPainel(Painel painel) => {
  for (final item in _itens(painel)) ?linkDoItem(item),
};

/// Texto a copiar: uma linha "título - link" por link selecionado, na ordem
/// da tela. Um link repetido sai uma vez, com o título do primeiro item.
String textoSelecionados(Painel painel, Set<String> selected) {
  final restantes = {...selected};
  return [
    for (final item in _itens(painel))
      if (linkDoItem(item) case final url? when restantes.remove(url))
        '${item.title.replaceAll(RegExp(r'[\r\n]+'), ' ')} - $url',
  ].join('\n');
}
