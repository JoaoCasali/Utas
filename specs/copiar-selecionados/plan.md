# Plano: Copiar PRs e cards selecionados

## Contexto

Spec: `specs/copiar-selecionados/pitch.md`.

Hoje, qualquer clique num item do painel abre o navegador, e passar várias PRs adiante exige abrir uma a uma, copiar o endereço e digitar o título. Com esta entrega, o clique seleciona, um botão próprio abre o link, e o topo copia todos os selecionados da aba, com título e link.

## Branch

- Nome: `feat/copiar-selecionados`
- Base: `main`

## Decisões de desenho (dentro do que o pitch fixa)

**Regras puras em `lib/core/selecao_painel.dart`** (novo, sem Flutter, como os vizinhos):
- `urlsDoPainel(Painel)`: conjunto das `url` dos itens, sem contar `details`.
- `textoSelecionados(Painel, Set<String>)`: percorre `blocks` → `sections` → `items`; uma linha `título - url` por `url`, com o título do primeiro item; linhas unidas por `\n`, sem quebra no fim.
- Quebras de linha dentro do título viram espaço. É acréscimo meu: um painel pronto pode ter título com `\n`, e o pitch pede uma linha por item.

**Estado em `_PresentationTab`:** `selected` (`Set<String>` de `url`), `copied` (bool) e `copiedTimer`. A contagem é o tamanho do conjunto, então links repetidos contam uma vez.

**Atalhos: desvio do pitch.** `Ctrl+C`, `Cmd+C` e `Esc` não entram no `CallbackShortcuts`. Ele consome a tecla sempre que ela casa, antes de o texto focado recebê-la, e quebraria a cópia de trechos nas mensagens e nas apresentações. Eles vão num `onKeyEvent` que devolve `ignored` quando não há o que fazer:

| Situação | `Ctrl+C` / `Cmd+C` | `Esc` |
| --- | --- | --- |
| Aba que não é painel, ou nada selecionado | ignora | ignora |
| Foco num texto (`EditableTextState`) com trecho selecionado | ignora, e o texto copia o trecho | limpa |
| Demais casos com itens selecionados | copia os itens | limpa |

**Foco.** O `Focus(autofocus: true)` de `HomePage` vira `FocusScope`. Lido no código do Flutter: clicar fora de um `SelectableText` devolve o foco ao escopo mais próximo, que hoje é o da rota, acima da `HomePage`. Por dedução, nesse estado nenhum atalho do app funciona, nem o `F5`. Com o escopo dentro da `HomePage`, o foco volta para ela. Um teste confirma.

**Topo estreito.** Com os botões, a soma pode passar da largura, porque o título reserva até metade da barra. Só quando há ações, o título fica limitado à metade do que sobra delas. Sem ações, a barra continua idêntica, inclusive nas apresentações.

## Tarefas

### 1. Regras da seleção

- Criar `lib/core/selecao_painel.dart`.
- Testes em `test/core/selecao_painel_test.dart`: ordem da tela, colunas e seções diferentes, `url` repetida com títulos diferentes, item sem link, `details` fora da cópia, título com quebra de linha, seleção vazia.

### 2. Item: seleção, destaque e botão de abrir (`lib/ui/painel_view.dart`)

- `PainelView` recebe `selected` e `onToggle(String url)`. Um objeto privado reúne `selected`, `onToggle` e `onOpen` e substitui o `onOpen` repassado por `_Kanban`, `_KanbanColumn`, `_BlockView` e `_SectionView`.
- `_ItemView`: o `_Link` externo chama `onToggle`; os dos `details` continuam abrindo.
- Destaque: borda `AppColors.accent` com a mesma espessura, para nada se mover, e fundo `accentFill` sobre `surface`. A barra de nível não muda. Incluir `Semantics(selected: ...)`.
- Botão: `IconGhostButton` com `Icons.open_in_new` e tooltip "Abrir no navegador", no alto da lateral direita, só com `url`. `IconGhostButton` ganha uma opção compacta (28 px, sem área de toque extra), para não aumentar a altura dos itens.
- Em `test/painel_view_test.dart`:
  - ajustar os três casos que o pitch cita (clique, cursor e kanban) e o `_pump`;
  - novos: selecionar e desmarcar, colunas diferentes, mesma `url` em dois itens, item sem link, botão de abrir, detalhe com e sem link; em blocos e em kanban.

### 3. Topo: copiar, limpar e "Copiado"

- `BarraTitulo` (`lib/ui/barra_titulo.dart`) ganha `actions`, entre `status` e o recarregar, e a regra de largura acima.
- `PainelView` recebe `onCopy`, `onClear` e `copied`; `_Header` monta:
  - com seleção: "Copiar (N)" com ícone, e `IconGhostButton` de limpar; tooltips com os atalhos;
  - sem seleção e com `copied`: "Copiado" com ícone de confirmação;
  - senão, nada.
- Testes: contagem, os três estados, e barra a 640 px com título longo, periodicidade e botões, sem overflow.

### 4. Estado por aba, cópia e atalhos (`lib/ui/home_page.dart`)

- `_toggle`: marca ou desmarca e encerra o "Copiado".
- `_copy`: `Clipboard.setData` com o texto. No sucesso, tira da seleção as `url` copiadas, liga `copied` e o desliga após 2 segundos. Na falha, não muda nada. Depois do `await`, conferir `mounted` e se a aba ainda existe.
- `_clear`: esvazia a seleção.
- `_load`: no sucesso, manter só as `url` de `urlsDoPainel` (se o arquivo virou apresentação, esvaziar); no `catch`, não mexer.
- `copiedTimer` cancelado em `_closeTab` e em `dispose`.
- `FocusScope` com `onKeyEvent`, conforme a tabela.
- Testes em `test/widget_test.dart`, com a área de transferência simulada como em `test/explicacao_markdown_test.dart`:
  - copiar pelo botão e pelos atalhos; "Copiado" aparece e some; falha da cópia mantém a seleção;
  - limpar pelo botão e pelo `Esc`; `Ctrl+C` sem seleção não escreve nada;
  - trocar de aba mantém a seleção, e a cópia leva só a da aba aberta;
  - `Ctrl+C` com trecho selecionado numa mensagem copia o trecho;
  - clicar numa mensagem, depois fora dela: `Ctrl+C` e `F5` funcionam (variante Windows).
- Testes em `test/painel_fonte_test.dart`: após atualizar, a PR que mudou de coluna segue selecionada, a que saiu deixa de contar, e uma falha mantém a seleção.

### 5. Documentação

- `README.md`: atalhos `Ctrl+C` e `Esc` (`Cmd+C` no macOS) na lista, e a frase da linha 138 trocada por seleção, botão de abrir e cópia.
- `schema/utas-painel.schema.json`: descrição da `url` do item (selecionável, com botão de abrir). A validação não muda.

## Fora do escopo

Modelos, fontes do GitHub, `utas-scan` e skills não mudam. Nenhuma dependência nova.

## Verificação

- **App:** `flutter analyze` e `flutter test`.
- **Manual** (skill `levantar-ambiente`) com `examples/painel.json`, `examples/kanban.json` e `examples/prs.json`:
  - selecionar em colunas diferentes, copiar e colar num editor;
  - abrir pelo botão e pela PR dentro de um card;
  - trocar de aba, recarregar e estreitar a janela com itens selecionados;
  - conferir o destaque num item de nível `ok`, que já tem a barra verde;
  - numa apresentação, copiar um trecho da explicação com `Ctrl+C`.
- **Só por teste automatizado:** falha da área de transferência e `Cmd+C`, porque a máquina é Windows.

## Andamento

Branch: `feat/copiar-selecionados`
Modo: autônomo
Ciclo: 1

- [x] Branch
- [x] Contextualização
- [x] Pre-flight
- [x] Regras do produto (sem lacunas)
- [x] Planejamento
- [x] Execução
- [x] Review
- [x] Documentação
- [x] Commit e push

### Subtarefas

- [x] 1. Regras puras da seleção: `urlsDoPainel` e `textoSelecionados`, com testes (tarefa 1) | atende: uma linha por item, com título e link, na ordem da tela; mesmo link sai uma vez na cópia | arquivos: `lib/core/selecao_painel.dart`, `test/core/selecao_painel_test.dart`
- [x] 2. Clique no item seleciona e destaca, em blocos e kanban; detalhe com link continua abrindo; ajustar os testes do clique (tarefa 2) | atende: clicar destaca sem abrir e clicar de novo desmarca; colunas diferentes; item sem link não faz nada; mesmo link destacado junto; funciona igual em PRs, cards e blocos prontos; PR dentro do card abre sem selecionar; linha sem link seleciona | arquivos: `lib/ui/painel_view.dart`, `test/painel_view_test.dart`
- [x] 3. Botão "Abrir no navegador" na lateral direita do item, com `IconGhostButton` compacto, e testes (tarefa 2) | atende: o botão abre o link e não muda a seleção; item sem link não mostra o botão | arquivos: `lib/ui/painel_view.dart`, `lib/ui/barra_titulo.dart`, `test/painel_view_test.dart`
- [x] 4. Topo com "Copiar (N)", limpar e "Copiado", e a regra de largura da barra, com testes (tarefa 3) | atende: "Copiar (3)" e limpar só com seleção; mesmo link conta como um; janela estreita sem cortar os botões | arquivos: `lib/ui/barra_titulo.dart`, `lib/ui/painel_view.dart`, `test/painel_view_test.dart`
- [x] 5. Estado por aba, cópia pelo botão, "Copiado" por 2 segundos e limpar, com testes (tarefa 4) | atende: trocar de aba mantém a seleção; a cópia não traz outra aba; depois de copiar nada fica selecionado e "Copiado" aparece; limpar desmarca sem copiar; falha da cópia mantém a seleção | arquivos: `lib/ui/home_page.dart`, `test/widget_test.dart`
- [x] 6. Seleção preservada na atualização, com testes (tarefa 4) | atende: item que mudou de coluna segue selecionado e o que saiu deixa de contar; falha na atualização mantém a seleção | arquivos: `lib/ui/home_page.dart`, `test/painel_fonte_test.dart`
- [x] 7. Atalhos `Ctrl+C`, `Cmd+C` e `Esc` por `onKeyEvent`, com `FocusScope`, conforme a tabela do plano, com testes (tarefa 4) | atende: `Ctrl+C` copia e, sem seleção, não altera o que já estava copiado; `Esc` desmarca tudo sem copiar | arquivos: `lib/ui/home_page.dart`, `test/widget_test.dart`
- [x] 8. README e descrição da `url` no schema (tarefa 5) | atende: o README explica a seleção, o botão de abrir e os dois atalhos | arquivos: `README.md`, `schema/utas-painel.schema.json`

### Observações

- Contextualização: plano conferido com o código atual, sem lacunas de regra.
- Pre-flight: App (Flutter) ok (analyze sem problemas, 191 testes passando); `flutter pub get` rodado (pubspec.yaml mais novo que o lock). Skills não rodadas: o plano não as altera.
- Review C1.1: sem problemas
