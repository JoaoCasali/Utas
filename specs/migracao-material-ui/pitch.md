# Pitch: migração para o Material separado do Flutter

## 🧠 Problema

O Flutter tirou de dentro dele a biblioteca visual que o Utas usa em todas as telas. A versão antiga ainda funciona, mas está marcada para sair. Hoje o projeto só silencia o aviso, o que tem prazo de validade: quando a versão antiga for removida, o Utas deixa de compilar e a atualização do Flutter fica travada.

O componente que mostra as explicações em Markdown piora a situação. Ele está sem versão nova desde abril de 2025 e ainda depende da biblioteca antiga. Se só o Utas mudar, as explicações das apresentações quebram.

## 💡 Solução Proposta

Passar o Utas inteiro para a biblioteca visual nova e trocar o componente de Markdown por um que já a usa. Assim nada no app depende da versão antiga, e as próximas atualizações do Flutter ficam livres.

Para quem usa, o app continua com a mesma cara e os mesmos textos. Só mudam três defeitos das explicações, que saem corrigidos: tabelas todas em negrito, blocos de código sem fonte de código e código copiado com as linhas grudadas.

---

## 🧩 Principais Elementos

### 💼 App na biblioteca visual nova

Todas as telas (inicial, apresentação e painel) passam a usar a biblioteca nova, sem mudança de aparência nem de comportamento.

**Definição de pronto:**

- [ ] A tela inicial, uma apresentação e um painel abrem com as mesmas cores, textos e botões de hoje.
- [ ] Abas, atalhos e recarregar funcionam como hoje.
- [ ] A verificação do projeto termina sem avisos, e nenhum aviso da biblioteca antiga está silenciado.
- [ ] O app para Windows é gerado e abre.

### 💼 Explicações no componente novo

O texto de cada etapa da apresentação é mostrado pelo componente novo, com o visual de hoje e os três defeitos corrigidos.

**Definição de pronto:**

- [ ] Títulos aparecem em negrito, no tamanho de hoje e com a linha embaixo.
- [ ] Negrito, itálico, links, código no meio do texto, listas e citações têm as cores e o estilo de hoje.
- [ ] Subitens de lista têm marcador diferente do item principal, como hoje.
- [ ] Nas tabelas, só o cabeçalho sai em negrito.
- [ ] Blocos de código usam fonte de código, no fundo cinza de hoje, sem nome da linguagem e sem botão de copiar.
- [ ] Clicar num link abre o endereço no navegador.
- [ ] Dá para selecionar o texto da explicação, e o menu do botão direito abre e copia.
- [ ] Um bloco de código copiado mantém as quebras de linha.

### 💼 Texto das explicações sem mudança de sentido

O componente novo foi feito para respostas de IA e interpreta alguns trechos como citação ou fórmula matemática. No Utas, eles aparecem como texto comum.

**Definição de pronto:**

- [ ] `lista[0]` e `nota [1]`, escritos fora de crases, aparecem com os colchetes, sem bolinha de citação.
- [ ] `\(abc\)` aparece como "(abc)" e `\[a-z\]` como "[a-z]", no meio ou no começo da linha, sem virar fórmula.
- [ ] `List<String>` e `$x + $y$` aparecem como foram escritos.
- [ ] Esses casos têm testes automáticos.

---

## 🕳️ Tocas de Coelho

**P: Como lidar com o componente de Markdown, que ainda usa a biblioteca antiga?**
R: Trocar o componente. A ponte oficial de compatibilidade funciona, mas é temporária e já nasce marcada para remoção.

**P: Qual componente usar?**
R: O `gpt_markdown`, que já usa a biblioteca nova. O `flutter_markdown_plus` é mais usado, mas ainda depende da antiga e exigiria a ponte.

**P: E as citações e fórmulas que ele cria sozinho?**
R: As duas são neutralizadas e aparecem como texto comum. Fórmulas não viram recurso do Utas.

**P: O visual pode mudar?**
R: Não. Fica igual a hoje, sem o nome da linguagem e o botão de copiar que o componente novo oferece. Diferenças pequenas de espaçamento são aceitas.

**P: "Igual a hoje" inclui os defeitos atuais?**
R: Não. O corpo das tabelas passa a peso normal, e os blocos de código passam a usar fonte de código.

**P: Ao copiar um bloco de código, as linhas saem grudadas. Corrigir junto?**
R: Sim, dentro do bloco de código. Entre parágrafos, a cópia continua como hoje.

## 🔧 Detalhes Técnicos

**Pré-requisito:** Flutter 3.50.4, já na `main`. O `material_ui` 1.14.0 exige Flutter 3.47 ou mais novo.

**Dependências**

- Entraram `material_ui: ^1.14.0` e `gpt_markdown: ^1.4.2`. Saiu o `markdown_widget`.
- Os 8 arquivos que usavam o Material antigo importam `package:material_ui/material_ui.dart`, sem `// ignore: deprecated_member_use`.
- A `MaterialUiCompatibilityBridge` não é usada: sem o `markdown_widget`, nada precisa dela.

**Validado em cópia descartável (Flutter 3.50.4, 23/12/2026)**

- Com tudo o que está descrito aqui, `flutter analyze lib` ficou limpo, os testes do projeto passaram e o build de Windows foi gerado. A imagem da tela ficou igual à de hoje, fora os defeitos corrigidos e pequenos espaçamentos.
- Link, seleção, Ctrl+C e menu do botão direito passaram em teste de widget.
- Com `material_ui` e `markdown_widget`, sem ponte, a explicação falha com "No MaterialLocalizations found".

**Componente novo**

`ExplicacaoMarkdown`, em `lib/ui/explicacao_markdown.dart`, usado por `_ExplanationPanel` no lugar do `MarkdownBlock` e testado sozinho. Dentro dele: `SelectionArea` > `GptMarkdownTheme` > `GptMarkdown`.

- **Texto:** `fontSize: 15`, `height: 1.6`, `html: false`. `useDollarSignsForLatex` fica no padrão (`false`).
- **Links:** `onLinkTap` chama o parâmetro `onOpenLink`, cujo padrão é `launchUrl` em `LaunchMode.externalApplication`. O `gpt_markdown` não abre links sozinho.
- **Citações:** `inlineSourceTagBuilder` devolve `[${d.id}]` com `d.style`. Se o texto define o endereço (`[1]: https://...`), o número é um link, sem colchetes.
- **Fórmulas:** `inlineLatexBuilder` recebe `\(...\)` e devolve `(${d.source})`; `blockLatexBuilder` recebe `\[...\]`, mesmo no meio da linha, e devolve `[${d.source}]`. O `source` vem sem os delimitadores.
- **Títulos:** os tamanhos vão em `GptMarkdownThemeData` (`h1` a `h6`: 32, 24, 20, 16, 16, 16; altura de linha 40, 30, 25, 20, 20, 20), em negrito e branco. A linha vem de um `headingBuilder` com `Divider` nos níveis 1 a 3 (espaço acima: 4.8, 3.6, 2.4), porque o `showDivider` do pacote só vale para o nível 1.
- **Listas:** `unOrderedListBuilder` com marcador próprio de 6 px numa coluna de 32 px: cheio no 1º nível, vazado no 2º, quadrado do 3º em diante. O builder não recebe o nível; ele é contado pelos itens acima na árvore. As numeradas têm `orderedListBuilder` próprio, com a mesma coluna, porque o do pacote usa fonte muito fina.
- **Linha horizontal (`---`):** branca, de 2 px.
- **Blocos de código:** `codeBuilder` próprio, que reaproveita `CodeHighlighter.highlightLines` com `a11YDarkTheme` (do `re_highlight`, sem o `root`), as mesmas cores de hoje. O `filePath` é `x.<linguagem>`; sem linguagem, `dart`. Fundo `0xff555555`, raio 8, padding 16, Consolas com fallback Menlo e SF Mono, para o macOS. O código é um único `Text.rich` com `\n` entre as linhas: com um widget por linha, a cópia perderia as quebras.
- **Estilos em `GptMarkdownStyleSheet`:**
  - `inlineCode`: Consolas com os mesmos fallbacks, `fontSizeFactor: 0.9`, `AppColors.accent` sobre `AppColors.surface`, `borderWidth: 0`.
  - `link`: `AppColors.accent`, sublinhado.
  - `table`: borda `AppColors.border`, cabeçalho em `AppColors.surface` com peso 600 e alinhado pela coluna (antes era sempre centralizado; o pacote não permite alinhar só o cabeçalho). `TableOverflow.wrap`: tabela larga quebra o texto nas células, como antes.
  - `blockQuote`: barra de 4 px e texto em `0xffd0d7de`.

**A verificar**

- O build de macOS só roda no CI, ao criar uma tag.

### Arquivos Relevantes

| Arquivo | Contexto |
| ------- | -------- |
| `pubspec.yaml` | Dependências que entram e saem |
| `lib/main.dart` | `MaterialApp` e tema do app |
| `lib/ui/home_page.dart` | `_ExplanationPanel` usa o `ExplicacaoMarkdown` |
| `lib/ui/explicacao_markdown.dart` | `ExplicacaoMarkdown`: as explicações em Markdown |
| `test/explicacao_markdown_test.dart` | Testes do `ExplicacaoMarkdown` |
| `lib/services/code_highlighter.dart` | Realce de sintaxe reaproveitado nos blocos de código |
| `lib/ui/app_colors.dart` | Cores usadas nos estilos; importa o Material |
| `lib/ui/code_view.dart` | Importa o Material e usa `SelectionArea` |
| `lib/ui/painel_view.dart` | Importa o Material; `_launchInBrowser` já abre links no navegador |
| `test/widget_test.dart` | Abre uma apresentação de verdade; pega a quebra do Markdown |
| `test/painel_view_test.dart` | Importa o Material |
| `test/painel_fonte_test.dart` | Importa o Material |
| `examples/demo.json` | Apresentação para a conferência visual |
