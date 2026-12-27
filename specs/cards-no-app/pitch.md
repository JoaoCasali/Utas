# Pitch: Painel de cards que se atualiza no Utas

## 🧠 Problema

O painel de PRs se atualiza sozinho, mas o de cards ainda é uma foto. A skill pr-merge-check consulta o board, grava um JSON e o abre no Utas. Depois disso, um card movido ou uma PR que saiu de rascunho só aparecem quando a skill roda de novo.

Além disso, quem quer conferir os cards precisa de Python e de editar o script da skill. A regra de onde cada card deve estar também mora nesse script: um board com outro fluxo exige mudar código.

## 💡 Solução Proposta

O Utas passa a conferir os cards sozinho, como já faz com as PRs. Um JSON de painel pode trazer uma **fonte de cards** com o board, as colunas acompanhadas e as regras: para cada situação das PRs, em qual coluna o card deve estar. O Utas acha as PRs de cada card pela issue, compara a coluna atual com a esperada e repete a conferência a cada intervalo.

Como as regras ficam no JSON, cada pessoa descreve o próprio fluxo sem mexer em código.

A conferência atual da skill, com as specs, continua funcionando em paralelo, para quem precisa de vínculo pelas specs ou de regras próprias. Cada uma tem seu arquivo e sua aba.

Esta versão só fala com o GitHub. A busca dos cards, a busca das PRs e as regras ficam separadas, para que outra ferramenta (Jira ou GitLab, por exemplo) entre depois sem mudar as regras nem a tela.

---

## 🧩 Principais Elementos

### 💼 Painel com fonte de cards

O JSON de painel aceita uma fonte do tipo "cards do GitHub", que informa o dono do board, o número dele, as colunas acompanhadas e as regras. O intervalo de atualização é opcional. Entram só os cards que são issues, estão atribuídos a quem está autenticado no GitHub CLI e estão nas colunas acompanhadas.

O painel é um kanban com três colunas, que aparecem mesmo vazias:

- **Coluna errada:** o card não está onde a regra manda.
- **Para conferir:** a regra pede só um aviso, não há regra para a situação ou não deu para ler as PRs do card.
- **Coluna certa:** o card está onde a regra manda.

Cada card mostra a coluna atual e, se for outra, a esperada; o título com o número e o link; o motivo; e as PRs encontradas, com a situação e o link de cada uma. Sem nenhum card, o painel mostra "Nenhum card seu nessas colunas.".

A atualização funciona como no painel de PRs: padrão de 15 minutos, mínimo de 5, recarregar busca na hora, e uma falha depois da primeira busca mantém os últimos dados com um aviso.

**Definição de pronto:**

- [ ] Abrir um JSON com a fonte de cards mostra os cards da pessoa nas três colunas do kanban.
- [ ] Cards de outras pessoas ou de colunas não acompanhadas não aparecem.
- [ ] Mover um card no GitHub e esperar o intervalo, ou recarregar, muda o painel.
- [ ] Sem cards, aparece "Nenhum card seu nessas colunas.".
- [ ] Uma falha ao ler as PRs de um card o coloca em "Para conferir", com o erro, e os outros saem normalmente.
- [ ] Uma falha ao atualizar mantém os últimos dados na tela, com o erro e o horário deles.
- [ ] Os painéis de PRs e os de blocos prontos continuam iguais.

### 💼 Vínculo do card com as PRs

As PRs de um card são encontradas pela issue dele no GitHub:

- as PRs vinculadas à issue;
- as PRs que citam a issue, na descrição ou num comentário, desde que o autor seja um responsável pelo card.

Contam só as PRs dos repositórios do dono do board, sem precisar listar quais. Uma PR que aparece dos dois jeitos conta uma vez.

**Definição de pronto:**

- [ ] Uma PR vinculada à issue aparece no card, seja quem for o autor.
- [ ] Uma PR que só cita a issue aparece se o autor for responsável pelo card, e não aparece se for outra pessoa.
- [ ] PRs do card em vários repositórios do mesmo dono aparecem todas, sem repetição.
- [ ] Uma PR de outro dono não aparece.

### 💼 Regras configuráveis

O Utas reconhece seis situações:

| Situação | Quando |
| --- | --- |
| Sem PR | nenhuma PR encontrada |
| Rascunho | todas as PRs abertas são rascunho |
| Pronta | todas as PRs abertas estão prontas para revisão |
| Misturada | há PR aberta em rascunho e outra pronta |
| Mergeada | nenhuma PR aberta e pelo menos uma mergeada |
| Fechada | só há PRs fechadas sem merge |

Para cada situação, o JSON pode dizer a coluna esperada e a gravidade: erro (o padrão) ou aviso. Os nomes das colunas são os do board da pessoa.

- **Com coluna:** o card nela está certo. Fora dela, vai para "Coluna errada" (erro) ou "Para conferir" (aviso).
- **Só com gravidade:** a situação é um problema em qualquer coluna, e o card vai para o lugar da gravidade.
- **Sem regra:** o card vai para "Para conferir", com a situação escrita.

Se o JSON citar uma coluna que não existe no board, o painel não mostra cards: explica qual nome está errado e lista as colunas do board.

**Definição de pronto:**

- [ ] Cada uma das seis situações é reconhecida, e o motivo aparece no card quando ele não está na coluna certa.
- [ ] Trocar a coluna de uma regra no JSON e recarregar muda o resultado, sem mexer em código.
- [ ] A mesma divergência aparece em "Coluna errada" com gravidade de erro e em "Para conferir" com gravidade de aviso.
- [ ] Uma situação sem regra leva o card para "Para conferir".
- [ ] Uma coluna inexistente, nas acompanhadas ou nas regras, mostra o erro com o nome errado e as colunas do board.
- [ ] Um JSON com situação desconhecida, regra vazia ou dado obrigatório faltando não abre, e o erro diz o que corrigir.

### 💼 Acesso ao GitHub

O acesso usa o GitHub CLI da máquina, sem credencial no JSON. Ler um board exige uma permissão que o login pode não ter. Nesse caso, o painel explica o problema e mostra o comando que a concede. Se o GitHub CLI for antigo demais para filtrar os cards, a mensagem pede para atualizá-lo e diz a versão mínima, 2.87.0.

**Definição de pronto:**

- [ ] Com o GitHub CLI ausente ou deslogado, aparecem as mesmas orientações do painel de PRs.
- [ ] Sem permissão para ler boards, a mensagem traz o comando para concedê-la.
- [ ] Com um GitHub CLI sem suporte ao filtro, a mensagem pede a atualização para a 2.87.0 ou mais nova.
- [ ] O JSON não contém token nem senha.

### 💼 Consulta dos cards no terminal

O comando de terminal do Utas ganha a consulta dos cards. Ele recebe um JSON com fonte de cards, faz a conferência com a configuração dele e imprime o resultado, sem abrir janela. É de onde a skill tira o resumo do chat.

O aviso diário continua só das PRs. Se receber um JSON de cards, termina com uma mensagem clara.

**Definição de pronto:**

- [ ] A consulta imprime um JSON com uma entrada por card: coluna atual, coluna esperada, situação, resultado, motivo e PRs.
- [ ] O mesmo card tem o mesmo resultado no terminal e no painel.
- [ ] Um JSON sem fonte de cards, ou uma falha na busca, termina com erro e mensagem clara.
- [ ] O aviso diário recusa um JSON de cards, dizendo que só aceita PRs, e continua igual para as PRs.

### 💼 Skill de exemplo com os dois modos

No primeiro uso, quem acompanha cards num board escolhe:

- **Automático:** feito pelo Utas, sem Python. A skill pergunta o board, as colunas e as regras e cria o JSON na pasta padrão.
- **Personalizado:** a conferência atual da skill, com as specs e regras em código.
- **Os dois:** cada um na sua aba.

Os arquivos são separados, e gravar ou apagar o painel personalizado nunca toca no automático. Quem já usa o personalizado continua com ele e pode ligar o automático depois. Para desligar o automático, basta apagar o arquivo dele.

Os dois modos podem discordar sobre um card, porque o personalizado também usa as specs. A skill explica isso a quem liga os dois.

**Definição de pronto:**

- [ ] O primeiro uso oferece os três modos e abre só as abas do modo escolhido, além da das PRs.
- [ ] No modo automático, o painel e o resumo no chat funcionam sem Python.
- [ ] Com os dois ligados, abrem três abas: PRs, cards automáticos e cards personalizados.
- [ ] Rodar ou desligar o modo personalizado não altera nem apaga o arquivo do automático.
- [ ] Uma cópia já configurada continua funcionando sem reconfigurar.
- [ ] O README documenta a fonte de cards, as situações, as regras e a consulta no terminal, e há um exemplo com nomes fictícios.

---

## 🕳️ Tocas de Coelho

**P: O pitch do painel de PRs dizia que a conferência de cards não entra no app. O que mudou?**
R: O motivo era a regra depender do fluxo de cada pessoa. Com as regras no JSON, o fluxo continua sendo da pessoa.

**P: A conferência atual da skill sai?**
R: Não. Ela funciona em paralelo, em arquivo separado, e a pessoa escolhe no primeiro uso.

**P: Como desligar o painel automático?**
R: Apagando o arquivo dele. Religar exige configurar as regras de novo.

**P: O painel automático usa as specs para achar as PRs?**
R: Não nesta versão. O vínculo é só pela issue. Uma PR que não cita a issue faz o card contar como "sem PR", então o link da issue precisa estar na PR. Quem depende das specs usa o modo personalizado.

**P: Uma situação pode ter mais de uma coluna certa?**
R: Não. Cada situação tem no máximo uma coluna esperada.

**P: E se faltar regra para uma situação?**
R: O card vai para "Para conferir". Nada some, e nada é acusado de erro sem regra.

**P: E se a coluna do JSON não existir no board?**
R: O painel mostra erro e lista as colunas do board. Sem isso, um nome errado pareceria "nenhum card".

**P: Os cards entram no aviso diário?**
R: Não. O terminal só ganha a consulta, para o resumo no chat.

**P: Funciona com Jira, GitLab e outros?**
R: Não nesta versão. O caminho fica preparado, mas nenhum outro conector é construído, nem configuração para eles.

## 🔧 Detalhes Técnicos

### Formato da fonte

```json
{
  "kind": "painel",
  "title": "Meus cards",
  "source": {
    "type": "github-cards",
    "owner": "minha-org",
    "board": 1,
    "refreshMinutes": 15,
    "watch": ["Em andamento", "Em revisão"],
    "rules": {
      "noPr": { "column": "Em andamento" },
      "draft": { "column": "Em andamento" },
      "ready": { "column": "Em revisão" },
      "mixed": { "level": "error" },
      "merged": { "column": "Entregue", "level": "warning" },
      "closed": { "level": "warning" }
    }
  }
}
```

- **Obrigatórios:** `type`, `owner`, `board` (inteiro ≥ 1), `watch` (não vazio) e `rules` (objeto; pode omitir situações).
- **Regra:** `column` e/ou `level` (`error` ou `warning`; padrão `error`). Vazia, ou com campo desconhecido, é inválida.
- **`owner`:** `@me` é recusado, pedindo o login.
- `source` continua exclusiva com `blocks`. No schema, `$defs/source` passa a aceitar um dos dois tipos, cada um com seus campos.

### Separação para outros conectores

Os tipos neutros ficam em `lib/models/cards.dart`, e as três partes em `lib/core/`, sem Flutter (`test/core/pureza_test.dart` verifica as duas pastas):

1. **Origem dos cards:** devolve cards neutros (id de exibição, título, url, coluna) e valida as colunas. Nesta versão, GitHub Projects (`github_cards.dart`).
2. **Origem das PRs de um card:** devolve PRs neutras (repositório, número, título, url, branch, estado `draft`/`ready`/`merged`/`closed`). Nesta versão, pela issue do GitHub (`github_card_prs.dart`).
3. **Regras e montagem do painel:** funções puras sobre os tipos neutros, sem `gh` nem campos do GitHub (`cards_regras.dart` e `cards_painel.dart`).

`scanCards`, em `cards_scan.dart`, junta as três e serve ao painel e ao terminal.

As origens 1 e 2 são separadas porque podem vir de ferramentas diferentes: num conector de Jira, os cards viriam do Jira e as PRs do GitHub, ligadas pela chave do card. Por isso o id do card é texto, e não número de issue. O `source.type` é lido só em `PainelSource.fromJson`. Não há registro de plugins nem opções para conectores que não existem.

### Consultas ao GitHub

- **Colunas do board:** `gh project field-list <board> --owner <owner> --limit 100 --format json` (o padrão do `gh` são 30 campos); o campo `Status` traz `options[].name`. O painel supõe esse campo, como o `cards.py`.
- **Cards:** `gh project item-list <board> --owner <owner> --limit 500 --query 'assignee:@me is:issue status:"A","B"' --format json`. Testado com o gh 2.103.3: o filtro no servidor levou 1,1 s, contra 4,2 s lendo um board de 172 itens. Uma coluna inexistente devolve lista vazia, sem erro. O resultado é filtrado de novo no app, por issue e coluna; se um nome de coluna tiver aspas, só esse filtro local vale para a coluna.
- **PRs do card:** a consulta GraphQL `ISSUE_PRS_QUERY` e a função `issue_prs` do `cards.py` são a referência (`closedByPullRequestsReferences` e `CROSS_REFERENCED_EVENT`, com o filtro por responsável e por dono). Ela lê as últimas 100 citações e 50 vínculos.
- **Paralelismo:** até 6 cards por vez (`maxCardsEmParalelo`), pela fila `emFila` de `paralelo.dart`, que o `scanPrs` também usa.
- **Permissão:** escopo `read:project`. Sem ele, o `gh` escreve (texto conferido no código do gh 2.103.3):

  ```text
  error: your authentication token is missing required scopes [read:project]
  To request it, run:  gh auth refresh -s read:project
  ```

  `classificarFalhaGh` checa `missing required scopes` antes de "authentication" e devolve `GhSemPermissao`, com o comando `gh auth refresh -s read:project`.
- **Dono do board:** ao procurar o dono, o `gh` troca qualquer falha que não seja "não encontrado" (rede, por exemplo) por `unknown owner type`. O painel mostra esse texto (`GhDonoNaoLido`) com a orientação de conferir o dono e a conexão.
- **Versão do gh:** o filtro `--query` do `item-list` existe desde a **2.87.0** (18/02/2026). Uma versão anterior responde `unknown flag: --query`, e é desse texto que sai a mensagem pedindo a atualização (`GhDesatualizado`). O README cita a versão mínima.

### Regras

- `evaluate`, no `cards.py`, é a referência para reconhecer as situações: PRs abertas prevalecem sobre mergeadas, e mergeadas sobre fechadas. A situação "só branch, sem PR" depende das specs e não existe aqui.
- `card_item` e `cards_blocks`, no mesmo arquivo, são a referência visual.

### Como as duas fontes convivem

- `PainelSource` é `sealed`, com `GithubPrsSource` e `GithubCardsSource`. A base guarda o intervalo, então o timer, o aviso de falha e o cabeçalho servem às duas sem mudança.
- `DocumentLoader.load` escolhe a busca pelo tipo da fonte; o título padrão dos cards é "Meus cards".
- Coluna inexistente (`ColunasInexistentes`) vira uma mensagem no painel, e não falha de atualização, para os cards antigos saírem da tela.
- `_notify`, em `utas_scan.dart`, recusa a fonte de cards antes de chamar o `gh`.

### Terminal e skill

- Comando `utas-scan cards <painel.json>`: por card, `id`, `title`, `url`, `column`, `expected`, `situation`, `result`, `reason` e `prs`. Falha sai com código 1; uso errado, com 64.
- O painel automático fica em `<pasta>/cards-auto.json`. O `cards.json` continua do `cards.py`, que o reescreve inteiro com `--write` e o apaga com `CARDS_ENABLED = False`.
- O modo não precisa de estado novo: o automático está ligado se `cards-auto.json` existe; o personalizado, se `CARDS_ENABLED` é `True`.
- O `cards.py` não muda de comportamento.
- O repositório é público: exemplos, testes e documentação usam só nomes fictícios.

### Testes

- **Dart:** leitura da fonte, situações e regras, vínculo, colunas inexistentes, falhas do `gh` (com os dois textos acima), montagem do painel, comando `cards` e recusa no `notify`, com o `FakeGh` ampliado.
- **Python:** `test_cards.py` continua passando sem mudança de regra.

### Arquivos Relevantes

| Arquivo | Contexto |
| ------- | -------- |
| `lib/models/painel.dart` | `PainelSource` e as duas fontes, com a validação |
| `lib/models/cards.dart` | Tipos neutros: card, PR, situação, regra e resultado |
| `lib/core/github_cards.dart` | Validação das colunas e leitura do board |
| `lib/core/github_card_prs.dart` | PRs de um card, pela issue |
| `lib/core/cards_regras.dart` | Situação e avaliação pelas regras |
| `lib/core/cards_painel.dart` | Montagem do kanban dos cards |
| `lib/core/cards_scan.dart` | `scanCards`, usado pelo painel e pelo terminal |
| `lib/core/paralelo.dart` | Fila com teto, usada pelas PRs e pelos cards |
| `lib/services/presentation_loader.dart` | `DocumentLoader`, que busca a fonte e monta o painel |
| `lib/core/gh.dart` | Execução do `gh` e classificação das falhas |
| `lib/core/pr_scan.dart` | Busca das PRs, com falha por item |
| `lib/core/prs_painel.dart` | Montagem do kanban das PRs |
| `lib/core/utas_scan.dart` | Comandos `prs`, `cards`, `notify` e `pasta` |
| `bin/utas_scan.dart` | Entrada do comando de terminal |
| `lib/ui/home_page.dart` | Timer por aba, recarregar e aviso de falha |
| `lib/ui/painel_view.dart` | Kanban e cabeçalho com o intervalo |
| `schema/utas-painel.schema.json` | Formato da fonte |
| `examples/cards.json` | Exemplo da fonte de cards, com nomes fictícios |
| `skills/pr-merge-check/SKILL.md` | Primeiro uso, como rodar e seção dos cards |
| `skills/pr-merge-check/scripts/cards.py` | Referência do vínculo, das situações e da aparência; continua como modo personalizado |
| `skills/pr-merge-check/tests/test_cards.py` | Testes do modo personalizado |
| `test/core/fake_gh.dart` | `gh` falso dos testes |
| `test/core/pureza_test.dart` | Garante que `lib/core/` não importa Flutter |
| `test/cards_fonte_test.dart`, `test/presentation_loader_test.dart`, `test/core/utas_scan_test.dart`, `test/core/gh_test.dart` e `test/core/{github_cards,github_card_prs,cards_regras,cards_painel,cards_scan}_test.dart` | Testes da fonte de cards |
| `specs/painel-prs-no-app/pitch.md` | Decisões da fonte de PRs e a decisão sobre cards revista aqui |
| `README.md` | Documentação da fonte, do terminal e da skill |
