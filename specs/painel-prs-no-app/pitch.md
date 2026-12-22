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

O painel gerado tem o mesmo formato do painel da skill hoje: um bloco "PRs abertas" com as seções "Com impeditivo", "Prontas para merge" e "Aguardando review", e seções vazias são omitidas. Cada PR mostra o repositório, o título com o número, a branch e a base, e o link. As PRs com impeditivo mostram também as etiquetas do motivo. Sem nenhuma PR aberta, o bloco mostra "Nenhuma PR aberta.". O subtítulo mostra a data e a hora da última busca.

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

Se a leitura de uma PR falhar, ela aparece numa quarta seção, "Não consegui ler", com o erro, e as outras saem normalmente. Essa seção só aparece quando há alguma falha e não conta como impeditivo.

**Definição de pronto:**

- [ ] Abrir um JSON com a fonte de PRs mostra o painel com as PRs abertas, separadas nas três seções, com etiquetas só nas que têm impeditivo.
- [ ] Cada impeditivo listado acima aparece com a etiqueta certa, e uma PR aguardando aprovação cai em "Aguardando review", não em "Com impeditivo".
- [ ] Com dono na fonte, só aparecem as PRs dos repositórios dele.
- [ ] Sem PRs abertas, o bloco mostra "Nenhuma PR aberta.".
- [ ] Uma PR cuja leitura falha aparece na seção "Não consegui ler", com o erro, e as demais aparecem normalmente nas suas seções.
- [ ] Um JSON de painel com blocos prontos e sem fonte abre exatamente como hoje.
- [ ] Um JSON com fonte e blocos prontos ao mesmo tempo não abre, e o erro diz que o painel deve ter um ou outro.
- [ ] O JSON com a fonte não contém credenciais, e o mesmo arquivo funciona na máquina de outra pessoa com o GitHub CLI dela.

### 💼 Atualização automática

Enquanto a aba está aberta, o Utas refaz a busca a cada intervalo. O padrão é 15 minutos, e valores abaixo de 5 sobem para 5. O F5, o Ctrl+R e o botão de recarregar refazem a busca na hora e reiniciam a contagem. Uma busca não começa enquanto outra da mesma aba está em andamento. Fechar a aba para a atualização.

Ao lado do botão de recarregar, o painel mostra o intervalo em vigor, por exemplo "a cada 15 min". Se o JSON pedir menos que o mínimo, o texto mostra o mínimo ("a cada 5 min") com um pequeno ícone de alerta, e passar o mouse por cima explica: "O JSON pede 2 min; o mínimo é 5 min.". Os painéis sem fonte não se atualizam sozinhos e não mostram esse texto.

Se uma atualização falhar depois de já haver dados (sem internet, GitHub CLI deslogado), o painel continua mostrando a última busca boa. Um aviso traz o erro e o horário desses dados, e a próxima tentativa acontece no intervalo seguinte. Se a primeira busca falhar, a aba mostra o erro no lugar do painel. Para os dois casos mais comuns (GitHub CLI não instalado e não autenticado), a mensagem diz o que fazer.

**Definição de pronto:**

- [ ] Com a aba aberta, o painel se atualiza sozinho no intervalo configurado, e a hora no subtítulo muda.
- [ ] Sem intervalo no JSON, a atualização acontece a cada 15 minutos; com um valor abaixo de 5, a cada 5.
- [ ] F5, Ctrl+R e o botão de recarregar buscam de novo na hora.
- [ ] Desligar a internet depois da primeira busca mantém as PRs na tela, com um aviso do erro e do horário dos dados; religar faz a próxima atualização voltar ao normal.
- [ ] Sem o GitHub CLI instalado, ou com ele deslogado, a aba explica o problema e como resolver.
- [ ] Fechar a aba para as buscas dela.
- [ ] Ao lado do botão de recarregar aparece o intervalo em vigor ("a cada 15 min" sem intervalo no JSON).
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
R: Numa quarta seção, "Não consegui ler", que só aparece quando há falha. Ela não entra na contagem de impeditivos da notificação.

**P: O formato do JSON recusa um intervalo abaixo do mínimo?**
R: Não. O formato aceita qualquer valor a partir de 1 e diz na descrição que o mínimo é 5. O app ajusta o valor e mostra o alerta no cabeçalho.

**P: Como o painel mostra a periodicidade?**
R: Com um texto ao lado do botão de recarregar ("a cada 15 min"). Abaixo do mínimo, o texto mostra o mínimo com um ícone de alerta, e o mouse por cima explica o valor pedido e o mínimo.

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

**Formato da fonte.** Dentro do `"kind": "painel"`, o campo `source` vem no lugar de `blocks`. Por exemplo: `{"kind": "painel", "title": "PRs abertas", "source": {"type": "github-prs", "refreshMinutes": 15, "owner": "minha-org"}}`. O `type` é obrigatório e, por enquanto, só aceita `github-prs`. Um `type` desconhecido é erro de formato, com o campo citado, como os outros erros de `Painel.fromJson`. Os campos `refreshMinutes` (inteiro, padrão 15, mínimo 5) e `owner` (string) são opcionais. `source` e `blocks` são mutuamente exclusivos: exatamente um dos dois é obrigatório, e os dois juntos lançam `FormatException` citando os campos. O modelo guarda o valor pedido e o valor em vigor de `refreshMinutes`, para a interface saber se houve ajuste ao mínimo. Toda carga (timer, F5, reabrir) relê o arquivo e refaz a busca. O schema `schema/utas-painel.schema.json` ganha `source` (com `refreshMinutes` aceitando a partir de 1 e a descrição citando o mínimo de 5 que o app aplica) e troca `required: ["kind", "blocks"]` por um `oneOf` entre `blocks` e `source`.

**Regra em Dart puro.** A busca e a montagem do painel ficam numa biblioteca sem `import 'package:flutter/...'`, por exemplo em `lib/github/`, para servir ao app e ao executável de terminal:

- **Varredura:** porte de `scan()` de `skills/pr-merge-check/scripts/scan.py`. Usa `gh search prs --author @me --state open --limit 100 --json number,repository` (mais `--owner <owner>` quando houver dono), depois `gh pr view <n> -R <repo> --json number,title,url,isDraft,headRefName,baseRefName,mergeable,mergeStateStatus,reviewDecision,statusCheckRollup,comments` e a consulta GraphQL `reviewThreads(first:100)` para contar as threads não resolvidas.
- **Regras:** as de `classify_checks`, dos `blockers` e de `awaiting_review` portadas literalmente.
- **Montagem:** porte de `prs_block`/`pr_item`/`reasons`/`LABELS` de `skills/pr-merge-check/scripts/daily.py`, devolvendo um `Painel` de `lib/models/painel.dart` (ou o mapa que `Painel.fromJson` aceita).
- **Chamada ao `gh`:** fica atrás de uma interface injetável (`Future<String> run(List<String> args)`), para os testes simularem respostas sem rede.
- **Falha numa PR:** a falha do `gh pr view` ou do GraphQL numa PR vira um item de nível `error` com a mensagem, na seção "Não consegui ler", e fica fora da contagem de impeditivos do `notify`. Hoje o `scan.py` derruba a busca inteira nesse caso.

**Achar o `gh`.** No Windows, o PATH herdado basta. No macOS, um app aberto pelo Finder não herda o PATH do shell, então, se `gh` não estiver no PATH, procurar em `/opt/homebrew/bin/gh` e `/usr/local/bin/gh`. As mensagens de erro distinguem "não instalado" (executável não encontrado) de "não autenticado" (saída de `gh auth status` com código diferente de zero ou erro de autenticação no `stderr`).

**App.**

- **Carga:** `DocumentLoader.load` (`lib/services/presentation_loader.dart`) passa a reconhecer o painel com `source`. A carga lê o JSON e, se houver fonte, chama a varredura. O resultado continua sendo um `LoadedPainel`, que ganha a fonte e o horário da busca.
- **Aba:** em `lib/ui/home_page.dart`, `_PresentationTab` ganha um `Timer` periódico, criado quando a carga traz fonte e cancelado em `_closeTab` e em `dispose`. Também ganha um sinal de "busca em andamento", que impede duas buscas simultâneas. `_reload` refaz a busca e recria o timer.
- **Falha com dados anteriores:** `_load` hoje mantém o `loaded` anterior e põe o erro em `tab.error`, que `_buildPainel` mostra num `_Banner`. Esse caminho já serve, só precisa incluir no texto o horário dos dados.
- **Subtítulo:** o horário da busca vai no subtítulo do painel (`_Header` em `lib/ui/painel_view.dart`).
- **Periodicidade:** o `_Header` ganha, ao lado do `IconButton` de recarregar, um texto "a cada N min" com o intervalo em vigor, só em painel com fonte. Quando o valor pedido for menor que o mínimo, um `Icons.warning_amber` pequeno acompanha o texto, e um `Tooltip` envolve os dois com "O JSON pede X min; o mínimo é 5 min.".

**Pasta padrão.** A resolução da pasta fica na biblioteca pura, para o app e o executável de terminal concordarem:

- **Windows:** `<pasta do executável>\paineis`, a partir de `Platform.resolvedExecutable`. O `utas.exe` e o `utas-scan.exe` ficam na mesma pasta, `{app}`. Em Debug, a pasta fica dentro de `build/`, o que é aceitável.
- **macOS:** `$HOME/Library/Application Support/Utas/paineis`. O app roda sem sandbox, então esse é o caminho real.

O `openFiles` de `_pickFiles` (`lib/ui/home_page.dart`) recebe `initialDirectory` com essa pasta, criada antes com `Directory.create(recursive: true)`. O `{localappdata}\Programs\Utas` é gravável pelo usuário (instalação sem administrador). O `utas.iss` não precisa de `[UninstallDelete]` nem de `[Dirs]`.

**Executável de terminal.**

- **Entrada:** um `bin/utas_scan.dart` no mesmo pacote, compilado com `dart compile exe` para `utas-scan` (`utas-scan.exe` no Windows). Ele só importa a biblioteca pura e `dart:io`.
- **Subcomandos:**
  - `utas-scan prs [--owner X]` imprime o JSON da varredura em `stdout`, nos campos do `scan.py` atual: `repo`, `number`, `title`, `url`, `branch`, `base`, `mergeable`, `merge_state`, `review_decision`, `unresolved_threads`, `failed_checks`, `pending_checks`, `blockers`, `awaiting_review`. A entrada com falha ganha um campo `error`.
  - `utas-scan notify <painel.json>` lê a fonte do JSON, varre e notifica.
  - `utas-scan pasta` imprime o caminho da pasta padrão (e a cria).
- **Saída:** código diferente de zero em falha.
- **Notificação:**
  - Windows: porte de `notify`/`toast_xml` de `daily.py` (PowerShell com o XML do toast em variável de ambiente). O `launch` aponta para `utas:<caminho do JSON>`, com o percent-encoding de `utas_url` e só se `HKCU\Software\Classes\utas` existir.
  - macOS: porte de `mac_notifier_args` (`terminal-notifier` com `-execute "<Utas> <caminho>"`).
- **Instância única:** o executável não toca na porta de `lib/services/single_instance.dart`, que é do app gráfico.

**Build e instaladores.**

- **CI:** `.github/workflows/release.yml` ganha o `dart compile exe bin/utas_scan.dart` nos jobs `build-windows` e `build-macos`.
- **Windows:** `windows/installer/utas.iss` copia o `utas-scan.exe` para `{app}`, que já entra no PATH.
- **macOS:** o executável vai para `Utas.app/Contents/MacOS/utas-scan`, e o README ensina o symlink, como já faz com o `utas`. O `dart compile exe` gera só a arquitetura da máquina, então o CI compila o `utas-scan` num runner arm64 e num Intel (por exemplo, `macos-latest` e `macos-13`), junta os dois com `lipo -create` e confere com `lipo -archs`, como já faz com o app.

**Verificar no início da implementação**, antes do resto:

1. **Compilação a partir do pacote Flutter:** `dart compile exe bin/utas_scan.dart` precisa funcionar com o `pubspec.yaml` que depende do Flutter, desde que a entrada não importe nada do Flutter. Plano B: mover a biblioteca pura e a entrada para um pacote Dart separado no repositório (por exemplo, `packages/utas_core`), usado pelo app como dependência de caminho.
2. **Janelas de console piscando no Windows:** o app gráfico chamar o `gh` por `Process.run` pode abrir uma janela de console a cada chamada. Plano B: chamar o `gh` por um processo que não cria janela, por exemplo com `runInShell: false` e conferindo o comportamento, ou um auxiliar nativo com `CREATE_NO_WINDOW`. A busca só é aceita se não piscar nada.

**Skill de exemplo** (`skills/pr-merge-check/`).

- **Removidos:** `scripts/scan.py` e `scripts/daily.py`, com os testes deles em `tests/test_daily.py`.
- **Cards:** `scripts/cards.py` fica, com o bloco **Configuração** de placeholders, o `--check` e o fluxo "Primeiro uso" do `SKILL.md`. A montagem do bloco de cards (`cards_block`/`card_item`, hoje em `daily.py`) vai para o `cards.py`. Ele ganha um modo que grava um painel estático completo (`kind: painel`, `blocks` com o bloco de cards) num arquivo próprio, por exemplo `cards.json` na pasta padrão, reescrito inteiro a cada execução. Sem cards (`CARDS_ENABLED = False`), não grava nada e apaga o arquivo de destino se ele existir. Os testes de cards de `test_daily.py` vão para um teste próprio do `cards.py`.
- **Comandos novos no `SKILL.md`:**
  - descobrir a pasta com `utas-scan pasta` e criar nela o JSON com fonte (por exemplo, `prs.json`) se ele não existir;
  - com cards ligados, rodar o `cards.py` para gravar o `cards.json`;
  - abrir com `utas <prs.json>` ou, com cards, `utas <prs.json> <cards.json>` (a instância única já reaproveita e recarrega as abas abertas);
  - ler `utas-scan prs` para o resumo;
  - agendar só o `utas-scan notify <prs.json>`.
- **Mantidos:** a seção "Pontos que enganam" e as regras de resposta.
- **Fora do escopo:** a cópia local em `.claude/skills/pr-merge-check/`, que é do usuário.

**Testes.**

- **Dart:** a varredura com o `gh` simulado (cada impeditivo, aguardando review, CI pendente, falha numa PR, filtro por dono), a montagem do painel (seções omitidas, mensagem sem PRs, etiquetas só no impeditivo), o parse da `source` (padrão, mínimo, `type` desconhecido, `blocks` dispensado, fonte com `blocks` recusada), a periodicidade no cabeçalho (texto, ícone e tooltip só abaixo do mínimo, ausente sem fonte), a resolução da pasta padrão, o XML do toast e a codificação do endereço `utas:`.
- **Python:** só os testes do `cards.py` ficam, incluindo a gravação do `cards.json` como painel válido e a remoção do arquivo com os cards desligados.

### Arquivos Relevantes

| Arquivo | Contexto |
| ------- | -------- |
| `skills/pr-merge-check/scripts/scan.py` | Regra atual das PRs (impeditivos, CI, aguardando review), a ser portada e removida |
| `skills/pr-merge-check/scripts/daily.py` | Montagem do painel, rótulos, toast e notificação do macOS, a portar e remover |
| `skills/pr-merge-check/scripts/cards.py` | Conferência de cards opcional, que passa a gravar o próprio painel de cards |
| `skills/pr-merge-check/SKILL.md` | Skill de exemplo, reescrita para o novo fluxo, mantendo o "Primeiro uso" dos cards |
| `skills/pr-merge-check/tests/test_daily.py` | Testes em Python: os de cards migram, os demais servem de referência para os testes em Dart |
| `lib/models/painel.dart` | `Painel.fromJson`: passa a aceitar `source` e a dispensar `blocks` com ela |
| `lib/services/presentation_loader.dart` | `DocumentLoader.load` e `LoadedPainel`: carga com busca |
| `lib/ui/home_page.dart` | `_PresentationTab`, `_load`, `_reload`, `_closeTab`, `_buildPainel` (banner de erro) e `_pickFiles` (pasta inicial): timer, recarga e pasta padrão |
| `lib/ui/painel_view.dart` | `_Header` com subtítulo, botão de recarregar e, agora, o texto da periodicidade |
| `lib/services/utas_uri.dart` | Codificação do endereço `utas:` usada no clique da notificação |
| `lib/services/single_instance.dart` | Instância única do app gráfico, que o executável de terminal não deve usar |
| `lib/main.dart` | Entrada do app gráfico; não muda, a entrada nova é a do executável de terminal |
| `schema/utas-painel.schema.json` | Ganha `source`, exclusivo com `blocks` |
| `examples/painel.json` | Painel estático de exemplo; ganha a companhia de um exemplo com fonte |
| `pubspec.yaml` | Pacote onde entra `bin/utas_scan.dart` |
| `.github/workflows/release.yml` | Build do executável de terminal nos dois sistemas e checagem de arquitetura do macOS |
| `windows/installer/utas.iss` | Cópia do `utas-scan.exe` para a pasta do app, que já está no PATH; a desinstalação preserva a pasta `paineis` |
| `scripts/registrar-protocolo.ps1` | Registro do `utas:` em builds sem instalador, necessário para o clique no toast |
| `test/painel_view_test.dart`, `test/presentation_loader_test.dart`, `test/utas_uri_test.dart` | Testes existentes do painel, da carga e do endereço `utas:`, a estender |
| `README.md` | Documentação da fonte, do comando de terminal e do agendamento |
