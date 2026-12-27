# Plano: migração para o Material separado do Flutter

## Contexto

Spec: `specs/migracao-material-ui/pitch.md`.

O Flutter 3.50.4 depreciou `package:flutter/material.dart` em favor do pacote `material_ui`. Hoje o Utas silencia o aviso em 8 arquivos. O `markdown_widget`, que mostra as explicações, ainda usa a biblioteca antiga.

Esta entrega passa o app para o `material_ui` e troca o `markdown_widget` pelo `gpt_markdown`, que já usa a biblioteca nova. O visual fica igual ao de hoje, com três defeitos das explicações corrigidos: negrito no corpo das tabelas, bloco de código sem fonte de código e cópia de código sem quebras de linha.

## Branch

- Nome: `feat/migracao-material-ui`
- Base: `main`
- **Pré-requisito:** a `chore/flutter-3.50.4` já mesclada na `main`. O `material_ui` 1.14.0 exige Flutter 3.47 ou mais novo.

## Decisões de desenho (dentro do que o pitch fixa)

- **Sem `MaterialUiCompatibilityBridge`** e sem import do Material antigo em nenhum arquivo de `lib/` e `test/`.
- **Trocar o componente antes dos imports.** Com o `material_ui` e o `markdown_widget` juntos, a explicação falha com "No MaterialLocalizations found". O `gpt_markdown` entra na mesma entrega e os testes só precisam passar no fim da tarefa 3.
- **Widget próprio:** `ExplicacaoMarkdown`, em `lib/ui/explicacao_markdown.dart`, com o texto e a função que abre links por parâmetro. Assim ele é testado sozinho.
- **Valores visuais** (tamanhos, cores, espaços): os de **Detalhes Técnicos** do pitch, sem repetir aqui.

## Tarefas

### 1. Dependências e imports

- `pubspec.yaml`: entram `material_ui: ^1.14.0` e `gpt_markdown: ^1.4.2`; sai o `markdown_widget`.
- `dart fix --apply --code=migrate_design_widgets` nos 8 arquivos: `lib/main.dart`, `app_colors.dart`, `code_view.dart`, `home_page.dart` e `painel_view.dart` em `lib/ui/`, e `painel_fonte_test.dart`, `painel_view_test.dart` e `widget_test.dart` em `test/`.
- Remover os 8 `// ignore: deprecated_member_use` e reordenar os imports.

### 2. `ExplicacaoMarkdown`

- Estrutura: `SelectionArea` > `GptMarkdownTheme` > `GptMarkdown`, com `html: false`.
- **Links:** `onLinkTap` chama a função recebida; o padrão é `launchUrl` em `LaunchMode.externalApplication`.
- **Texto literal:** `inlineSourceTagBuilder`, `inlineLatexBuilder` e `blockLatexBuilder` devolvem o trecho como texto comum.
- **Títulos:** tamanhos no `GptMarkdownThemeData`; a linha embaixo, nos níveis 1 a 3, vem do `headingBuilder`.
- **Listas:** `unOrderedListBuilder` com marcador por nível, contado pelos itens acima na árvore.
- **Blocos de código:** `codeBuilder` com `CodeHighlighter.instance.highlightLines` e um único `Text.rich` com `\n` entre as linhas.
- **Código no texto, links, tabelas e citações:** `GptMarkdownStyleSheet`.

### 3. Ligar no app

- `lib/ui/home_page.dart`: `_ExplanationPanel` usa o `ExplicacaoMarkdown` no lugar do `MarkdownBlock`. Sai o `_markdownConfig`.

### 4. Testes

Em `test/explicacao_markdown_test.dart`, novo:

- `lista[0]`, `nota [1]`, `\(abc\)`, `\[a-z\]` (no meio e no começo da linha), `List<String>` e `$x + $y$` aparecem como o pitch define;
- tocar num link chama a função com o endereço;
- marcadores diferentes por nível de lista;
- na tabela, só o cabeçalho em negrito;
- bloco de código com fonte de código, sem nome da linguagem nem botão de copiar;
- selecionar e copiar um bloco de código mantém as quebras de linha;
- o menu do botão direito abre e copia.

Em `test/widget_test.dart`: abrir uma apresentação com título, lista, tabela e código não lança exceção.

## Verificação

- `flutter analyze` sem avisos e `flutter test` passando.
- Busca por `package:flutter/material.dart`, `markdown_widget`, `MaterialUiCompatibilityBridge` e `deprecated_member_use` em `lib/`, `test/` e `pubspec.yaml`: nenhum resultado.
- `flutter build windows --release`, e o app gerado abre.
- Manual, com a skill `levantar-ambiente`: `examples/demo.json`, `examples/painel.json` e um JSON temporário com todos os elementos do pitch. Comparar com a versão atual: cores, títulos, listas, tabelas, citações, abas, atalhos e recarregar.
- **Não verificável aqui:** o build do macOS só roda no CI, ao criar uma tag.
