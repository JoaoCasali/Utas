---
name: pr-merge-check
description: Panorama das PRs abertas do usuário, somente leitura. Mostra quais têm impeditivo para merge (rascunho, conflito, branch atrasada, CI falhando, mudanças pedidas, comentários não resolvidos), quais aguardam review e mantém um painel que se atualiza sozinho no Utas, com a conferência opcional dos cards de um board do GitHub Projects. Use quando o usuário perguntar como estão as PRs, o que falta para mergear, ou digitar /pr-merge-check.
---

# pr-merge-check

Panorama das PRs abertas do usuário. Somente leitura: não faz checkout, commit, push nem comenta em PR.

Esta é uma **skill de exemplo** do repositório do Utas. As PRs não passam por script desta skill: o próprio Utas busca e atualiza o painel (JSON com `source`), e o comando de terminal `utas-scan` dá o resumo e o aviso diário. A skill só prepara os JSONs, abre o painel e, se o usuário quiser, mantém o painel dos cards (`scripts/cards.py`, em Python). Os caminhos abaixo são relativos à pasta desta skill (onde está este `SKILL.md`), referida como `<skill>`.

Requisitos: o Utas instalado (o instalador põe o `utas` e o `utas-scan` no PATH) e o GitHub CLI (`gh`) instalado e autenticado.

## Primeiro uso

1. Descubra a pasta padrão dos JSONs, que o comando cria se faltar:

   ```bash
   utas-scan pasta
   ```

   Chamada `<pasta>` daqui em diante.
2. Crie `<pasta>/prs.json` se ele ainda não existir. Pergunte ao usuário se quer só as PRs de um dono (organização ou usuário); se sim, ponha o nome em `owner`:

   ```json
   {
     "kind": "painel",
     "title": "PRs abertas",
     "source": { "type": "github-prs", "owner": "minha-org" }
   }
   ```

   Sem filtro, omita `owner`. O Utas atualiza esse painel sozinho (padrão de 15 min; `refreshMinutes` muda, com mínimo de 5).
3. Pergunte se ele usa um board do GitHub Projects para acompanhar os cards das PRs. Se usar, rode:

   ```bash
   python <skill>/scripts/cards.py --check
   ```

   - `CONFIGURADA`: siga para **Como rodar**.
   - `PENDENTE: ...` (código 3): a skill ainda tem placeholders (`<ENTRE_SINAIS>`) no bloco **Configuração** do início de `<skill>/scripts/cards.py`. Configure com o usuário antes de rodar:
     1. Troque `CARDS_ENABLED` por `True` e pergunte os demais valores, explicando cada um com o comentário que está acima dele no arquivo:
        - `ORG`: dono do board e dos repositórios;
        - `BOARD`: o número do board (o `N` de `github.com/orgs/<org>/projects/N`), como inteiro;
        - `COL_DEV`, `COL_REVIEW`, `COL_DONE`: os nomes exatos das colunas;
        - `REPOS`: os repositórios onde procurar branches;
        - `SPECS_DIR`: opcional, a pasta das specs que citam os cards (`""` se não houver);
        - `BOARD_TITLE`: o título do painel de cards.

        Quando der, confirme os valores com o `gh` (`gh project list --owner <org>`, `gh project field-list <N> --owner <org>`) em vez de confiar na memória do usuário.
     2. Grave as respostas no lugar dos placeholders, sem mexer no resto do arquivo, e rode `--check` de novo até sair `CONFIGURADA`.

   Se ele não usar board, troque `CARDS_ENABLED` por `False` e pronto: só o painel de PRs é aberto.

A configuração dos cards fica no próprio script da cópia instalada. Ela é do usuário e não volta para o repositório do Utas.

## Como rodar

Os comandos desta skill usam `python`, que é o certo no Windows (lá o `python3` abre a Microsoft Store). No macOS, troque por `python3`.

Sem cards:

```bash
utas <pasta>/prs.json
```

Com cards, grave o painel deles e abra os dois (duas abas):

```bash
python <skill>/scripts/cards.py --write <pasta>/cards.json
utas <pasta>/prs.json <pasta>/cards.json
```

O `--write` reescreve o `cards.json` inteiro a cada vez. A falha da conferência vira uma mensagem no painel de cards, sem derrubar nada. Com `CARDS_ENABLED = False` ele não grava e apaga o `cards.json` se existir. O `prs.json` nunca recebe nada dos cards. Rodar de novo recarrega as mesmas abas, sem abrir outras. O painel das PRs se atualiza sozinho; o dos cards só muda quando o `--write` roda de novo.

Para o resumo no chat, leia o JSON de `utas-scan prs` (campos `blockers`, `pending_checks`, `awaiting_review`; `error` quando a PR não pôde ser lida). Não rode a varredura duas vezes sem necessidade.

Para o aviso diário, agende só `utas-scan notify <pasta>/prs.json`, sem Python nem cards:
- macOS: um agente do launchd (`~/Library/LaunchAgents`) com o `utas-scan` do app (`/Applications/Utas.app/Contents/MacOS/utas-scan`, ou o link `utas-scan` no PATH) e `StartCalendarInterval`. O clique na notificação usa o `terminal-notifier` e precisa do Utas encontrado (variável `UTAS_EXE` ou `utas` no PATH);
- Windows: uma tarefa no Agendador de Tarefas que roda `utas-scan notify <pasta>\prs.json` todo dia. O clique na notificação abre o painel pelo endereço `utas:`, que o instalador registra.

Pontos que enganam:
- `merge_state: BLOCKED` com `REVIEW_REQUIRED` e sem blocker é a PR **aguardando aprovação**, não um problema.
- CI `pending` não é impeditivo; cite como "CI rodando".
- Se o `gh` falhar em uma PR, reporte a falha dela e siga com as outras.

## Cards do board (opcional)

Painel próprio em kanban (`cards.json`, gerado por `scripts/cards.py --write`; colunas "Coluna errada", "Para conferir" e "Coluna certa"), independente do das PRs: se a conferência falhar ou não estiver configurada, o painel de PRs continua igual. Só olha os cards do board `BOARD` atribuídos ao usuário e nas colunas `COL_DEV` ou `COL_REVIEW`. Para o JSON no chat: `python <skill>/scripts/cards.py` (campos `level`, `expected`, `reason`, `prs`).

Vínculo card → PRs: as PRs vinculadas à issue do card no GitHub e as que a citam (na descrição ou num comentário), destas só as de quem é responsável pelo card. Por isso, ponha o link da issue na descrição de cada PR.

Complemento opcional pelas specs (`SPECS_DIR`; `""` desliga): o primeiro link `github.com/<ORG>/<repo>/issues/N` no cabeçalho de `<SPECS_DIR>/*/pitch.md` dá o slug da spec. As branches candidatas são `feat|fix|chore/<slug>` mais as branches citadas entre crases nos `.md` da spec. As PRs vêm da busca `head:<branch>` na org.

Regras:
- PRs abertas todas em rascunho (ou só branch sem PR) → `COL_DEV`. Todas prontas → `COL_REVIEW`.
- PRs abertas em estados diferentes (uma rascunho, outra pronta) → erro, sem coluna esperada.
- `COL_REVIEW` sem PR nenhuma → erro (devia estar em `COL_DEV`).
- Todas mergeadas → aviso fraco: devia ir para `COL_DONE`.
- Sem PR nem pitch que cite o card, PR só fechada, ou sem branch/PR no GitHub (pode ser trabalho local) → aviso fraco, nunca erro.

Essas regras supõem um fluxo de spec → branch → PR → review. Se o do usuário for outro, adapte a função `evaluate` de `cards.py` com ele.

## Resposta

Em português, curta: quantas PRs, quais têm impeditivo e qual, e o caminho do painel. Um bloco por PR, nunca tabela, identificada por repositório + título (número só no fim). Se houver `conflict` ou `behind`, ou comentários não resolvidos, aponte o que falta resolver em cada PR. Se o CI falhou, diga se o check é de bot de review (pode ser achado do bot e não teste quebrado).

## Como referenciar PRs

Em toda mensagem ao usuário (relatório, lista de branches, pedido de confirmação, briefing de progresso), identifique a PR pelo **repositório e pelo título**, com o número só como complemento no fim. Ninguém decora números, então "#123" sozinho não diz nada. Formato: `api — Exporta o relatório mensal em CSV (#123)`. Na lista de branches com comentários, inclua também o nome da branch. Isso vale para o que você diz ao usuário; ao chamar `gh`, `git` e subagentes, o número continua sendo o identificador técnico.
