# Handoff: migração para o Material separado do Flutter

## Estado na conclusão

Concluída. O Utas usa o `material_ui` em todas as telas, e as explicações são mostradas pelo `ExplicacaoMarkdown`, feito sobre o `gpt_markdown`. O `markdown_widget` e o Material antigo saíram, sem aviso silenciado.

- Review: duas rodadas, sem bugs confirmados pelo revisor. A tentativa de centralizar o cabeçalho das tabelas foi desfeita (veja abaixo).
- `flutter analyze` sem avisos e `flutter test` passando.
- `flutter build windows --release` gerado, e o app abre com `examples/demo.json`.
- O usuário conferiu o app em modo debug e aprovou o visual.

## Pendências

Nenhuma.

## A confirmar antes do merge

- **`[1]` com endereço definido no texto (`[1]: https://...`):** é mostrado como link, sem os colchetes. Sem endereço, aparece `[1]`. Outra opção: mostrar sempre `[1]`, sem link.

## Fluxo de ponta a ponta

1. O usuário abre um JSON. A tela inicial, a apresentação e o painel são os de antes, agora sobre o `material_ui`.
2. Em cada etapa da apresentação, o `_ExplanationPanel` entrega o texto ao `ExplicacaoMarkdown`, que o desenha com os estilos do Utas.
3. Trechos que o componente trataria como citação de IA ou fórmula voltam a ser texto comum.
4. Clicar num link abre o endereço no navegador. O texto pode ser selecionado e copiado, e o código mantém as quebras de linha.

## Verificação manual

Suba o app com a skill `levantar-ambiente`. Para comparar, abra os mesmos arquivos na versão da `main`.

1. **Telas:** abra sem JSON, com `examples/demo.json` e com `examples/painel.json`. Cores, textos e botões devem ser os de antes.
2. **Abas e atalhos:** com os dois JSONs abertos, troque de aba, feche com Ctrl+W, passe as etapas com ← e → e recarregue com F5.
3. **Explicações:** salve o JSON abaixo na raiz do repositório, como `teste-explicacao.json` (apague depois), e abra-o.

```json
{
  "title": "Teste das explicações",
  "root": ".",
  "steps": [
    {
      "title": "Todos os elementos",
      "file": "lib/main.dart",
      "startLine": 1,
      "endLine": 5,
      "text": "# Título 1\n\n## Título 2\n\n### Título 3\n\n#### Título 4\n\n**Negrito**, *itálico*, `código` e [link](https://flutter.dev).\n\n- item\n  - subitem\n    - terceiro nível\n\n1. um\n2. dois\n\n> Uma citação\n\n| Nome | Valor |\n| --- | --- |\n| a | `1` |\n| b | texto normal |\n\n```dart\nvoid main() {\n  print('oi');\n}\n```\n\nTexto: lista[0], nota [1], \\(abc\\), \\[a-z\\], List<String> e $x + $y$.\n\n\\[a-z\\] no começo da linha."
    }
  ]
}
```

O que deve aparecer:

- títulos em negrito, com linha embaixo nos níveis 1 a 3;
- negrito, itálico, link verde sublinhado, código verde e citação com barra cinza;
- marcadores diferentes nos três níveis de lista;
- na tabela, só o cabeçalho em negrito;
- bloco de código em fonte de código, no fundo cinza, sem nome da linguagem nem botão de copiar;
- `lista[0]`, `nota [1]`, `(abc)`, `[a-z]`, `List<String>` e `$x + $y$` como texto comum.

Depois, clique no link (abre o navegador), selecione o bloco de código, copie pelo botão direito e cole num editor: as três linhas devem vir separadas.

## Limitações conhecidas

- O cabeçalho das tabelas, antes sempre centralizado, segue o alinhamento da coluna. Para centralizar a coluna inteira, use `:---:` no JSON.
- O build do macOS só roda no CI, ao criar uma tag. Não foi verificado.
- Pequenas diferenças de espaçamento em relação ao componente antigo, aceitas no pitch.

## Decisões

- **2026-12-27 · implementar** — modo do fluxo → autônomo, trocado durante a contextualização (antes, interativo). (usuário)
- **2026-12-27 · planejamento** — aprovação das 6 subtarefas → Subtarefas aprovadas pelo fluxo: todas vêm do plano e cobrem toda a Definição de pronto. O componente novo é feito antes da troca dos imports, para cada passo ser testado sozinho. (fluxo)
- **2026-12-27 · execução** — listas numeradas: o padrão do `gpt_markdown` desenha o número em fonte muito fina → `orderedListBuilder` próprio, com a mesma coluna de 32 px de hoje. (fluxo)
- **2026-12-27 · execução** — `[1]` com endereço definido no texto (`[1]: https://...`) → o número continua sendo link, sem colchetes, como hoje; sem endereço, aparece como `[1]`. (fluxo, a confirmar)
- **2026-12-27 · execução** — cabeçalho de tabela era centralizado e o `GptMarkdownStyleSheet` não permite alinhar só o cabeçalho → fica alinhado pela coluna (à esquerda, por padrão); centralizar exigiria um `tableBuilder` próprio. (fluxo, a confirmar)
- **2026-12-27 · review** — rodada C1.1: o revisor não achou bugs; o cabeçalho de tabela alinhado à esquerda contraria "o visual não muda" do pitch → corrigir com `tableBuilder`. Substitui: 2026-12-27 · execução (cabeçalho de tabela). (fluxo)
- **2026-12-27 · execução** — o `tableBuilder` do `gpt_markdown` 1.4.2 só entrega o texto das células, sem negrito, código e links → a tabela passa a ser montada pelo app, com um `MarkdownBlockSyntax` próprio (`blockComponents`) e cada célula renderizada como Markdown; cabeçalho sem o `|` inicial ganha um antes da leitura; como no componente antigo, tabela larga quebra o texto em vez de rolar na horizontal. Substitui: 2026-12-27 · review (uso do `tableBuilder`). (fluxo)
- **2026-12-27 · review** — o `tableBuilder` do `gpt_markdown` 1.4.2 só entrega texto puro, e centralizar o cabeçalho sem perder negrito, código e links exigiu um leitor de tabelas próprio, com caractere invisível na cópia → desfazer e voltar ao `GptMarkdownStyleSheet`, como manda o plano; o cabeçalho segue o alinhamento da coluna (`:---:` centraliza). Substitui: 2026-12-27 · review (rodada C1.1). (fluxo, a confirmar)
- **2026-12-27 · review** — rodada C1.2 → sem problemas; nenhum bug aceito nem descartado. (fluxo)
- **2026-12-27 · verificação manual** — conferência do app em debug com o JSON de teste, a demo e o painel → visual aprovado, com o cabeçalho das tabelas pelo alinhamento da coluna. Confirma: 2026-12-27 · review (cabeçalho das tabelas pelo `GptMarkdownStyleSheet`). (usuário)
