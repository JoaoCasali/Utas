---
name: pr-merge-check
description: Panorama das PRs abertas do usuário, somente leitura. Mostra quais têm impeditivo para merge (rascunho, conflito, branch atrasada, CI falhando, mudanças pedidas, comentários não resolvidos), quais aguardam review e gera um painel aberto no Utas, com a conferência opcional dos cards de um board do GitHub Projects. Use quando o usuário perguntar como estão as PRs, o que falta para mergear, ou digitar /pr-merge-check.
---

# pr-merge-check

Panorama das PRs abertas do usuário. Somente leitura: não faz checkout, commit, push nem comenta em PR.

Esta é uma **skill de exemplo** do repositório do Utas. Ela mostra como uma skill gera um painel e o abre no Utas. Os caminhos abaixo são relativos à pasta desta skill (onde está este `SKILL.md`), referida como `<skill>`.

## Primeiro uso

Antes de rodar pela primeira vez, e sempre que o script avisar que a skill não está configurada, rode:

```bash
python <skill>/scripts/cards.py --check
```

- `CONFIGURADA`: siga para **Como rodar**.
- `PENDENTE: ...` (código 3): a skill ainda tem placeholders (`<ENTRE_SINAIS>`) no bloco **Configuração** do início de `<skill>/scripts/cards.py`. Configure com o usuário antes de rodar:
  1. Pergunte se ele usa um board do GitHub Projects para acompanhar os cards das PRs. Se não usar, troque `CARDS_ENABLED` por `False` e pronto: o painel sai só com as PRs.
  2. Se usar, troque `CARDS_ENABLED` por `True` e pergunte os demais valores, explicando cada um com o comentário que está acima dele no arquivo:
     - `ORG`: dono do board e dos repositórios;
     - `BOARD`: o número do board (o `N` de `github.com/orgs/<org>/projects/N`), como inteiro;
     - `COL_DEV`, `COL_REVIEW`, `COL_DONE`: os nomes exatos das colunas;
     - `REPOS`: os repositórios onde procurar branches;
     - `SPECS_DIR`: a pasta das specs que citam os cards;
     - `BOARD_TITLE`: o título do bloco no painel.

     Quando der, confirme os valores com o `gh` (`gh project list --owner <org>`, `gh project field-list <N> --owner <org>`) em vez de confiar na memória do usuário.
  3. Grave as respostas no lugar dos placeholders, sem mexer no resto do arquivo, e rode `--check` de novo até sair `CONFIGURADA`.
- Para abrir o painel no Utas, o script precisa achar o executável: pela variável `UTAS_EXE` (caminho do `utas.exe`) ou pelo comando `utas` no PATH. Se nenhum dos dois existir, ofereça configurar o `UTAS_EXE`. Sem ele, a skill funciona, mas só mostra o caminho do painel.

A configuração fica no próprio script da cópia instalada. Ela é do usuário e não volta para o repositório do Utas.

## Como rodar

```bash
python <skill>/scripts/daily.py --open --no-notify
```

Os comandos desta skill usam `python`, que é o certo no Windows (lá o `python3` abre a Microsoft Store). No macOS, troque por `python3`.

Gera o painel `~/.claude/pr-merge-check-reports/AAAA-MM-DD.json` e o `latest.json` (symlink, ou cópia no Windows quando o symlink não é permitido). Com `--open`, abre o painel no Utas: numa aba nova da janela já aberta ou numa janela nova. Sem o Utas, avisa como configurar e mostra o caminho do painel, sem falhar. Rodar de novo no mesmo dia recarrega a aba do painel. Os painéis com mais de 10 dias são apagados.

A notificação (sem `--no-notify`) usa o `terminal-notifier` no macOS e um toast do PowerShell no Windows. Clicar nela abre o painel no Utas:
- no macOS, pelo `-execute`, que precisa do Utas encontrado;
- no Windows, pelo endereço `utas:`, registrado uma vez com `scripts/registrar-protocolo.ps1` do repositório do Utas, depois de `flutter build windows --release`. Sem o registro, a notificação aparece sem ação de clique.

Para rodar todo dia, agende o `daily.py` (sem `--no-notify`) no agendador do sistema: launchd no macOS, Agendador de Tarefas no Windows.

Para o resumo no chat, leia o JSON de `python <skill>/scripts/scan.py` (campos `blockers`, `pending_checks`, `awaiting_review`). Não rode a varredura duas vezes sem necessidade: use o JSON para o resumo e o `daily.py` só para o painel, se o usuário quiser abrir.

Pontos que enganam:
- `merge_state: BLOCKED` com `REVIEW_REQUIRED` e sem blocker é a PR **aguardando aprovação**, não um problema.
- CI `pending` não é impeditivo; cite como "CI rodando".
- Se o `gh` falhar em uma PR, reporte a falha dela e siga com as outras.

## Cards do board (opcional)

Bloco separado no painel (`scripts/cards.py`), independente da parte das PRs: se ele falhar ou não estiver configurado, a parte das PRs sai igual. Só olha os cards do board `BOARD` atribuídos ao usuário e nas colunas `COL_DEV` ou `COL_REVIEW`. Para o JSON no chat: `python <skill>/scripts/cards.py` (campos `level`, `expected`, `reason`, `prs`).

Vínculo card → PRs: o primeiro link `github.com/<ORG>/<repo>/issues/N` no cabeçalho de `<SPECS_DIR>/*/pitch.md` dá o slug da spec. As branches candidatas são `feat|fix|chore/<slug>` mais as branches citadas entre crases nos `.md` da spec. As PRs vêm da busca `head:<branch>` na org.

Regras:
- PRs abertas todas em rascunho (ou só branch sem PR) → `COL_DEV`. Todas prontas → `COL_REVIEW`.
- PRs abertas em estados diferentes (uma rascunho, outra pronta) → erro, sem coluna esperada.
- `COL_REVIEW` sem PR nenhuma → erro (devia estar em `COL_DEV`).
- Todas mergeadas → aviso fraco: devia ir para `COL_DONE`.
- Sem pitch que cite o card, PR só fechada, ou sem branch/PR no GitHub (pode ser trabalho local) → aviso fraco, nunca erro.

Essas regras supõem um fluxo de spec → branch → PR → review. Se o do usuário for outro, adapte a função `evaluate` de `cards.py` com ele.

## Resposta

Em português, curta: quantas PRs, quais têm impeditivo e qual, e o caminho do painel. Um bloco por PR, nunca tabela, identificada por repositório + título (número só no fim). Se houver `conflict` ou `behind`, ou comentários não resolvidos, aponte o que falta resolver em cada PR. Se o CI falhou, diga se o check é de bot de review (pode ser achado do bot e não teste quebrado).

## Como referenciar PRs

Em toda mensagem ao usuário (relatório, lista de branches, pedido de confirmação, briefing de progresso), identifique a PR pelo **repositório e pelo título**, com o número só como complemento no fim. Ninguém decora números, então "#123" sozinho não diz nada. Formato: `api — Exporta o relatório mensal em CSV (#123)`. Na lista de branches com comentários, inclua também o nome da branch. Isso vale para o que você diz ao usuário; ao chamar `gh`, `git` e subagentes, o número continua sendo o identificador técnico.
