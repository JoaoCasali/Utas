# Pitch: Copiar PRs e cards selecionados

## 🧠 Problema

O painel mostra as PRs e os cards da pessoa, mas não ajuda a passá-los adiante. Para pedir review de três PRs num chat, é preciso abrir cada uma no navegador, copiar o endereço, voltar ao Utas e ainda digitar os títulos.

O clique também não ajuda: qualquer clique num item abre o navegador, então não há como marcar um item na tela.

## 💡 Solução Proposta

Clicar num item do painel passa a **selecioná-lo**. Com algo selecionado, aparece no topo, ao lado do recarregar, um botão que **copia todos os selecionados**, com título e link, prontos para colar em qualquer lugar.

Abrir no navegador ganha um botão próprio na lateral direita de cada item.

---

## 🧩 Principais Elementos

### 💼 Seleção de itens

Clicar em qualquer parte de um item com link o seleciona, e clicar de novo desmarca. O item selecionado fica visivelmente destacado. Dá para selecionar quantos quiser, em qualquer coluna.

Vale para todos os painéis: PRs, cards e os de blocos prontos. Um item sem link não é selecionável.

Cada aba guarda a própria seleção. Quando o painel se atualiza, os itens que continuam nele seguem selecionados, mesmo que tenham mudado de coluna; os que saíram deixam a seleção.

**Definição de pronto:**

- [ ] Clicar num item com link o destaca, sem abrir o navegador; clicar de novo tira o destaque.
- [ ] Dá para selecionar itens de colunas diferentes ao mesmo tempo.
- [ ] Clicar num item sem link não faz nada.
- [ ] Dois itens com o mesmo link são destacados juntos, contam como um e saem uma vez na cópia.
- [ ] A seleção funciona igual no painel de PRs, no de cards e num de blocos prontos.
- [ ] Trocar de aba e voltar mantém a seleção.
- [ ] Depois de atualizar, um item que mudou de coluna continua selecionado, e um que saiu do painel deixa de contar.
- [ ] Se a atualização falhar e os dados antigos ficarem na tela, a seleção fica como estava.

### 💼 Botão de abrir no navegador

Cada item com link mostra, na lateral direita, um botão que o abre no navegador. Os links das PRs listadas dentro de um card continuam abrindo a PR, sem selecionar o card.

**Definição de pronto:**

- [ ] O botão abre o link do item e não muda a seleção.
- [ ] Um item sem link não mostra o botão.
- [ ] Clicar numa PR listada dentro de um card abre a PR e não muda a seleção.
- [ ] Uma linha da lista que não tem link se comporta como o resto do card: o clique seleciona.

### 💼 Copiar e limpar no topo

Com pelo menos um item selecionado, aparecem ao lado do recarregar o botão "Copiar", com a quantidade, e um botão para limpar a seleção. Sem seleção, os dois somem.

A cópia leva os selecionados da aba aberta, na ordem em que aparecem na tela: coluna por coluna, de cima para baixo. É texto simples, uma linha por item:

```text
Corrige o login (#123) - https://github.com/minha-org/api/pull/123
Ajusta o cadastro (#45) - https://github.com/minha-org/web/pull/45
```

De um card vai só a linha dele, sem as PRs listadas dentro.

Depois de copiar, a seleção é limpa e aparece "Copiado" no lugar dos botões por um instante. `Ctrl+C` (`Cmd+C` no macOS) também copia, e `Esc` também limpa.

**Definição de pronto:**

- [ ] Com três itens selecionados, o topo mostra "Copiar (3)" e o botão de limpar; sem seleção, nenhum dos dois.
- [ ] Copiar e colar num editor traz uma linha por item, com título e link, na ordem da tela.
- [ ] A cópia não traz itens selecionados em outra aba.
- [ ] Depois de copiar, nada fica selecionado e "Copiado" aparece por um instante.
- [ ] O botão de limpar e o `Esc` desmarcam tudo sem copiar.
- [ ] `Ctrl+C` copia os selecionados; sem seleção, não altera o que já estava copiado.
- [ ] Se a cópia falhar, a seleção continua e "Copiado" não aparece.
- [ ] Em janela estreita, o topo mostra tudo sem cortar os botões.
- [ ] O README explica a seleção, o botão de abrir e os dois atalhos.

---

## 🕳️ Tocas de Coelho

**P: O que é copiado de cada item?**
R: Título e link, numa linha de texto simples. Sem Markdown e sem link formatado.

**P: O clique no item abria o navegador. Como fica?**
R: O clique passa a selecionar. Abrir vira um botão na lateral direita do item.

**P: E os links das PRs dentro de um card?**
R: Continuam abrindo a PR. São a única exceção, além do botão de abrir.

**P: Copiar um card leva as PRs dele?**
R: Não. Só o título e o link do card.

**P: O que acontece com a seleção depois de copiar?**
R: É limpa sozinha, e "Copiado" aparece por um instante no lugar dos botões.

**P: Em que ordem os itens são copiados?**
R: Na ordem da tela, coluna por coluna, e não na dos cliques.

**P: E se o mesmo link aparecer em dois itens do painel?**
R: São a mesma PR ou card: os dois ficam selecionados, contam como um e saem uma vez na cópia, com o título do primeiro.

**P: E quando o painel se atualiza?**
R: Os itens que continuam no painel seguem selecionados. Os que saíram deixam a seleção.

**P: Vale para painéis de blocos prontos e itens sem link?**
R: Vale em todos os painéis, mas só para itens com link.

**P: Os botões ficam sempre no topo?**
R: Não. Só aparecem com algo selecionado.

**P: Dá para copiar itens de várias abas de uma vez?**
R: Não. Cada aba guarda a sua seleção, e a cópia leva só a da aba aberta.

## 🔧 Detalhes Técnicos

### Seleção

- **Regras puras** em `lib/core/selecao_painel.dart`, sem Flutter: `linkDoItem`, `urlsDoPainel` e `textoSelecionados`. Modelos e fontes não mudaram; o título já traz o número ou id.
- **Identidade:** a `url` do item. Itens com a mesma `url` são marcados juntos, contam como um e saem uma vez na cópia, com o título do primeiro. Uma `url` vazia ou só com espaços conta como item sem link.
- **Onde fica:** em `_PresentationTab` (`selected`, `copied` e `copiedTimer`), porque só o painel da aba ativa fica montado. Desce para o `PainelView` com `onToggle`, `onCopy` e `onClear`.
- **Atualização:** no sucesso de `_load`, ficam só as `url` de `urlsDoPainel`; se o arquivo virou apresentação, a seleção é esvaziada. No `catch`, nada muda.
- **Texto da cópia:** `título - url`, percorrendo `blocks` → `sections` → `items`, sem os `details`. Quebras de linha no título viram espaço.
- **Item:** o `_Link` externo de `_ItemView` seleciona; os dos `details` abrem. `_ItemActions` reúne `selected`, `onToggle` e `onOpen` e desce pelo kanban e pelos blocos.
- **Visual:** borda `AppColors.accent`, com a mesma espessura, e fundo `accentFill` sobre `surface`. A barra lateral do nível não muda.
- **Botão de abrir:** `IconGhostButton` com a opção `compact` (28 px), para não aumentar a altura do item.

### Topo e atalhos

- `BarraTitulo` ganhou `actions`, antes do recarregar. Só com elas, o título fica limitado à metade do que sobra depois dos botões.
- A periodicidade ("a cada N min") virou o texto do próprio botão de recarregar, com o mesmo `BotaoBarra` do "Copiar". Sem fonte, inclusive nas apresentações, o recarregar continua só com o ícone.
- `Ctrl+C`, `Cmd+C` e `Esc` ficam em `_onSelectionKey`, fora do `CallbackShortcuts`, que consumiria a tecla antes do texto focado. Sem seleção, ou com um trecho de texto selecionado no caso da cópia, a tecla segue adiante.
- O `Focus` de `HomePage` virou `FocusScope`: ao clicar fora de um texto selecionável, o foco volta para a página e os atalhos continuam valendo.
- A cópia usa `Clipboard.setData`. "Copiado" fica por 2 segundos. Nenhuma dependência nova.

### Arquivos Relevantes

| Arquivo | Contexto |
| ------- | -------- |
| `lib/core/selecao_painel.dart` | Link do item, links do painel e texto da cópia |
| `lib/ui/painel_view.dart` | Clique, destaque, botão de abrir e botões do topo |
| `lib/ui/barra_titulo.dart` | `actions` da barra e `IconGhostButton` com `compact` |
| `lib/ui/home_page.dart` | Seleção por aba, cópia, limpeza, atualização e atalhos |
| `schema/utas-painel.schema.json` | Descrição da `url` do item |
| `README.md` | Atalhos, seleção, botão de abrir e cópia |
| `test/core/selecao_painel_test.dart` | Testes das regras puras |
| `test/painel_view_test.dart` | Testes do item e do topo |
| `test/widget_test.dart` | Testes da cópia, da limpeza, dos atalhos e das abas |
| `test/painel_fonte_test.dart` | Testes da seleção depois de atualizar |
