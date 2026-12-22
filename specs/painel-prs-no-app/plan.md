# Plano: Painel de PRs que se atualiza no Utas

## Contexto

Spec: `specs/painel-prs-no-app/pitch.md`.

Hoje o painel de PRs é uma foto. A skill pr-merge-check roda `scan.py` e `daily.py` (Python), grava um JSON e o abre no Utas. O F5 só relê o arquivo.

Esta entrega leva a regra das PRs para o Utas, em Dart puro:

- **Fonte no painel:** um painel pode trazer `source: {type: "github-prs"}`. O app busca as PRs pelo `gh` e se atualiza sozinho. O mesmo código vira o executável de terminal `utas-scan` (`prs`, `notify`, `pasta`), usado pela skill e pelo agendador.
- **Pasta padrão dos JSONs:** no Windows, `<instalação>\paineis`; no macOS, `~/Library/Application Support/Utas/paineis`.
- **Skill de exemplo:** perde o Python das PRs. Mantém os cards, opcionais e em Python, num painel próprio (`cards.json`), aberto numa aba separada da das PRs.

## Branch

- Nome: `feat/painel-prs-no-app`
- Base: `main`

## Decisões de desenho (dentro do que o pitch fixa)

- **Biblioteca pura em `lib/core/`**, sem nenhum `import 'package:flutter/...'`. `lib/models/painel.dart` e `lib/services/utas_uri.dart` já são puros e entram nela por import. Um teste confere a pureza: varre `lib/core/` e falha se achar import de Flutter.
- **`gh` atrás de interface:** `abstract class GhRunner { Future<String> run(List<String> args); }`. A implementação `ProcessGhRunner` faz três coisas:
  - **Localiza o `gh`:** no PATH; no macOS, também em `/opt/homebrew/bin/gh` e `/usr/local/bin/gh`.
  - **Classifica as falhas:** executável ausente lança `GhNaoInstalado`. Código diferente de zero com `auth login`, `not logged` ou `authentication` no `stderr` lança `GhNaoAutenticado`. O resto lança `GhFalhou(stderr)`.
  - **Dá as mensagens de ação:** "Instale o GitHub CLI (https://cli.github.com)" e "Rode `gh auth login`".
- **Modelo da varredura:** `PrStatus` espelha o JSON de `scan.py` (`repo`, `number`, `title`, `url`, `branch`, `base`, `mergeable`, `merge_state`, `review_decision`, `unresolved_threads`, `failed_checks`, `pending_checks`, `blockers`, `awaiting_review`) e ganha `error` (String?).
  - **Falha numa PR:** `gh pr view` ou GraphQL com erro viram um `PrStatus` com `error`, título "PR #n" e `blockers` vazio.
  - **No painel:** essa PR entra numa seção "Não consegui ler" (nível `error`), com o erro em `note`.
  - **No terminal:** o `utas-scan prs` imprime a mesma entrada, com `error`.
- **Painel com fonte:**
  - **Modelo:** `Painel.fromJson` aceita `source` ou `blocks`, exclusivos: os dois juntos lançam `FormatException('painel com source e blocks: use um ou outro')`, e nenhum dos dois continua erro. `PainelSource { type, requestedMinutes?, refreshMinutes (em vigor: padrão 15, mínimo 5), owner? }`, com `bool get ajustadoAoMinimo`. Um `type` diferente de `github-prs` lança `FormatException('source.type desconhecido: ...')`.
  - **Composição:** o painel final tem só o bloco de PRs. O título é o do JSON, ou "PRs abertas"; o subtítulo é `dd/MM/yyyy HH:mm` da busca.
  - **Periodicidade no cabeçalho:** `PainelView` recebe a `PainelSource` (ou nulo). O `_Header` mostra, antes do `IconButton` de recarregar, o texto "a cada N min" (`AppColors.textMuted`). Com `ajustadoAoMinimo`, acrescenta um `Icons.warning_amber` de 14 px e envolve os dois num `Tooltip` "O JSON pede X min; o mínimo é 5 min.". Sem fonte, nada aparece.
- **Carga:** `DocumentLoader.load(path, {GhRunner? gh, DateTime Function()? now})`. Com `source`, chama `scanPrs` e compõe.
  - **Primeira busca:** se falhar, a exceção sobe e cai no caminho atual de `_load`: sem `loaded`, a tela mostra o erro.
  - **Atualização:** se falhar, `_load` já mantém o `loaded` anterior e põe o erro em `tab.error`. O texto passa a dizer "Não consegui atualizar: <erro>. Dados de HH:MM."
- **Timer por aba:** `_PresentationTab` ganha `Timer? refresh` e `bool busy`.
  - Depois de cada carga com fonte, o timer é recriado com `refreshMinutes`; o F5 passa por `_load` e reinicia a contagem.
  - Se `busy` estiver ligado, um novo `_load` dessa aba é ignorado.
  - `_closeTab` e `dispose` cancelam os timers.
  - A `HomePage` recebe `GhRunner? gh`, para os testes.
- **Pasta padrão** (`lib/core/pasta_padrao.dart`): `pastaPadrao({String? exe, String? home, bool? isMac})`, testável.
  - **Windows/Linux:** `p.join(p.dirname(exe ?? Platform.resolvedExecutable), 'paineis')`.
  - **macOS:** `p.join(home, 'Library', 'Application Support', 'Utas', 'paineis')`.
  - **Criação:** `garantirPastaPadrao()` cria a pasta (`recursive: true`).
  - **No app:** `_pickFiles` passa `initialDirectory`.
- **Notificação** (`lib/core/notificacao.dart`), porte de `daily.py`:
  - `toastXml(msg, path, registrado)` com `htmlEscape` e `launch="utas:<Uri.encodeComponent(abs)>"`;
  - `macNotifierArgs`;
  - `protocoloRegistrado()` via `reg query HKCU\Software\Classes\utas`;
  - `notificar()`, que nunca lança exceção.
  - O endereço `utas:` usa `Uri.encodeComponent`, compatível com o `pathFromUtasArg` existente (teste de ida e volta).
- **`utas-scan`** (`bin/utas_scan.dart`):
  - `prs [--owner X]` imprime o JSON da lista em `stdout`, com `exit 0` (ou `1` com a mensagem no `stderr`);
  - `notify <painel.json>` lê a `source` do JSON (`owner`), varre e notifica, inclusive a falha;
  - `pasta` cria a pasta e imprime o caminho;
  - sem argumento ou com subcomando inválido, mostra o uso e sai com `exit 64`.

  O executável não usa `SingleInstance`. A busca em si fica em `lib/core/`, e o `bin/` só faz o parse dos argumentos.
- **Cards na skill:** a montagem do bloco (`cards_block`/`card_item`, hoje em `daily.py`) vai para `cards.py`, que ganha `--write <json>`.
  - **Gravação:** escreve um painel estático completo (`{"kind": "painel", "title": BOARD_TITLE, "subtitle": <data e hora>, "blocks": [<bloco de cards>]}`) no caminho dado, reescrito inteiro. Não lê nem toca o `prs.json`.
  - **Falha da conferência:** vira o bloco com `message`, e o arquivo é gravado mesmo assim.
  - **Cards desligados:** não grava nada, apaga o arquivo de destino se ele existir e sai com código 0.

## Tarefas

### 1. Verificações iniciais (antes do resto)

- **`dart compile exe` dentro do pacote Flutter:** criar um `bin/utas_scan.dart` mínimo que importa `lib/models/painel.dart` e roda `dart compile exe bin/utas_scan.dart -o build/utas-scan.exe`. Se falhar, aplicar o plano B do pitch: `packages/utas_core` como dependência de caminho, e ajustar os caminhos deste plano.
- **Console piscando:** num build Release (`flutter build windows --release`), um botão temporário (ou o próprio carregador da tarefa 4) chama `Process.run('gh', ['--version'])` e confere a olho se alguma janela pisca. Se piscar, aplicar o plano B do pitch antes de seguir.
- Registrar os dois resultados no Andamento.

### 2. Núcleo puro: `gh`, varredura e painel de PRs

- `lib/core/gh.dart`: `GhRunner`, `ProcessGhRunner`, as exceções e a localização do `gh`.
- `lib/core/pr_scan.dart`: `PrStatus` (com `toJson` nos nomes do `scan.py`), `classifyChecks`, `scanPrs(GhRunner, {String? owner})`.
  - **Busca:** `search prs --author @me --state open --limit 100 --json number,repository`, mais `--owner` quando houver.
  - **Detalhes:** `pr view ... --json <campos do scan.py>`.
  - **Threads:** a mesma query `THREADS` do `scan.py`.
  - **Regras:** as de `skills/pr-merge-check/scripts/scan.py:20-56`, portadas literalmente.
- `lib/core/prs_painel.dart`: porte de `LABELS`, `reasons`, `pr_item` e `prs_block` de `skills/pr-merge-check/scripts/daily.py:13-77`, mais a seção "Não consegui ler". A saída é um mapa que `PainelBlock.fromJson` aceita.
- `test/core/pr_scan_test.dart`: `GhRunner` falso que responde por argumento.
  - Cada impeditivo (draft, conflito por `CONFLICTING` e por `DIRTY`, behind, CI falhando, changes requested, threads).
  - `BLOCKED` + `REVIEW_REQUIRED` sem blocker → `awaiting_review`.
  - CI pendente não bloqueia.
  - `--owner` repassado.
  - Falha numa PR não derruba as outras.
  - `toJson` com as chaves do `scan.py`.
- `test/core/prs_painel_test.dart`: três seções, etiquetas só no impeditivo, seção vazia omitida, "Nenhuma PR aberta.", seção de erro. Reaproveitar os casos de `skills/pr-merge-check/tests/test_daily.py:48-78`.
- `test/core/pureza_test.dart`: nenhum arquivo de `lib/core/` importa Flutter.

### 3. Formato: fonte no painel

- `lib/models/painel.dart`: `PainelSource` (com valor pedido e em vigor), `Painel.source`, exclusividade entre `source` e `blocks`.
- `schema/utas-painel.schema.json`: `source` (`type` const `github-prs`, `refreshMinutes` inteiro ≥ 1, com a descrição dizendo que o app aplica o mínimo de 5, `owner` string). O `required` vira `oneOf [blocks | source]`, que já recusa os dois juntos.
- `examples/prs.json` (novo): `{"kind":"painel","title":"PRs abertas","source":{"type":"github-prs"}}`.
- Testes em `test/presentation_loader_test.dart` (parse): padrão 15 sem ajuste; valor 2 vira 5 com `ajustadoAoMinimo`; `type` desconhecido gera erro com o campo; fonte sem `blocks` é válida; fonte com `blocks` é erro; sem fonte e sem `blocks` continua erro.

### 4. Carga com busca e atualização nas abas

- `lib/services/presentation_loader.dart`: `DocumentLoader.load` com `gh`/`now` injetáveis. `LoadedPainel` ganha `source` e `fetchedAt`, e traz o painel com o bloco de PRs.
- `lib/ui/painel_view.dart`: periodicidade no `_Header` (texto, ícone e tooltip), recebendo a `source` da carga.
- `lib/ui/home_page.dart`:
  - **Aba:** timer e `busy` em `_PresentationTab`; `_load` recria o timer; cancelamento em `_closeTab` e `dispose`.
  - **Mensagem de falha:** passa a citar o horário dos dados.
  - **Abrir JSON:** `_pickFiles` com `initialDirectory: await garantirPastaPadrao()`.
  - **Injeção:** a `HomePage` recebe `gh` e repassa ao carregador.
- `lib/core/pasta_padrao.dart` e `test/core/pasta_padrao_test.dart` (Windows e macOS por parâmetro).
- Testes de widget em `test/widget_test.dart` ou num novo `test/painel_fonte_test.dart`, com `tester.runAsync` para o IO:
  - abrir `prs.json` com `gh` falso mostra as PRs e o subtítulo com a hora;
  - o cabeçalho mostra "a cada 15 min" sem ícone; com `refreshMinutes: 2`, mostra "a cada 5 min" com o ícone, e o tooltip traz o valor pedido e o mínimo; um painel estático não mostra o texto;
  - F5 chama o `gh` de novo;
  - o timer dispara a busca (usar `refreshMinutes` com relógio falso, ou expor o intervalo para o teste);
  - com o `gh` falhando na segunda busca, os dados continuam e o banner cita a hora;
  - com o `gh` falhando na primeira, aparece a mensagem de ação;
  - fechar a aba cancela o timer (nenhuma chamada nova).

### 5. Executável `utas-scan` e notificação

- `bin/utas_scan.dart`: os subcomandos e os códigos de saída das decisões.
- `lib/core/notificacao.dart`: porte de `toast_xml`, `mac_notifier_args` e `notify` (`daily.py:178-221`).
- `test/core/notificacao_test.dart`: `launch` só com o protocolo registrado; codificação de espaço e acento com ida e volta por `pathFromUtasArg`; `-execute` só com o Utas encontrado.
- `test/core/utas_scan_test.dart`: chamar a função `main`/`run` do executável com `GhRunner` falso e `IOSink` capturado. Conferir `prs` (JSON válido), `pasta` e uso inválido (código 64).

### 6. Build e instaladores

- `.github/workflows/release.yml`:
  - **`build-windows`:** `dart compile exe bin/utas_scan.dart -o build/windows/x64/runner/Release/utas-scan.exe` antes do ISCC.
  - **Job novo `scan-macos-intel`** (`macos-13`, `needs: verificar`): `dart compile exe ... -o utas-scan-x86_64` e `upload-artifact`.
  - **`build-macos`:** `needs` passa a incluir `scan-macos-intel`. Compila o arm64, baixa o Intel, roda `lipo -create`, copia para `Utas.app/Contents/MacOS/utas-scan` antes do DMG e checa `lipo -archs` do `utas-scan` como já faz com o app.
- `windows/installer/utas.iss`: nada muda no `[Files]`, porque o curinga já pega o `utas-scan.exe` da pasta Release. Só um comentário de que a pasta `paineis` não é do instalador e sobrevive à desinstalação.
- **Fluxo local:** documentar no README o `dart compile exe` depois do `flutter build windows --release`, para quem gera o app pelo código-fonte.

### 7. Skill de exemplo (`skills/pr-merge-check/`)

- **Remover:** `scripts/scan.py`, `scripts/daily.py` e `tests/test_daily.py`.
- **`scripts/cards.py`:** recebe `cards_block`/`card_item`; ganha `--write <json>` (grava o painel de cards completo ou, com os cards desligados, apaga o arquivo se existir); mantém o `--check`; uma falha da conferência vira `message` no bloco, sem exceção.
- **`tests/test_cards.py`** (novo): migrar os testes de cards e placeholders de `test_daily.py:79-176`. Acrescentar:
  - `--write` grava um painel válido (`kind`, `title`, `blocks` com um bloco de cards e sem `source`);
  - rodar duas vezes reescreve o arquivo, sem acumular blocos;
  - uma falha da conferência grava o bloco com `message`;
  - com os cards desligados, nenhum arquivo é criado, e um `cards.json` existente é apagado.
- **`SKILL.md`:**
  - **Primeiro uso:**
    - `utas-scan pasta`;
    - criar `<pasta>/prs.json` com a fonte, perguntando se a pessoa quer filtrar por dono;
    - perguntar sobre o board e rodar o fluxo atual de configuração dos cards, se ela usar.
  - **Como rodar:**
    - com cards, `python <skill>/scripts/cards.py --write <pasta>/cards.json`;
    - `utas <pasta>/prs.json` ou, com cards, `utas <pasta>/prs.json <pasta>/cards.json` (duas abas);
    - para o resumo, `utas-scan prs`.
  - **Aviso diário:** só `utas-scan notify <pasta>/prs.json`, no launchd e no Agendador de Tarefas, sem o `cards.py`.
  - **Mantidos:** "Pontos que enganam", "Resposta" e "Como referenciar PRs".

### 8. Documentação

- `README.md`, seção Painel: `source` (exemplo, padrão e mínimo do intervalo, `owner`, exclusiva com `blocks`), atualização automática, F5 e o texto da periodicidade no cabeçalho, requisito do `gh` instalado e autenticado, pasta padrão por sistema, `utas-scan` (subcomandos e symlink no macOS) e agendamento.
- Seção "Skills recomendadas": trocar a menção a `pytest skills` se mudar.

## Verificação

- **App:** `flutter analyze` e `flutter test`.
- **Executável:** `dart compile exe bin/utas_scan.dart -o build/utas-scan.exe`, depois:
  - `build/utas-scan.exe prs`, que deve trazer as mesmas PRs e os mesmos `blockers` que o `python .claude/skills/pr-merge-check/scripts/scan.py` local (comparação pontual da regra portada);
  - `build/utas-scan.exe pasta`;
  - `build/utas-scan.exe notify examples/prs.json`, para ver o toast e conferir se o clique abre o painel.
- **Skill:** `.venv/Scripts/python -m ruff check skills` e `.venv/Scripts/python -m pytest skills`.
- **Manual** (skill `levantar-ambiente` com `examples/prs.json` e `examples/painel.json`):
  - PRs aparecem nas seções certas;
  - F5 busca de novo;
  - com `refreshMinutes` 5 (ou um valor menor temporário no debug), a hora do subtítulo muda sozinha;
  - o cabeçalho mostra "a cada N min"; com `refreshMinutes: 2`, aparecem o ícone e o tooltip do mínimo;
  - a skill com cards abre duas abas (PRs e cards);
  - desligar a rede mantém os dados e mostra o banner com a hora;
  - `gh auth logout` (ou renomear o `gh` no PATH) com a aba nova mostra a mensagem de ação;
  - Ctrl+O abre na pasta padrão;
  - um painel estático continua igual.
- **Windows Release:** `flutter build windows --release`, conferindo que nenhuma janela de console pisca nas atualizações.
- **Instalador:** se o Inno estiver instalado localmente, `ISCC` e instalação:
  - `utas-scan pasta` num terminal novo;
  - reinstalar por cima e desinstalar, com a pasta `paineis` preservada nos dois casos.
- **macOS e CI:** o universal do `utas-scan` só é verificável numa tag de teste ou no Mac.
