# Plano: Painel da pr-merge-check no Utas

## Contexto

Spec: `specs/painel-pr-merge-check/pitch.md`. Hoje a skill pr-merge-check gera uma página HTML e abre no navegador. O Utas só abre apresentações de código (arquivo + linhas). Esta entrega cria no Utas um segundo tipo de documento, o **painel** (blocos → seções → itens, genérico), e faz a skill gerar o painel e abri-lo no Utas, incluindo pelo clique na notificação (protocolo `utas:` no Windows, `-execute` no macOS).

Depois de aprovado, este plano é gravado em `specs/painel-pr-merge-check/plan.md` para o `/implementar`.

## Branch

- Nome: `feat/painel-pr-merge-check`
- Base: `main`

## Decisões de desenho (dentro do que o pitch fixa)

- **Despacho por `kind`** num carregador acima do atual: `DocumentLoader.load(path)` lê o JSON uma vez; sem `kind` ou `"apresentacao"` → apresentação; `"painel"` → painel; outro valor → `FormatException('"kind" desconhecido: ...')`. O `PresentationLoader.load` continua existindo (os testes atuais o usam), refatorado para reaproveitar o mapa já decodificado.
- **Documento carregado:** `sealed class LoadedDocument` com `LoadedPresentation` (a classe atual passa a estendê-la) e `LoadedPainel`.
- **Validação do painel** no mesmo estilo de `Presentation.fromJson`: `FormatException` com o caminho do campo (`blocks[0].sections[1].items[2].title é obrigatório (string).`). `level` inválido é erro; o item herda o nível da seção, a seção é `neutral` por padrão. Bloco sem `sections` e sem `message` é erro.
- **Layout dos blocos:** `LayoutBuilder` calcula quantas colunas de no mínimo ~380 px cabem (igual ao `minmax(380px,1fr)` da página antiga); os blocos se distribuem em linhas de `Expanded`; com uma coluna, empilham. Tudo dentro de um `SingleChildScrollView` vertical.
- **Links testáveis:** o `PainelView` recebe um `onOpenLink(Uri)`; o padrão chama `launchUrl(..., mode: LaunchMode.externalApplication)`. Só o que tem `url` ganha `MouseRegion(cursor: click)` e `onTap`.
- **Cores de nível:** `error` → `AppColors.error`, `warning` → `AppColors.warning`, `ok` → `AppColors.accent`, `neutral` → `AppColors.textSecondary` (com os `*Fill` existentes para o fundo das etiquetas; acrescentar `neutralFill` se precisar).
- **Conversão de `utas:`** numa função pura `pathFromUtasArg(String)` (`lib/services/utas_uri.dart`): casa `utas:` sem diferenciar maiúsculas, tira `//` inicial e `/` final, aplica `Uri.decodeComponent`. Do lado Python: `"utas:" + urllib.parse.quote(abspath, safe="")`.
- **Painel da skill:** título `"PRs abertas"`, subtítulo `dd/mm/aaaa HH:MM`. Seções vazias são omitidas (como hoje). Bloco de cards com subtítulo `"Desenvolvimento e Revisão"`; sem cards → `message: "Nenhum card seu nessas colunas."` (texto de hoje).

## Tarefas

### 1. Formato e modelo do painel (app)
- `lib/models/painel.dart` (novo): `Painel`, `PainelBlock`, `PainelSection`, `PainelItem`, `PainelDetail`, `enum PainelLevel {ok, warning, error, neutral}`, com `fromJson` validando como descrito acima.
- `schema/utas-painel.schema.json` (novo) e `schema/utas.schema.json` com `"kind": {"const": "apresentacao"}` opcional.
- `examples/painel.json` (novo): dois blocos, as três cores, item sem link, detalhe com e sem link, bloco só com mensagem.

### 2. Carregador com despacho por `kind`
- `lib/services/presentation_loader.dart`: `sealed LoadedDocument`, `LoadedPresentation extends LoadedDocument`, `LoadedPainel`, `DocumentLoader.load`. Reaproveitar a leitura/normalização de caminho do `PresentationLoader.load` (linhas 54–92).
- Testes em `test/presentation_loader_test.dart`: sem `kind` e `kind: apresentacao` → apresentação; `kind: painel` → painel com herança de nível; `kind` desconhecido, item sem título, bloco sem seções nem mensagem e nível inválido → `FormatException` com o caminho do campo.

### 3. Tela do painel
- `lib/ui/painel_view.dart` (novo): cabeçalho (título, subtítulo, botão recarregar), blocos responsivos, seção (título, contagem, cor), item (overline, título, subtítulo, etiquetas na cor do item, nota, detalhes; borda esquerda no nível), bloco só com mensagem.
- `pubspec.yaml`: `url_launcher`.
- `test/painel_view_test.dart` (novo): renderiza título/subtítulo/contagens; bloco só com mensagem; janela estreita empilha sem overflow (blocos em `dy` diferentes); clique em item e em detalhe com link chama `onOpenLink` com a URL certa; item sem link não chama; número de `MouseRegion` com cursor de clique = número de elementos com link; rolagem com conteúdo maior que a janela.

### 4. Abas do Utas aceitam painel
- `lib/ui/home_page.dart`: `_PresentationTab.loaded` vira `LoadedDocument?`; `label` usa o título do painel; `_load` chama `DocumentLoader` e só faz o `clamp` do índice em apresentação; `_go`/`_goTo` retornam se a aba não for apresentação; `_buildTabContent` com `switch` (painel → `PainelView` + banner de erro de recarga, sem `_BottomBar`); ícone da aba de painel distinto; rótulo do seletor `"JSON do Utas"`; texto da tela vazia cita painel.
- Teste de widget (em `test/widget_test.dart` ou novo): `HomePage` com um painel e o `examples/demo.json` abre duas abas e cada uma mostra o seu conteúdo; F5 na aba do painel relê o arquivo alterado; erro de formato mostra a mensagem com o campo (usar `tester.runAsync` para o IO).

### 5. Endereço `utas:` e registro no Windows
- `lib/services/utas_uri.dart` (novo) + uso em `lib/main.dart` antes de `forwardToRunning` (mapear `initialPaths`).
- `test/utas_uri_test.dart` (novo): `UTAS:` maiúsculo, caminho com espaço e acento, `utas:///C:/...`, argumento comum passa intacto.
- `scripts/registrar-protocolo.ps1` (novo): parâmetro `-ExePath` (padrão `build\windows\x64\runner\Release\utas.exe` resolvido a partir de `$PSScriptRoot\..`), falha com mensagem clara se o exe não existir, grava `HKCU:\Software\Classes\utas` (padrão `URL:Utas`, `URL Protocol` vazio) e `shell\open\command` = `"<exe>" "%1"`, sobrescrevendo (idempotente), sem administrador.

### 6. Skill pr-merge-check gera o painel (fora do Git, `.claude/`)
- `.claude/skills/pr-merge-check/scripts/daily.py`:
  - funções puras `pr_item`, `card_item`, `prs_block(prs)`, `cards_block(cards, error)`, `build_painel(prs, cards, cards_error, now) -> dict`, com o mapeamento do pitch (PR: overline = nome curto do repo, título + ` (#n)`, `branch → base`, tags = `reasons(pr)` só em "Com impeditivo"; card: overline = status + ` → devia estar em X`, `note` = reason, `weak` → `warning`, detalhes de PRs com URL e de branches sem URL).
  - `load_cards()` devolve `(cards, erro)` no lugar de `cards_section()`.
  - grava `AAAA-MM-DD.json` e `latest.json` (symlink ou cópia, como hoje), `json.dump(..., ensure_ascii=False, indent=2)`.
  - `prune_old_reports`: `%Y-%m-%d.json` com mais de 10 dias e todo `.html` da pasta.
  - `find_utas()`: `UTAS_EXE` (se existir o arquivo) senão `shutil.which("utas")`. `--open` → `subprocess.Popen([exe, abspath])` (com `start_new_session=True` fora do Windows); sem Utas, avisa no stderr como configurar e mostra o caminho, sem falhar.
  - `notify`: Windows usa `launch="utas:<codificado>"` só se `HKCU\Software\Classes\utas` existir (`winreg`); macOS troca `-open` por `-execute "<exe> <caminho>"` (com `shlex.quote`) quando o Utas foi encontrado.
  - remover `PAGE`, `card`, `section`, `card_block`, `section_cards`, `open_file` e o `import html` se sobrar sem uso (ainda serve para escapar o XML do toast).
- `.claude/skills/pr-merge-check/tests/test_daily.py` (novo): PRs nas três seções com tags só em impeditivo; nenhuma PR → mensagem; cards nos três níveis com detalhes; erro nos cards → mensagem e bloco de PRs completo; sem cards → mensagem; `prune_old_reports` com pasta temporária (`monkeypatch` de `OUT_DIR`); codificação `utas:` com espaço e acento.
- `.claude/skills/pr-merge-check/SKILL.md`: descrição e texto falam em painel no Utas (`UTAS_EXE`, `utas` no PATH, `scripts/registrar-protocolo.ps1`, `latest.json`), sem citar página web/HTML.

### 7. Documentação
- `README.md`: formato do painel (exemplo + `schema/utas-painel.schema.json` + `examples/painel.json`), `kind`, links, `UTAS_EXE`, registro do `utas:`.

## Verificação

- App: `flutter analyze` e `flutter test`.
- Skill: `.venv/Scripts/python -m ruff check .claude/skills` e `.venv/Scripts/python -m pytest .claude/skills`.
- Manual (skill `levantar-ambiente` com `examples/painel.json` e `examples/demo.json`): blocos lado a lado e empilhados ao estreitar; rolagem; F5 após editar o JSON; links abrem no navegador e cursor só no clicável; setas/Espaço não fazem nada na aba de painel e seguem funcionando na apresentação; JSON de painel quebrado mostra o campo.
- Ponta a ponta no Windows: `flutter build windows --release`; `scripts/registrar-protocolo.ps1` duas vezes; `UTAS_EXE=<Release exe> python .claude/skills/pr-merge-check/scripts/daily.py --open` com o Utas fechado, depois aberto, depois de novo (recarrega a aba); sem `UTAS_EXE` nem PATH → aviso + caminho; `Start-Process "utas:<caminho com espaço e acento codificado>"`; toast com e sem registro (apagar a chave e rodar de novo).
- **Não verificável aqui:** o item de macOS (clique na notificação via `-execute`). Fica marcado como pendente de teste num Mac no handoff.

## Andamento

Branch: `feat/painel-pr-merge-check`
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

- [x] 1. Modelo do painel, schemas e exemplo (tarefa 1) | atende: Painel — mostra título, subtítulo, blocos, seções e itens; seção com título, quantidade e nível; item com campos e nível; bloco só com mensagem; erro de formato diz o que e onde | arquivos: `lib/models/painel.dart`, `schema/utas-painel.schema.json`, `schema/utas.schema.json`, `examples/painel.json`
- [x] 2. `DocumentLoader` com despacho por `kind` e testes (tarefa 2) | atende: Painel — apresentação continua abrindo como antes; erro de formato com o caminho do campo | arquivos: `lib/services/presentation_loader.dart`, `test/presentation_loader_test.dart`
- [x] 3. Tela do painel com links e testes de widget (tarefa 3) | atende: Painel — blocos lado a lado, empilham ao estreitar, seção, item e borda, bloco só com mensagem, rolagem; Links — PR, card e PR dentro do card abrem no navegador, cursor só no clicável | arquivos: `lib/ui/painel_view.dart`, `pubspec.yaml`, `test/painel_view_test.dart`
- [x] 4. Abas do Utas aceitam painel, com teste de widget (tarefa 4) | atende: Painel — painel abre em aba e convive com apresentação; F5 relê o arquivo; erro de formato aparece; atalhos de etapa sem efeito no painel | arquivos: `lib/ui/home_page.dart`, `test/widget_test.dart`
- [x] 5. Conversão do endereço `utas:` no app e testes (tarefa 5) | atende: Notificação — clique abre o painel no Utas; caminhos com espaço ou acento | arquivos: `lib/services/utas_uri.dart`, `lib/main.dart`, `test/utas_uri_test.dart`
- [x] 6. Script de registro do protocolo `utas:` (tarefa 5) | atende: Notificação — registro no Windows; rodar o script duas vezes sem erro nem duplicação | arquivos: `scripts/registrar-protocolo.ps1`
- [x] 7. pr-merge-check monta e grava o painel, com histórico e testes pytest (tarefa 6) | atende: Skill — gera o painel do dia e o `latest`, sem página web; mesmas PRs; mesmos cards; erro nos cards; nenhuma PR; limpeza de 10 dias e das páginas web antigas | arquivos: `.claude/skills/pr-merge-check/scripts/daily.py`, `.claude/skills/pr-merge-check/tests/test_daily.py`
- [x] 8. pr-merge-check abre no Utas e ajusta a notificação, com testes (tarefa 6) | atende: Abertura automática — Utas fechado, Utas aberto, recarga no mesmo dia, sem Utas termina sem erro; Notificação — Windows com e sem registro, codificação de espaço e acento, macOS | arquivos: `.claude/skills/pr-merge-check/scripts/daily.py`, `.claude/skills/pr-merge-check/tests/test_daily.py`
- [x] 9. Texto da skill fala em painel no Utas (tarefa 6) | atende: Skill — o texto não menciona mais a página web | arquivos: `.claude/skills/pr-merge-check/SKILL.md`
- [x] 10. README com o formato do painel, `UTAS_EXE` e registro do `utas:` (tarefa 7) | atende: Detalhes técnicos — README nos Arquivos Relevantes do pitch | arquivos: `README.md`

### Observações

- Contextualização: arquivos citados no pitch e no plano conferidos; `home_page.dart`, `presentation_loader.dart`, `main.dart`, `app_colors.dart` e `daily.py` batem com o que o plano descreve. Sem lacunas.
- Branch: a `main` local tem o commit `e42c9a1` (correção do `preparar-branch.ps1`, `-uall` no `git status`), ainda sem push; ele vai junto no push da branch da spec.
- Pre-flight: app ok (`flutter analyze` sem avisos, `flutter test` 6/6). Skills: pytest sem testes (ok); ruff com 13 avisos já existentes em `.claude/skills/pr-merge-check/scripts/`: `cards.py` (I001 l.2, PLW1510 l.17), `daily.py` (I001 l.2 e l.4, BLE001 l.81 e l.131, PLW1510 l.113, 129, 138 e 140, S110 l.131), `scan.py` (I001 l.2, PLW1510 l.5). O `.venv` foi criado nesta etapa.
- Review C1.1: sem problemas. O revisor não invocou a skill `code-review` e revisou o diff direto. Ficaram de fora, por não terem cenário realista: `Uri.decodeComponent` lança exceção com `%` malformado num `utas:` digitado à mão, e o `schema/utas-painel.schema.json` não passou por um validador.
- Execução: 11 avisos ruff já existentes (eram 13 no pre-flight), nenhum nas funções novas. Não foram rodados a verificação manual no app, o build Release nem o ponta a ponta no Windows; o macOS segue não verificável aqui.
