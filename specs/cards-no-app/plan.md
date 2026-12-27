# Plano: Painel de cards que se atualiza no Utas

## Contexto

Spec: `specs/cards-no-app/pitch.md`.

O painel de PRs já se atualiza sozinho, mas o de cards é uma foto gerada por `cards.py`: exige Python, só muda quando a skill roda, e a regra de cada coluna mora no código. Esta entrega cria a fonte `github-cards`: o Utas lê o board pelo `gh`, acha as PRs de cada card pela issue, aplica as regras escritas no JSON e se atualiza no intervalo. O mesmo código alimenta `utas-scan cards`. O `cards.py` continua igual, como modo personalizado.

## Branch

- Nome: `feat/cards-no-app`
- Base: `main`

## Decisões de desenho (dentro do que o pitch fixa)

**Camadas**

| Arquivo novo | Papel |
| --- | --- |
| `lib/models/cards.dart` | Tipos neutros, sem GitHub e sem Flutter: `BoardCard` (`id` texto, `title`, `url`, `column`), `CardPr` (`repo`, `number`, `title`, `url`, `branch`, `state`), `CardSituation`, `CardRule`, `CardStatus` (resultado, com `toJson`) |
| `lib/core/github_cards.dart` | Origem dos cards: valida as colunas e lê o board |
| `lib/core/github_card_prs.dart` | Origem das PRs de um card, pela issue |
| `lib/core/cards_regras.dart` | Situação e avaliação, funções puras |
| `lib/core/cards_painel.dart` | `CardStatus` → blocos do kanban, função pura |
| `lib/core/cards_scan.dart` | `scanCards(GhRunner, GithubCardsSource)`: junta as origens e as regras |
| `lib/core/paralelo.dart` | Fila com teto, extraída de `scanPrs` e usada pelos dois |

**Fonte no modelo.** `PainelSource` vira `sealed`, com `GithubPrsSource` e `GithubCardsSource`. A base guarda `refreshMinutes`, `requestedMinutes` e `ajustadoAoMinimo`, então `home_page.dart` e `painel_view.dart` não mudam. `PainelSource.fromJson` é o único ponto que olha `source.type`; loader e terminal usam `switch` sobre o tipo.

**Validação da fonte** (`FormatException` citando o campo):
- `owner`, `board` (inteiro ≥ 1), `watch` (lista não vazia de textos) e `rules` (objeto) são obrigatórios.
- Situação desconhecida, regra vazia e `level` fora de `error`/`warning` são erros.
- Acréscimos meus ao pitch:
  - Campo desconhecido dentro de uma regra é erro, porque um `colum` digitado errado mudaria o resultado em silêncio.
  - `owner: "@me"` é recusado, pedindo o login: o `gh` o aceita, mas o filtro das PRs por dono descartaria todas.

**Avaliação.** Primeiro a situação, depois a regra:

| Regra | Resultado |
| --- | --- |
| com coluna, e o card está nela | `ok` |
| com coluna, e o card está fora dela | a gravidade da regra (`error` ou `warning`) |
| só com gravidade | a gravidade, sem coluna esperada |
| sem regra | `warning`, com "sem regra para esta situação" |
| falha ao ler as PRs | `warning`, situação nula e o erro no motivo |

`error` vai para "Coluna errada", `warning` para "Para conferir" e `ok` para "Coluna certa".

**Coluna inexistente.** `ColunasInexistentes` é uma exceção própria. No app, o loader a transforma num painel com `message` (nomes errados e colunas do board). Se ela subisse como as outras falhas, um recarregar manteria os cards antigos na tela, e o pitch pede que não apareça nenhum. No terminal, sai com código 1.

**Fora do escopo.** A cópia instalada em `.claude/skills/pr-merge-check` já é configurada e difere do exemplo: não é tocada.

## Tarefas

### 1. Formato: fonte de cards

- `lib/models/cards.dart` e `lib/models/painel.dart`, conforme as decisões acima. Reusar `_reqString`, `_optString` e `_asObject`.
- `schema/utas-painel.schema.json`: `$defs/source` passa a `oneOf` de `githubPrsSource` (o atual) e `githubCardsSource`; `$defs/cardRule` com `minProperties: 1`.
- `examples/cards.json`: o exemplo do pitch, com nomes fictícios.
- Testes em `test/presentation_loader_test.dart`: fonte válida, cada erro de validação, intervalo padrão e mínimo, `examples/cards.json` e `examples/prs.json` são lidos.
- `test/core/pureza_test.dart`: cobrir também `lib/models/`.

### 2. Falhas do `gh`

- `lib/core/gh.dart`, em `classificarFalhaGh`, **antes** da checagem de "authentication":
  - `missing required scopes` → `GhSemPermissao`, com `gh auth refresh -s <escopos>`; os escopos saem do texto entre colchetes, com `read:project` como reserva.
  - `unknown flag: --query` → `GhDesatualizado`, pedindo a 2.87.0 ou mais nova.
  - `unknown owner type` → `GhDonoNaoLido`, com o texto do `gh` e a orientação de conferir o dono e a conexão.
- Testes em `test/core/gh_test.dart` com os textos literais do pitch.

### 3. Origens no GitHub

- `lib/core/paralelo.dart`: extrair a fila de `scanPrs` (ordem preservada; uma exceção interrompe a fila). `pr_scan_test.dart` deve continuar passando sem mudança.
- `lib/core/github_cards.dart`:
  - `project field-list <board> --owner <owner> --limit 100 --format json`. O `--limit` é necessário: o padrão é 30 campos, e o `Status` poderia ficar de fora.
  - Conferir as colunas de `watch` e de `rules` contra `options[].name` do `Status`. Board sem esse campo é erro claro.
  - `project item-list` com o `--query` do pitch. Filtrar de novo, localmente, por issue e coluna.
  - Nome de coluna com aspas: omitir o filtro de status da consulta e deixar só o filtro local.
  - `id` do card: `#<número>`.
- `lib/core/github_card_prs.dart`: porte de `ISSUE_PRS_QUERY` e `issue_prs` (`cards.py`), com dono, repositório e número tirados da URL do card.
  - Passar `o` e `r` com `-f`, e não `-F`, que converteria um repositório chamado `123` em número.
  - Tolerar nó nulo, `source` que não é PR e autor nulo (conta apagada).
  - Sem repetição por repositório + número, em ordem de repositório e número.
- Ampliar `test/core/fake_gh.dart` com `project` e a consulta da issue; em `api`, distinguir issue de threads pelo texto da query.
- Testes em `test/core/github_cards_test.dart` e `test/core/github_card_prs_test.dart`: argumentos enviados, filtro local, colunas inexistentes em `watch` e em `rules`, vínculo de outro autor, citação de responsável e de terceiro, outro dono, vários repositórios, repetição, nós nulos. Reproduzir os casos de `test_cards.py:180-226`.

### 4. Regras, montagem e varredura

- `lib/core/cards_regras.dart`: `situacaoDe(prs)`, com abertas acima de mergeadas e mergeadas acima de fechadas, e `avaliar(card, prs, rules)`. O motivo é vazio quando `ok`; nos outros, a situação por extenso, mais "o card devia estar em X" se houver coluna.
- `lib/core/cards_painel.dart`: `cardsBlocks`, sempre com as três colunas ("Nenhum card." na vazia); sem nenhum card, só "Nenhum card seu nessas colunas.". Item como em `card_item` (`cards.py`), com a situação das PRs em português.
- `lib/core/cards_scan.dart`: até 6 cards por vez. Falha num card vira `warning`; `gh` ausente, deslogado ou sem permissão interrompe tudo, como em `scanPrs`.
- Testes `cards_regras_test.dart`, `cards_painel_test.dart` e `cards_scan_test.dart` em `test/core/`: seis situações × (coluna certa, errada com `error`, errada com `warning`, só gravidade, sem regra), falha isolada, falha geral, teto de paralelismo.

### 5. App

- `lib/services/presentation_loader.dart`: `switch` pela fonte. PRs seguem como hoje; cards usam `scanCards` e `cardsBlocks`, título padrão "Meus cards", kanban só quando há cards, e `ColunasInexistentes` vira `message`.
- Testes em `test/cards_fonte_test.dart`, no molde de `test/painel_fonte_test.dart`: três colunas, sem cards, F5 e timer, falha na atualização mantém os dados com a hora, trocar a regra no arquivo e recarregar muda o resultado, coluna inexistente depois de uma carga boa tira os cards da tela, mensagem de permissão.

### 6. Terminal

- `lib/core/utas_scan.dart`:
  - `cards <painel.json>` imprime uma lista com `id`, `title`, `url`, `column`, `expected`, `situation`, `result`, `reason` e `prs`. Erro sai com 1 e mensagem no `stderr`; uso errado, com 64.
  - Extrair de `_notify` a leitura da fonte. `notify` recusa a fonte de cards antes de chamar o `gh`, dizendo que só aceita PRs, em menos de 110 caracteres, porque o aviso corta em 120.
  - Atualizar `usoUtasScan`.
- Testes em `test/core/utas_scan_test.dart`: saída, JSON sem fonte de cards, falha do `gh`, coluna inexistente, recusa no `notify`, e o mesmo JSON com resultado igual no terminal e no loader.

### 7. Skill de exemplo

- `skills/pr-merge-check/SKILL.md`:
  - **Primeiro uso:** se a pessoa usa board, escolher Automático, Personalizado ou Os dois. O automático pergunta board, colunas e regras, confere os nomes com `gh project field-list` e cria `<pasta>/cards-auto.json`.
  - **Sem Python no automático:** pôr `CARDS_ENABLED = False` editando o arquivo e descobrir o modo lendo o valor, sem rodar `--check`.
  - **Como rodar:** uma aba para cada arquivo ligado; resumo do automático por `utas-scan cards`.
  - **Também:** cópia já configurada não é reconfigurada; como ligar e desligar cada modo; por que os dois podem discordar; escopo `read:project` e `gh` 2.87.0.
  - Ajustar a descrição e os trechos que dizem que os cards só mudam com o `--write`.
- `scripts/cards.py` não muda. Em `tests/test_cards.py`, um teste novo: gravar e desligar o personalizado deixa um `cards-auto.json` vizinho intacto.

### 8. Documentação

- `README.md`: seção nova "Painel com fonte: cards de um board" (formato, situações, regras, vínculo pela issue, permissão, versão mínima), `utas-scan cards`, recusa no `notify` e a tabela de skills. Manter o título da seção de PRs, porque a instalação do macOS aponta para a âncora dele.

## Verificação

- **App:** `flutter analyze` e `flutter test`.
- **Skill:** `.venv/Scripts/python -m ruff check skills` e `.venv/Scripts/python -m pytest skills`.
- **Terminal, com um board real:** o JSON fica fora do repositório, que é público. `dart run bin/utas_scan.dart cards <json>` confirma que o `--query` com aspas passa certo pelo `Process.run` no Windows. Comparar com `gh project item-list` sem filtro e com a saída do `cards.py` configurado; diferenças só pelas specs ou por regras distintas.
- **Manual** (skill `levantar-ambiente`), com o mesmo JSON:
  - três colunas, links do card e das PRs;
  - mover um card no GitHub e recarregar (o usuário move, ou autoriza);
  - trocar uma regra e recarregar;
  - coluna errada no JSON;
  - rede desligada mantém os dados com a hora;
  - `examples/prs.json` e `examples/painel.json` continuam iguais.
- **Só por teste automatizado:** falta de permissão, `gh` antigo e `gh` deslogado, para não mexer no login da máquina.
- **Antes do commit:** conferir que exemplos, testes e documentação só têm nomes fictícios.

## Andamento

Branch: `feat/cards-no-app`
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

- [x] 1. Modelo da fonte de cards: tipos neutros, `PainelSource` sealed e validação (tarefa 1) | atende: Regras configuráveis (JSON inválido não abre e diz o que corrigir), Acesso ao GitHub (JSON sem credencial), Painel com fonte de cards (PRs e blocos prontos iguais) | arquivos: `lib/models/cards.dart`, `lib/models/painel.dart`, `lib/services/presentation_loader.dart`, `lib/core/utas_scan.dart`, `test/presentation_loader_test.dart`, `test/core/pureza_test.dart`
- [x] 2. Schema da fonte de cards e exemplo com nomes fictícios (tarefa 1) | atende: Regras configuráveis (JSON inválido), Skill de exemplo (exemplo fictício) | arquivos: `schema/utas-painel.schema.json`, `examples/cards.json`, `test/presentation_loader_test.dart`
- [x] 3. Falhas do `gh`: sem permissão, desatualizado e dono não lido (tarefa 2) | atende: Acesso ao GitHub (comando da permissão, versão mínima, orientações de ausente e deslogado) | arquivos: `lib/core/gh.dart`, `test/core/gh_test.dart`
- [x] 4. Fila com teto extraída de `scanPrs`, sem mudar o comportamento (tarefa 3) | atende: Painel com fonte de cards (painel de PRs igual) | arquivos: `lib/core/paralelo.dart`, `lib/core/pr_scan.dart`
- [x] 5. Origem dos cards: validação das colunas e leitura do board (tarefa 3) | atende: Painel com fonte de cards (só cards da pessoa e das colunas acompanhadas), Regras configuráveis (coluna inexistente) | arquivos: `lib/core/github_cards.dart`, `test/core/fake_gh.dart`, `test/core/github_cards_test.dart`
- [x] 6. Origem das PRs de um card, pela issue (tarefa 3) | atende: Vínculo do card com as PRs (os quatro itens) | arquivos: `lib/core/github_card_prs.dart`, `test/core/fake_gh.dart`, `test/core/github_card_prs_test.dart`
- [x] 7. Situações e avaliação pelas regras (tarefa 4) | atende: Regras configuráveis (seis situações e motivo, erro ou aviso, situação sem regra) | arquivos: `lib/core/cards_regras.dart`, `test/core/cards_regras_test.dart`
- [x] 8. Montagem do kanban dos cards (tarefa 4) | atende: Painel com fonte de cards (três colunas, mensagem sem cards) | arquivos: `lib/core/cards_painel.dart`, `test/core/cards_painel_test.dart`
- [x] 9. Varredura dos cards, com falha isolada e teto de paralelismo (tarefa 4) | atende: Painel com fonte de cards (falha nas PRs de um card vai para "Para conferir") | arquivos: `lib/core/cards_scan.dart`, `test/core/cards_scan_test.dart`
- [x] 10. App: carregar, atualizar e recarregar o painel de cards (tarefa 5) | atende: Painel com fonte de cards (abrir, mover e recarregar, falha mantém os dados), Regras configuráveis (trocar a regra e recarregar, erro de coluna inexistente), Acesso ao GitHub (mensagens no painel) | arquivos: `lib/services/presentation_loader.dart`, `test/cards_fonte_test.dart`
- [x] 11. Terminal: `utas-scan cards` e recusa no `notify` (tarefa 6) | atende: Consulta dos cards no terminal (os quatro itens) | arquivos: `lib/core/utas_scan.dart`, `test/core/utas_scan_test.dart`
- [x] 12. Skill de exemplo com os modos automático, personalizado e os dois (tarefa 7) | atende: Skill de exemplo (três modos, sem Python no automático, três abas, arquivos separados, cópia configurada) | arquivos: `skills/pr-merge-check/SKILL.md`, `skills/pr-merge-check/tests/test_cards.py`
- [x] 13. README: fonte de cards, situações, regras, permissão, versão mínima e terminal (tarefa 8) | atende: Skill de exemplo (README documenta) | arquivos: `README.md`

### Observações

- Pre-flight: App (Flutter) ok (analyze limpo, 122 testes), Skills (Python) ok (17 testes), Skills de exemplo (Python) ok (20 testes)
- Review C1.1: sem problemas
- Verificação no terminal com um board real (só leitura): mesmos cards da leitura sem filtro, mesmo resultado do `cards.py`, erro certo para coluna inexistente
