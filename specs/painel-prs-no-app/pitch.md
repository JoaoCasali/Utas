# Pitch: Painel de PRs que se atualiza no Utas

## 🧠 Problema

O painel de PRs abertas é uma foto. A skill pr-merge-check consulta o GitHub, grava um JSON e abre esse JSON no Utas. Depois disso, nada muda. Recarregar a aba só relê o mesmo arquivo. Para ver o estado novo de uma PR (o CI terminou, alguém aprovou, surgiu um conflito), é preciso pedir à IA ou rodar o script de novo.

A regra que decide se uma PR tem impeditivo está num script em Python que mora dentro da skill. Para usar, a pessoa precisa de Python instalado, e o Utas não consegue reaproveitar essa regra. Se o app ganhar a própria busca e o script continuar existindo, serão duas implementações da mesma regra, e elas vão divergir.

Os JSONs gerados também não têm lugar certo: cada skill grava onde quer, e o Utas não sabe onde procurá-los.

## 💡 Solução Proposta

O Utas passa a buscar sozinho as PRs abertas de quem o usa e monta o painel com elas. Um painel pode trazer uma **fonte** no lugar dos blocos. Ao abrir um JSON assim, o Utas consulta o GitHub, mostra o painel e repete a consulta a cada intervalo enquanto a aba estiver aberta. Ao lado do botão de recarregar, o painel mostra de quanto em quanto tempo ele se atualiza. Os painéis de hoje, com os blocos prontos, continuam abrindo como sempre.

O acesso ao GitHub usa o GitHub CLI já instalado e autenticado na máquina. Nenhuma senha ou token fica no JSON, então o mesmo arquivo serve para qualquer pessoa.

A regra das PRs passa a existir num lugar só, dentro do Utas. Junto com o app vem um comando de terminal que faz a mesma consulta sem abrir janela. Com ele, a skill faz o resumo no chat e o agendador do sistema faz o aviso diário.

O Utas ganha uma pasta padrão para os JSONs, onde as skills gravam e onde o "Abrir JSON" começa.

A skill de exemplo deixa de precisar de Python para as PRs. A conferência de cards continua nela, opcional: no primeiro uso ela pergunta se a pessoa usa um board e como ele funciona. Os cards ganham um painel próprio, separado do das PRs, e cada um abre na sua aba.

---

## 🧩 Principais Elementos

### 💼 Painel com fonte de PRs

O JSON de painel pode trazer uma fonte do tipo "PRs do GitHub" no lugar dos blocos prontos. Um painel tem uma fonte ou blocos prontos, nunca os dois: um JSON com os dois é recusado com erro de formato. Opcionalmente, ela traz o intervalo de atualização em minutos e o dono (org ou usuário) das PRs. Sem dono, entram todas as PRs abertas de quem está autenticado no GitHub CLI. Com dono, entram só as dos repositórios dele.

O painel gerado é um kanban de duas colunas: "Com impeditivo" e "Sem impeditivo", esta separada em "Prontas para merge" e "Aguardando review". As colunas aparecem mesmo vazias. Uma PR em rascunho fica em "Com impeditivo", em amarelo e com a etiqueta "em rascunho". Cada PR mostra o repositório, o título com o número, a branch e a base, e o link. As PRs com impeditivo mostram também as etiquetas do motivo. Sem nenhuma PR aberta, o bloco mostra "Nenhuma PR aberta.". O subtítulo mostra a data e a hora da última busca.

As regras são as da skill:

- **Impeditivos:**
  - rascunho;
  - conflito com a base;
  - branch desatualizada;
  - CI falhando, com o nome dos checks;
  - mudanças pedidas;
  - comentários de revisão não resolvidos, com a quantidade.
- **Aguardando review:** a PR sem impeditivo cuja revisão ainda não foi decidida. Não é um problema.
- **CI rodando:** não é impeditivo.

Se a leitura de uma PR falhar, ela aparece numa terceira coluna, "Não consegui ler", com o erro, e as outras saem normalmente. Essa coluna só aparece quando há alguma falha e não conta como impeditivo.

**Definição de pronto:**

- [ ] Abrir um JSON com a fonte de PRs mostra o painel com as PRs abertas, separadas nas duas colunas do kanban, com etiquetas só nas que têm algo a resolver.
- [ ] Cada impeditivo listado acima aparece com a etiqueta certa, e uma PR aguardando aprovação cai em "Aguardando review", não em "Com impeditivo".
- [ ] Com dono na fonte, só aparecem as PRs dos repositórios dele.
- [ ] Sem PRs abertas, o bloco mostra "Nenhuma PR aberta.".
- [ ] Uma PR cuja leitura falha aparece na coluna "Não consegui ler", com o erro, e as demais aparecem normalmente nas suas colunas.
- [ ] Um JSON de painel com blocos prontos e sem fonte abre exatamente como hoje.
- [ ] Um JSON com fonte e blocos prontos ao mesmo tempo não abre, e o erro diz que o painel deve ter um ou outro.
- [ ] O JSON com a fonte não contém credenciais, e o mesmo arquivo funciona na máquina de outra pessoa com o GitHub CLI dela.

### 💼 Atualização automática

Enquanto a aba está aberta, o Utas refaz a busca a cada intervalo. O padrão é 15 minutos, e valores abaixo de 5 sobem para 5. O F5, o Ctrl+R e o botão de recarregar refazem a busca na hora e reiniciam a contagem. Uma busca não começa enquanto outra da mesma aba está em andamento. Fechar a aba para a atualização.

O botão de recarregar fica à direita no cabeçalho e mostra, ao lado do ícone, o intervalo em vigor, por exemplo "a cada 15 min". Se o JSON pedir menos que o mínimo, o texto mostra o mínimo ("a cada 5 min") com um pequeno ícone de alerta, e passar o mouse por cima explica: "O JSON pede 2 min; o mínimo é 5 min.". Os painéis sem fonte não se atualizam sozinhos, e neles o botão diz "Recarregar".

Se uma atualização falhar depois de já haver dados (sem internet, GitHub CLI deslogado), o painel continua mostrando a última busca boa. Um aviso traz o erro e o horário desses dados, e a próxima tentativa acontece no intervalo seguinte. Se a primeira busca falhar, a aba mostra o erro no lugar do painel. Para os dois casos mais comuns (GitHub CLI não instalado e não autenticado), a mensagem diz o que fazer.

**Definição de pronto:**

- [ ] Com a aba aberta, o painel se atualiza sozinho no intervalo configurado, e a hora no subtítulo muda.
- [ ] Sem intervalo no JSON, a atualização acontece a cada 15 minutos; com um valor abaixo de 5, a cada 5.
- [ ] F5, Ctrl+R e o botão de recarregar buscam de novo na hora.
- [ ] Desligar a internet depois da primeira busca mantém as PRs na tela, com um aviso do erro e do horário dos dados; religar faz a próxima atualização voltar ao normal.
- [ ] Sem o GitHub CLI instalado, ou com ele deslogado, a aba explica o problema e como resolver.
- [ ] Fechar a aba para as buscas dela.
- [ ] No botão de recarregar, à direita do ícone, aparece o intervalo em vigor ("a cada 15 min" sem intervalo no JSON).
- [ ] Com um intervalo abaixo do mínimo no JSON, o texto mostra o mínimo com o ícone de alerta, e o mouse por cima mostra o valor pedido e o mínimo. Com um intervalo válido, não há ícone.
- [ ] Um painel sem fonte não mostra o intervalo.

### 💼 Pasta padrão dos painéis

O Utas tem uma pasta padrão para os JSONs:

- **Windows:** a pasta "paineis" dentro da pasta de instalação do Utas.
- **macOS:** a pasta "paineis" dentro do Application Support do Utas, na pasta do usuário. Lá a instalação é o próprio app, e atualizá-lo apagaria os JSONs.

O app cria a pasta quando ela não existe. "Abrir JSON" (botão e Ctrl+O) começa nela. As skills não precisam saber o caminho de cada sistema: o comando de terminal do Utas informa a pasta.

**Definição de pronto:**

- [ ] Na primeira abertura do Utas instalado, a pasta existe no lugar certo de cada sistema.
- [ ] O botão "Abrir JSON" e o Ctrl+O abrem a seleção de arquivos nessa pasta.
- [ ] O comando de terminal informa o caminho da pasta.
- [ ] No Windows, os JSONs da pasta continuam lá depois de instalar uma versão nova por cima e depois de desinstalar o Utas.
- [ ] No macOS, os JSONs da pasta continuam lá depois de trocar o app por uma versão nova.

### 💼 Comando de terminal do Utas

Um executável de terminal entregue junto com o Utas, nos instaladores de Windows e macOS, que usa a mesma regra do app sem abrir janela. Ele também informa a pasta padrão dos painéis. Ele tem duas funções de busca:

- **Consulta das PRs:** imprime no terminal o resultado da busca, com os mesmos campos que a skill usa hoje no resumo do chat (impeditivos, checks em andamento, se aguarda review), e aceita o mesmo filtro por dono.
- **Aviso:** recebe o caminho de um JSON com fonte de PRs, faz a busca com a configuração dele e mostra uma notificação do sistema ("N PR(s) com impeditivo de M abertas" ou "Nenhum impeditivo em M PR(s) abertas"). Clicar na notificação abre esse JSON no Utas. É o que o agendador do sistema chama para o aviso diário, com o app aberto ou fechado.

Se a busca falhar, o comando termina com erro e mensagem no terminal. No modo de aviso, a falha também vira notificação.

**Definição de pronto:**

- [ ] Depois de instalar o Utas, o comando funciona num terminal novo no Windows e no macOS, sem Python.
- [ ] A consulta imprime um JSON com uma entrada por PR aberta e os mesmos campos que a skill usa hoje.
- [ ] A regra de impeditivo é a mesma do painel: a mesma PR sai igual nos dois.
- [ ] O aviso mostra a notificação com a contagem, e clicar nela abre o JSON no Utas (no Windows, com o endereço `utas:` registrado pelo instalador).
- [ ] Com o GitHub CLI ausente ou deslogado, o comando termina com erro e mensagem clara, e no modo de aviso mostra uma notificação de falha.
- [ ] O comando não abre janela do Utas e não interfere na janela já aberta.

### 💼 Skill de exemplo no novo padrão

A pr-merge-check do repositório passa a usar o Utas para as PRs:

- **Painel:** no primeiro uso, ela cria na pasta padrão um JSON com a fonte de PRs (perguntando se a pessoa quer filtrar por dono) e o abre no Utas. Nas outras vezes, usa esse mesmo JSON.
- **Resumo no chat:** vem do comando de terminal.
- **Aviso diário:** a skill explica como agendar o comando no launchd (macOS) e no Agendador de Tarefas (Windows).

A conferência de cards continua no exemplo, opcional e em Python. No primeiro uso, a skill pergunta se a pessoa usa um board do GitHub Projects para acompanhar as PRs. Se usar, pergunta como ele é tratado (org, board, colunas, repositórios, pasta das specs) e grava a configuração. As regras de coluna certa e errada continuam as de hoje e podem ser adaptadas com a pessoa, como o exemplo já orienta.

Com os cards ligados, cada execução da skill grava na pasta padrão um JSON de painel próprio para os cards, separado do das PRs, e abre os dois no Utas, cada um na sua aba. No Utas, as PRs se atualizam sozinhas e os cards mostram o resultado da última execução da skill. O aviso diário fala só das PRs e não roda a conferência dos cards. Sem cards, a skill não grava o painel de cards, abre só a aba das PRs e não precisa de Python. Se a pessoa desligar os cards depois de já tê-los usado, o painel de cards antigo é apagado da pasta.

As regras de resposta e de como referenciar PRs continuam como estão.

**Definição de pronto:**

- [ ] A busca das PRs não tem mais script em Python na skill: o painel, o resumo e o aviso usam o Utas.
- [ ] Rodar a skill numa máquina sem Python e sem cards cria o JSON na pasta padrão (na primeira vez), abre o painel no Utas e faz o resumo no chat.
- [ ] Rodar de novo abre a mesma aba, sem criar outro arquivo.
- [ ] No primeiro uso, a skill pergunta se a pessoa usa board. Com a resposta "não", o painel sai só com as PRs. Com "sim", ela configura o board com a pessoa.
- [ ] Com cards configurados, rodar a skill grava o painel de cards na pasta padrão e abre duas abas no Utas: a das PRs, ao vivo, e a dos cards. Rodar de novo atualiza o mesmo arquivo de cards e reaproveita as duas abas.
- [ ] O JSON das PRs não recebe nada dos cards: continua só com a fonte.
- [ ] Uma falha na conferência dos cards vira mensagem no painel de cards e não afeta o das PRs.
- [ ] O aviso diário agendado não depende de Python nem dos cards.
- [ ] Desligar os cards e rodar a skill apaga o painel de cards da pasta.
- [ ] A skill explica como agendar o aviso diário nos dois sistemas.
- [ ] O README do Utas documenta a fonte de PRs, a pasta padrão e o comando de terminal.

---

## 🕳️ Tocas de Coelho

**P: A lógica fica na skill ou no app?**
R: No app. A regra das PRs passa a existir só no Utas. A skill e o agendador chamam o comando de terminal do Utas, e não um script próprio.

**P: Onde ficam as credenciais do GitHub?**
R: Com o GitHub CLI da máquina. O JSON nunca guarda token nem senha, porque é um arquivo que se copia, se versiona e se manda para os outros.

**P: Os painéis estáticos continuam aceitos?**
R: Sim. A fonte é opcional. Sem ela, o painel abre e recarrega como hoje.

**P: Um painel pode ter fonte e blocos prontos ao mesmo tempo?**
R: Não. O painel tem um ou outro, e um JSON com os dois é erro de formato. A mistura só existia para os cards conviverem com as PRs, e agora eles têm painel próprio.

**P: A conferência de cards entra no app?**
R: Não. É uma regra que depende do fluxo de cada pessoa. Ela continua na skill de exemplo, opcional e em Python, configurada com a pessoa no primeiro uso. Só quem liga os cards precisa de Python.

**P: Onde ficam os cards?**
R: Num JSON de painel próprio na pasta padrão, que a skill reescreve inteiro a cada execução. Com os cards ligados, a skill abre as duas abas, a das PRs e a dos cards.

**P: Os cards entram no aviso diário?**
R: Não. O agendador chama só o aviso das PRs. Os cards se atualizam quando a skill roda.

**P: O que acontece com o painel de cards quando a pessoa desliga os cards?**
R: A próxima execução da skill apaga o arquivo, para não sobrar um painel desatualizado na pasta.

**P: Onde aparece uma PR que não deu para ler?**
R: Numa terceira coluna, "Não consegui ler", que só aparece quando há falha. Ela não entra na contagem de impeditivos da notificação.

**P: O formato do JSON recusa um intervalo abaixo do mínimo?**
R: Não. O formato aceita qualquer valor a partir de 1 e diz na descrição que o mínimo é 5. O app ajusta o valor e mostra o alerta no cabeçalho.

**P: Como o painel mostra a periodicidade?**
R: Com um texto dentro do botão de recarregar, à direita do ícone ("a cada 15 min"). Abaixo do mínimo, o texto mostra o mínimo com um ícone de alerta, e o mouse por cima explica o valor pedido e o mínimo.

**P: Onde fica a pasta padrão dos JSONs?**
R: No Windows, dentro da pasta de instalação do Utas. O desinstalador só apaga os arquivos que instalou, então os JSONs sobrevivem a atualizar e a desinstalar. No macOS, no Application Support do Utas, porque lá a instalação é o próprio app e atualizá-lo apagaria os JSONs.

**P: O que o app faz com a pasta padrão?**
R: Cria a pasta se ela não existir e faz o "Abrir JSON" começar nela. A tela inicial não lista os JSONs.

**P: O aviso diário com o app fechado continua?**
R: Sim, pelo agendador do sistema chamando o comando de terminal do Utas, que faz a busca e mostra a notificação.

**P: O comando de terminal é uma opção do próprio Utas ou um executável à parte?**
R: Um executável à parte. O Utas é um app gráfico: no PowerShell ele não espera terminar, e a saída no terminal não é confiável. Um executável de terminal resolve isso, ao custo de mais um passo no build e nos instaladores.

**P: Como se chama o comando de terminal?**
R: `utas-scan`, com as funções `prs` (consulta), `notify` (aviso) e `pasta` (pasta padrão).

**P: O comando de terminal roda em Mac Apple e Intel?**
R: Sim. O CI gera as duas versões e junta num binário só, como já faz com o app.

**P: O que o F5 faz num painel com fonte?**
R: Refaz a busca na hora e reinicia a contagem do intervalo.

**P: Qual o intervalo?**
R: 15 minutos por padrão, com mínimo de 5, para não gastar a cota da API do GitHub. Cada busca faz cerca de duas consultas por PR, e o limite é de 5.000 por hora.

**P: Que filtros a fonte aceita?**
R: Só o dono (org ou usuário), opcional. Filtro por repositório fica de fora.

**P: O que acontece quando uma atualização falha?**
R: O painel mantém a última busca boa, avisa o erro e o horário dos dados e tenta de novo no intervalo seguinte. Sem dados anteriores, mostra o erro.

## 🔧 Detalhes Técnicos

**Formato da fonte.** Dentro do `"kind": "painel"`, o campo `source` vem no lugar de `blocks`. Por exemplo: `{"kind": "painel", "title": "PRs abertas", "source": {"type": "github-prs", "refreshMinutes": 15, "owner": "minha-org"}}` (`examples/prs.json` traz a versão mínima). O `type` é obrigatório e só aceita `github-prs`. Um `type` desconhecido lança `FormatException` citando `source.type`. Os campos `refreshMinutes` (inteiro, padrão 15, mínimo 5) e `owner` (string) são opcionais. `source` e `blocks` são mutuamente exclusivos. Os dois juntos lançam `FormatException('painel com source e blocks: use um ou outro')`, e nenhum dos dois continua erro. O modelo é `PainelSource` em `lib/models/painel.dart`, guardado em `Painel.source`. Ele tem `requestedMinutes` (o pedido), `refreshMinutes` (o valor em vigor), `owner` e `ajustadoAoMinimo`. Toda carga (timer, F5, reabrir) relê o arquivo e refaz a busca. O schema `schema/utas-painel.schema.json` tem `source` (com `refreshMinutes` a partir de 1 e a descrição citando o mínimo de 5 que o app aplica) e um `oneOf` entre `blocks` e `source`.

**Regra em Dart puro** (`lib/core/`, sem `import 'package:flutter/...'`, conferido por `test/core/pureza_test.dart`). Serve ao app e ao executável de terminal:

- **`gh.dart`:**
  - `abstract class GhRunner { Future<String> run(List<String> args); }`, injetável nos testes (`test/core/fake_gh.dart`).
  - `ProcessGhRunner` tenta os caminhos de `candidatosGh()` e chama `Process.run` com `stdoutEncoding`/`stderrEncoding` em UTF-8. Sem isso, o Windows decodifica pela página de código local e estraga os acentos.
  - `classificarFalhaGh()` transforma a falha em `GhNaoInstalado` ("Instale o GitHub CLI (https://cli.github.com)"), `GhNaoAutenticado` ("Rode `gh auth login`"; reconhecido por `auth login`, `not logged` ou `authentication` no `stderr`) ou `GhFalhou(stderr)`.
- **`pr_scan.dart`:**
  - `PrStatus`, com `toJson` nas chaves do antigo `scan.py` e o campo `error`.
  - `classifyChecks`.
  - `scanPrs(GhRunner, {String? owner})`:
    - lista as PRs com `gh search prs --author @me --state open --limit 100 --json number,repository,url` (mais `--owner`);
    - traz os detalhes de cada uma com `gh pr view <n> -R <repo> --json number,title,url,isDraft,headRefName,baseRefName,mergeable,mergeStateStatus,reviewDecision,statusCheckRollup,comments`;
    - conta as threads não resolvidas com a consulta GraphQL `reviewThreads(first:100)`;
    - lê até `maxPrsEmParalelo` (6) PRs ao mesmo tempo, com as duas consultas de cada uma juntas, e devolve na ordem da listagem.
  - As regras de impeditivo e de `awaiting_review` são as do `scan.py`, portadas literalmente.
  - A falha numa PR vira um `PrStatus` com `error`, título "PR #n" e sem `blockers`, e as outras seguem.
- **`prs_painel.dart`:** `prsBlocks`/`prItem`/`reasons`. Montam uma coluna (bloco) por situação: "Com impeditivo" e "Sem impeditivo" (seções "Prontas para merge" e "Aguardando review"), e mais "Não consegui ler" (nível `error`, erro na nota) quando há falha. O `DocumentLoader` usa `PainelLayout.kanban`; sem PRs, um bloco só diz "Nenhuma PR aberta.".
- **`pasta_padrao.dart`:** `pastaPadrao({exe, home, isMac})` e `garantirPastaPadrao()`.
- **`notificacao.dart`:** `toastXml`, `macNotifierArgs`, `encontrarUtas`, `protocoloRegistrado` e `notificar` (nunca lança).
- **`utas_scan.dart`:** `runUtasScan`, a lógica dos subcomandos do executável.

**Achar o `gh`.** No Windows, o PATH herdado. No macOS, também `/opt/homebrew/bin/gh` e `/usr/local/bin/gh`, porque um app aberto pelo Finder não herda o PATH do shell.

**App.**

- **Carga:** `DocumentLoader.load(path, {GhRunner? gh, DateTime Function()? now})` em `lib/services/presentation_loader.dart`. Com `source`, chama `scanPrs` e compõe o painel só com o bloco de PRs, com o título do JSON (ou "PRs abertas") e o subtítulo `dd/MM/yyyy HH:mm`. `LoadedPainel` expõe `source` e `fetchedAt`.
- **Aba** (`lib/ui/home_page.dart`):
  - `_PresentationTab` ganhou `Timer? refresh` e `busy`. O timer é recriado depois de cada carga com fonte, e F5, Ctrl+R e o botão passam por `_load`, o que reinicia a contagem.
  - Um `_load` com `busy` ligado é ignorado.
  - `_closeTab` e `dispose` cancelam os timers.
  - A `HomePage` recebe `GhRunner? gh`, para os testes.
- **Falha com dados anteriores:** o `loaded` anterior fica, e o banner diz "Não consegui atualizar: <erro>. Dados de HH:MM.". Na primeira busca, o erro (com a mensagem de ação) aparece no lugar do painel.
- **Periodicidade:** o `_Header` de `lib/ui/painel_view.dart` lê `painel.source`. O `_ReloadButton`, na borda direita, tem o ícone e "a cada N min" (ou "Recarregar", sem fonte). Com `ajustadoAoMinimo`, mostra também um `Icons.warning_amber` de 14 px, e o `Tooltip` "Recarregar (F5)" ganha a linha "O JSON pede X min; o mínimo é 5 min.".

**Pasta padrão.**

- **Windows:** `<pasta do executável>\paineis`, a partir de `Platform.resolvedExecutable`. O `utas.exe` e o `utas-scan.exe` ficam na mesma pasta, `{app}`. Em Debug, a pasta fica dentro de `build/`.
- **macOS:** `$HOME/Library/Application Support/Utas/paineis`.

O `lib/main.dart` cria a pasta ao abrir o app. O `openFiles` de `_pickFiles` recebe `initialDirectory: await garantirPastaPadrao()`. O `utas.iss` só ganhou um comentário: a pasta não é do instalador e sobrevive a reinstalar e desinstalar.

**Executável de terminal** (`bin/utas_scan.dart`, compilado com `dart compile exe` dentro do próprio pacote Flutter, sem precisar do pacote separado do plano B). Ele fixa `stdout` e `stderr` em UTF-8 e repassa os argumentos a `runUtasScan`.

- **`utas-scan prs [--owner X]`:** imprime a lista em JSON (`repo`, `number`, `title`, `url`, `branch`, `base`, `mergeable`, `merge_state`, `review_decision`, `unresolved_threads`, `failed_checks`, `pending_checks`, `blockers`, `awaiting_review` e, na falha, `error`). Sai com 0, ou com 1 e a mensagem no `stderr`.
- **`utas-scan notify <painel.json>`:** lê a `source` do JSON, varre e notifica "N PR(s) com impeditivo de M abertas" ou "Nenhum impeditivo em M PR(s) abertas". As PRs ilegíveis não contam como impeditivo, e a falha também vira notificação.
- **`utas-scan pasta`:** cria a pasta padrão e imprime o caminho.
- **Sem argumento ou com subcomando inválido:** mostra o uso e sai com 64.
- **Notificação:**
  - Windows: toast pelo PowerShell, com o XML na variável `UTAS_TOAST` e o título "Utas". O `launch="utas:<caminho codificado>"` só entra se `HKCU\Software\Classes\utas` existir.
  - macOS: `terminal-notifier`, com `-execute` só quando o Utas é encontrado (também ao lado do `utas-scan`).
- **Instância única:** o executável não usa `SingleInstance`.

**Build e instaladores** (`.github/workflows/release.yml`).

- **`build-windows`:** compila `build/windows/x64/runner/Release/utas-scan.exe` antes do ISCC. O curinga do `[Files]` do `utas.iss` já o leva para `{app}`.
- **Job `scan-macos-intel`** (`macos-15-intel`, porque o `macos-13` foi aposentado): compila `utas-scan-x86_64` e o envia como artefato.
- **`build-macos`:** compila o arm64, junta os dois com `lipo -create` em `Utas.app/Contents/MacOS/utas-scan` antes do DMG e confere com `lipo -archs`.

**Skill de exemplo** (`skills/pr-merge-check/`).

- **Removidos:** `scripts/scan.py`, `scripts/daily.py` e `tests/test_daily.py`.
- **`scripts/cards.py`:**
  - recebeu a montagem do bloco de cards;
  - liga o card às PRs pela issue no GitHub (`issue_prs`: as vinculadas e as que a citam, de responsáveis pelo card); os pitches de `SPECS_DIR` são um complemento opcional;
  - `--write <json>` (`write_painel`) grava um painel estático completo (`kind: painel`, `blocks` com as colunas de cards) reescrito inteiro, e uma falha da conferência vira `message` no bloco;
  - o painel é um kanban (`layout: kanban`) com "Coluna errada", "Para conferir" e "Coluna certa"; sem configuração, o título é "Cards";
  - com os cards desligados, não grava nada e apaga o arquivo de destino;
  - o `--check` continua.
  - Os testes estão em `tests/test_cards.py`.
- **`SKILL.md`:**
  - primeiro uso com `utas-scan pasta`, a criação de `prs.json` com a fonte (perguntando o dono) e a pergunta do board;
  - como rodar: `cards.py --write <pasta>/cards.json` quando houver cards, `utas <prs.json> [<cards.json>]` e `utas-scan prs` para o resumo;
  - aviso diário só com `utas-scan notify <prs.json>`, no launchd e no Agendador de Tarefas.
- **Fora do escopo:** a cópia local em `.claude/skills/pr-merge-check/`.

**Testes.**

- **Dart:**
  - em `test/core/`: `gh_test`, `pr_scan_test`, `prs_painel_test`, `pasta_padrao_test`, `notificacao_test`, `utas_scan_test` e `pureza_test`;
  - parse da fonte em `test/presentation_loader_test.dart`;
  - periodicidade em `test/painel_view_test.dart`;
  - abas, timer, F5, falhas e fechamento em `test/painel_fonte_test.dart`.
- **Python:** `skills/pr-merge-check/tests/test_cards.py`.

### Arquivos Relevantes

| Arquivo | Contexto |
| ------- | -------- |
| `lib/core/gh.dart` | `GhRunner`, `ProcessGhRunner` (UTF-8, localização do `gh`) e as falhas com mensagem de ação |
| `lib/core/pr_scan.dart` | `PrStatus`, `classifyChecks` e `scanPrs`: a regra das PRs |
| `lib/core/prs_painel.dart` | Montagem das colunas do kanban das PRs, com "Não consegui ler" |
| `lib/core/pasta_padrao.dart` | Pasta padrão por sistema |
| `lib/core/notificacao.dart` | Toast do Windows, `terminal-notifier` do macOS e o endereço `utas:` |
| `lib/core/utas_scan.dart` | Subcomandos `prs`, `notify` e `pasta` |
| `bin/utas_scan.dart` | Entrada do executável `utas-scan` |
| `lib/models/painel.dart` | `PainelSource` e a exclusividade entre `source` e `blocks` |
| `lib/services/presentation_loader.dart` | `DocumentLoader.load` com busca; `LoadedPainel` com `source` e `fetchedAt` |
| `lib/ui/home_page.dart` | Timer e `busy` por aba, banner com a hora dos dados, `_pickFiles` na pasta padrão |
| `lib/ui/painel_view.dart` | `_Header` com "a cada N min", ícone e tooltip |
| `lib/main.dart` | Cria a pasta padrão ao abrir o app |
| `lib/services/utas_uri.dart` | `pathFromUtasArg`, a volta do endereço `utas:` do clique na notificação |
| `schema/utas-painel.schema.json` | `source`, exclusiva com `blocks` (`oneOf`) |
| `examples/prs.json` | Painel com fonte de PRs, ao lado do estático `examples/painel.json` |
| `.github/workflows/release.yml` | `utas-scan` no Windows e universal no macOS (`scan-macos-intel` + `lipo`) |
| `windows/installer/utas.iss` | Copia o `utas-scan.exe` pelo curinga; a pasta `paineis` não é do instalador |
| `skills/pr-merge-check/scripts/cards.py` | Conferência de cards opcional, com `--write` do painel de cards |
| `skills/pr-merge-check/SKILL.md` | Skill de exemplo no novo fluxo |
| `skills/pr-merge-check/tests/test_cards.py` | Testes dos cards |
| `test/core/`, `test/painel_fonte_test.dart`, `test/painel_view_test.dart`, `test/presentation_loader_test.dart` | Testes da regra, da carga, do cabeçalho e das abas |
| `README.md` | Fonte de PRs, pasta padrão, `utas-scan` e agendamento |
