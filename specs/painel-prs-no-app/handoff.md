# Handoff: Painel de PRs que se atualiza no Utas

## Estado na conclusão

Concluída.

O que foi entregue:

- **Busca no próprio app:** um JSON de painel com `source: {"type": "github-prs"}` faz o Utas buscar as PRs abertas pelo GitHub CLI e se atualizar sozinho a cada intervalo, com "a cada N min" no cabeçalho.
- **Regra num lugar só:** a regra das PRs está em Dart puro (`lib/core/`) e serve também ao novo executável `utas-scan` (`prs`, `notify`, `pasta`), que entra nos instaladores pelo CI.
- **Pasta padrão:** criada ao abrir o app, e o "Abrir JSON" começa nela.
- **Skill de exemplo:** perdeu o Python das PRs. Os cards continuam opcionais e vão para um painel próprio (`cards.py --write`).

Review em 2 rodadas:

- **C1.1:** a saída do `gh` era lida pela página de código do Windows, e os acentos dos títulos saíam trocados. Corrigido com UTF-8 no `Process.run` e conferido no `utas-scan prs`.
- **C1.2:** sem problemas.

Testes:

- **App:** `flutter analyze` sem avisos, `flutter test` com 91 ok.
- **Skills de exemplo:** ruff ok, pytest com 14 ok.
- **Regra portada:** o `utas-scan prs` devolveu o mesmo resultado que o `scan.py` local nas PRs abertas do usuário.

## Pendências

Nenhuma.

## A confirmar antes do merge

Nada. Nenhuma decisão ficou marcada como "a confirmar". Vale passar os olhos nas decisões `(fluxo)` do executar, abaixo:

- o título "Utas" e a variável `UTAS_TOAST` na notificação;
- `macos-15-intel` no lugar do `macos-13`;
- o título "Cards" no painel de cards sem configuração.

## Fluxo de ponta a ponta

1. **Primeiro uso da skill pr-merge-check:**
   - roda `utas-scan pasta` para descobrir a pasta padrão;
   - cria nela o `prs.json` com a fonte, perguntando se a pessoa quer filtrar por dono;
   - pergunta se ela usa um board e, se usar, configura o `cards.py`.
2. **Abrir o painel:** a skill roda `utas <pasta>/prs.json` (e, com cards, grava antes o `cards.json` com `cards.py --write` e abre os dois). A instância única reaproveita as abas abertas.
3. **Carga:** o Utas lê o JSON e, por ter `source`, chama o `gh`:
   - uma busca lista as PRs;
   - cada PR recebe um `pr view` e uma consulta GraphQL das threads;
   - a regra classifica cada uma, e o painel sai com as seções e a hora no subtítulo.
4. **Atualização:**
   - um timer da aba refaz a busca no intervalo;
   - F5, Ctrl+R ou o botão refazem na hora e reiniciam a contagem;
   - se uma atualização falha, os dados anteriores ficam, com um banner do erro e da hora;
   - fechar a aba cancela o timer.
5. **Resumo no chat:** a skill lê o `utas-scan prs`.
6. **Aviso diário:**
   - o agendador do sistema chama `utas-scan notify <pasta>/prs.json`;
   - ele busca e mostra a notificação com a contagem;
   - clicar na notificação abre o `prs.json` no Utas (no Windows, pelo endereço `utas:`).

## Verificação manual

Para subir o app em debug, use a skill `levantar-ambiente` com o JSON a testar. Para o executável, compile antes com `dart compile exe bin/utas_scan.dart -o build/utas-scan.exe`.

**Painel com fonte** (`examples/prs.json`, com o `gh` autenticado):

1. As PRs aparecem em "Com impeditivo", "Prontas para merge" e "Aguardando review", com etiquetas só nas que têm impeditivo. Confira uma PR com acento no título: o texto deve sair certo.
2. Uma PR que só espera aprovação cai em "Aguardando review". Uma com CI rodando não ganha etiqueta de impeditivo.
3. Copie o exemplo com `"owner": "<uma org sua>"`: só as PRs dessa org aparecem.
4. Com um `owner` sem PRs abertas, o bloco mostra "Nenhuma PR aberta.".
5. `examples/painel.json` (estático) abre como antes, sem "a cada N min".
6. Um JSON com `source` e `blocks` juntos mostra um erro que diz para usar um ou outro.
7. Abra o JSON da fonte num editor: não há token nem senha.

**Atualização automática:**

1. Sem intervalo no JSON, o cabeçalho mostra "a cada 15 min", sem ícone.
2. Com `"refreshMinutes": 2`, ele mostra "a cada 5 min" com o ícone de alerta. O mouse por cima mostra "O JSON pede 2 min; o mínimo é 5 min.".
3. Com `"refreshMinutes": 5`, espere 5 minutos: a hora do subtítulo muda sozinha.
4. F5, Ctrl+R e o botão de recarregar mudam a hora na hora.
5. Desligue a rede e aperte F5: as PRs continuam, com o banner "Não consegui atualizar: … Dados de HH:MM.". Religue e aperte F5: o banner some.
6. Rode `gh auth logout` (ou tire o `gh` do PATH) e abra uma aba nova com `prs.json`: aparece "Rode `gh auth login`" (ou "Instale o GitHub CLI…").
7. Feche a aba: nada mais é buscado (se quiser conferir, observe os processos `gh`).
8. **Windows Release:** num `flutter build windows --release`, abra o `prs.json` e aperte F5 algumas vezes. Nenhuma janela de console deve piscar. Que o Dart não cria janela é dedução, ainda não visto.

**Pasta padrão:**

1. Abra o Utas instalado: existe `<pasta de instalação>\paineis` (no macOS, `~/Library/Application Support/Utas/paineis`).
2. O botão "Abrir JSON" e o Ctrl+O abrem o seletor nessa pasta.
3. `utas-scan pasta` imprime o mesmo caminho.
4. **Windows:** ponha um JSON lá, reinstale por cima e desinstale. O arquivo deve continuar lá nos dois casos.
5. **macOS:** troque o app por uma versão nova. Os JSONs continuam.

**Comando de terminal:**

1. Depois de instalar, abra um terminal novo e rode `utas-scan prs`. Sai um JSON com uma entrada por PR e as chaves do antigo `scan.py`, sem Python na máquina.
2. A mesma PR tem os mesmos impeditivos no `utas-scan prs` e no painel.
3. `utas-scan notify <pasta>/prs.json` mostra "N PR(s) com impeditivo de M abertas". Clicar na notificação abre o JSON no Utas. No Windows, isso depende do `utas:` registrado pelo instalador ou pelo `scripts/registrar-protocolo.ps1`.
4. Com o `gh` deslogado, `utas-scan prs` sai com código 1 e uma mensagem clara, e o `notify` mostra uma notificação de falha.
5. Com o Utas aberto, rodar o `utas-scan` não abre janela nem mexe na janela aberta.
6. **macOS:** `utas-scan pasta` roda em Apple e em Intel. O `utas-scan` do app é um script que chama `utas-scan-arm64` ou `utas-scan-x86_64` (o binário universal da v1.1.0 falhava com "is not an AOT snapshot"). Só dá para conferir numa tag de teste do CI.

**Skill de exemplo** (rodar a partir de `skills/pr-merge-check/`, numa máquina sem Python, sem cards):

1. Na primeira vez, a skill cria o `prs.json` na pasta padrão, abre o painel e faz o resumo no chat.
2. Rodar de novo reaproveita a aba e não cria outro arquivo.
3. Com o board configurado, aparecem duas abas, PRs e cards, e o `cards.json` é regravado a cada execução.
4. O `prs.json` continua só com a fonte.
5. Com a conferência dos cards falhando (por exemplo, a org errada), a mensagem aparece no painel de cards, e o das PRs fica normal.
6. Com os cards desligados (`CARDS_ENABLED = False`), rodar a skill apaga o `cards.json`.
7. O `SKILL.md` explica o agendamento no launchd e no Agendador de Tarefas só com o `utas-scan notify`.

## Limitações conhecidas

- **Não visto rodando:** a ausência de janela de console no Windows Release, o toast e o clique, o instalador (ISCC) e o CI do macOS (universal com `lipo`). Tudo isso está na verificação manual acima.
- **Cópia local da skill:** `.claude/skills/pr-merge-check/` continua com `scan.py` e `daily.py` antigos. Ela é do usuário e ficou fora do escopo. Se ela for atualizada a partir do exemplo, os 11 avisos de ruff que ela tem hoje somem junto.
- **Cota da API:** cada busca faz cerca de duas consultas por PR (até 6 PRs ao mesmo tempo), e o intervalo mínimo de 5 minutos foi pensado para a cota do GitHub. Muitas abas com fonte abertas ao mesmo tempo somam as consultas.

## Decisões

- **2026-12-22 · implementar** — Modo de execução → autônomo. (usuário)
- **2026-12-22 · preflight** — O ruff já falhava em `.claude/skills` (11 avisos em `cards.py`, `daily.py` e `scan.py`, cópia local fora do Git); o fluxo segue tratando essas falhas como já existentes. (fluxo)
- **2026-12-22 · planejamento** — Subtarefas aprovadas pelo fluxo: 15 subtarefas, todas tiradas das tarefas 1 a 8 do `plan.md`, cobrindo toda a Definição de pronto do pitch; a ordem põe o formato (tarefa 3) antes do núcleo (tarefa 2), como pede o `.claude/projeto.md`. (fluxo)
- **2026-12-22 · planejamento** — O plano só cria a pasta padrão ao abrir o seletor, mas o pitch pede que ela exista "na primeira abertura do Utas" → a subtarefa 9 também chama `garantirPastaPadrao()` ao abrir o app, dentro da tarefa 4. (fluxo)
- **2026-12-22 · planejamento** — O teste do `utas-scan` chama uma função `run` com `gh` falso → a lógica dos subcomandos fica em `lib/core/utas_scan.dart`, e o `bin/utas_scan.dart` só repassa os argumentos, como o plano pede ("o `bin/` só faz o parse"). (fluxo)
- **2026-12-22 · executar** — A `PainelSource` fica em `Painel.source` e o `_Header` lê dela, em vez de `PainelView` receber um parâmetro `source` à parte (mesmo efeito, um caminho a menos para manter). (fluxo)
- **2026-12-22 · executar** — `macos-13` foi aposentado pelo GitHub; o job `scan-macos-intel` usa `macos-15-intel`. (fluxo)
- **2026-12-22 · executar** — A busca `gh search prs` pede também o campo `url`, para a PR ilegível ter link na seção "Não consegui ler". (fluxo)
- **2026-12-22 · executar** — O painel de cards sem configuração usa o título "Cards" (não o placeholder de `BOARD_TITLE`) na aba e no bloco. (fluxo)
- **2026-12-22 · executar** — `bin/utas_scan.dart` fixa `stdout`/`stderr` em UTF-8; sem isso o Windows usa a página de código local e estraga acentos de títulos de PR. (fluxo)
- **2026-12-22 · executar** — A notificação usa o título "Utas" (antes "pr-merge-check") e a variável `UTAS_TOAST` (antes `PRMC_TOAST`); `encontrarUtas` também procura o app ao lado do `utas-scan`. (fluxo)
- **2026-12-22 · executar** — A cópia instalada da skill em `.claude/skills/pr-merge-check` (fora do Git, do usuário) não foi tocada; só `skills/pr-merge-check` mudou. (fluxo)
- **2026-12-22 · implementar** — O executar rodou `git rm --cached` em `scan.py`, `daily.py` e `test_daily.py` (remoção já no índice), sem commit; HEAD inalterado → deixado como está, porque a remoção desses arquivos faz parte da subtarefa 13 e entra no commit de qualquer forma. (fluxo)
- **2026-12-22 · review C1.1** — O review devolveu "sem problemas" com uma suspeita de codificação no `ProcessGhRunner`; o `/implementar` confirmou rodando o `utas-scan prs` (acentos trocados) → bug aceito para correção: passar `stdoutEncoding: utf8, stderrEncoding: utf8` ao `Process.run` e cobrir com teste o que for testável. (fluxo)
- **2026-12-22 · review C1.2** — Rodada 2 sem problemas; o bug C1.1 (codificação da saída do `gh`) está corrigido e conferido pelo `/implementar` no `utas-scan prs` (nenhum acento trocado). (fluxo)
- **2026-12-22 · documentar** — O `dart compile exe` funcionou dentro do pacote Flutter (subtarefa 1) → o plano B (`packages/utas_core`) não foi usado; o pitch passou a descrever `lib/core/` e o `bin/` no próprio pacote. (fluxo)
- **2026-12-22 · commit** — As remoções de `scan.py`, `daily.py` e `test_daily.py`, que o executar deixou no índice, entraram no commit `ea7b988` ("Adiciona a chamada ao GitHub CLI…") em vez do commit dos cards; como o fluxo não usa `--amend` nem `rebase`, o histórico ficou assim e o desvio fica registrado aqui. Num squash merge isso não aparece. (fluxo)
- **2026-12-23 · ajustes após teste manual** — "a cada N min" passou para dentro do botão de recarregar, na borda direita; os blocos de PRs e de cards perderam o título repetido; as PRs são lidas em paralelo (com 23 PRs, a leitura em série levava cerca de 30 s). (usuário)
- **2026-12-23 · ajustes após teste manual** — Os cards se ligam às PRs pela issue no GitHub, e não mais só pelos pitches: sem a pasta das specs na máquina, nenhum card achava as PRs. O `cards.py` também passou a ler a saída do `gh` em UTF-8 (no Windows, "Revisão" chegava corrompido e a coluna sumia). (usuário)
- **2026-12-23 · ajustes após teste manual** — PRs e cards passaram a kanban (`"layout": "kanban"` no JSON de painel). Rascunho não tem coluna própria: fica em "Com impeditivo", em amarelo e com a etiqueta "em rascunho". (usuário)
