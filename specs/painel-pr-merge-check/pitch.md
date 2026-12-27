# Pitch: Painel da pr-merge-check no Utas

## 🧠 Problema

A skill pr-merge-check termina gerando uma página web com o panorama das PRs abertas e dos cards do board do time, e abre essa página no navegador. O resultado vai para uma aba de navegador misturada com as outras, fora do Utas, que é onde já leio o que a IA produz.

O Utas hoje só sabe abrir apresentações de código: cada etapa aponta para um arquivo e um intervalo de linhas. Um relatório de PRs não tem arquivo nem linha, então não cabe nesse formato.

Além disso, a página web é montada à mão dentro da skill, com o visual escrito no meio do código. Qualquer ajuste de aparência exige mexer na skill, e nenhuma outra skill consegue reaproveitar esse visual.

## 💡 Solução Proposta

O Utas passa a abrir um segundo tipo de documento: o **painel**. É um relatório genérico organizado em blocos lado a lado, cada um com seções e itens. Cada item tem título, linha de apoio, etiquetas, um nível (ok, aviso, erro ou neutro) e um link. O painel não sabe o que é uma PR ou um card, e qualquer skill pode produzir um.

A pr-merge-check deixa de gerar a página web e passa a gerar um painel. Ao terminar, abre o painel no Utas, numa aba nova ou na janela que já está aberta. Clicar na notificação também abre o painel no Utas.

O valor está em concentrar no Utas os resultados que a IA produz, separar os dados (responsabilidade da skill) do visual (responsabilidade do Utas) e deixar o formato pronto para outras skills.

---

## 🧩 Principais Elementos

### 💼 Painel no Utas

Um novo tipo de documento que o Utas reconhece ao abrir o arquivo. O painel tem título e subtítulo (por exemplo, a data e a hora da geração) e um ou mais blocos. Os blocos ficam lado a lado e empilham quando a janela é estreita. Lado a lado, o cabeçalho do painel e o título de cada bloco ficam fixos, e cada bloco rola sozinho. Empilhados, a página inteira rola junta. O comportamento é do painel, vale para qualquer skill que o gere, e não depende de campo no JSON. Cada bloco tem título, subtítulo e seções. Um bloco pode trazer só uma mensagem no lugar das seções, como "Nenhuma PR aberta." ou "Não consegui validar os cards: ...".

Cada seção mostra o título, a quantidade de itens e uma cor conforme o nível (vermelho para erro, amarelo para aviso, verde para ok, cinza para neutro). Cada item mostra uma linha de identificação acima do título, o título, uma linha de apoio, etiquetas, uma observação e uma lista curta de detalhes. Cada detalhe pode ter link próprio. A borda do item segue o nível dele.

As apresentações de código continuam abrindo exatamente como hoje. O painel abre em aba, como elas, e convive com elas na mesma janela. Recarregar (F5 ou Ctrl+R) relê o arquivo, e a busca de dados novos fica com quem gerou o painel. Os atalhos de navegação entre etapas não fazem nada numa aba de painel.

**Definição de pronto:**

- [ ] Abrir o arquivo de painel mostra título, subtítulo e blocos lado a lado, cada um com suas seções e itens.
- [ ] Ao estreitar a janela, os blocos ficam um embaixo do outro, sem cortar conteúdo.
- [ ] Cada seção mostra o título, a quantidade de itens e a cor do nível dela.
- [ ] Cada item mostra a identificação, o título, a linha de apoio, as etiquetas, a observação e os detalhes que tiver, e a borda segue o nível dele.
- [ ] Um bloco só com mensagem mostra a mensagem no lugar das seções.
- [ ] Abrir uma apresentação de código continua funcionando como antes, inclusive numa janela que já tem um painel aberto em outra aba.
- [ ] O F5 numa aba de painel relê o arquivo e mostra o conteúdo atualizado.
- [ ] Um arquivo de painel com erro de formato mostra uma mensagem dizendo o que está errado e onde, como já acontece com as apresentações.
- [ ] Com os blocos lado a lado, cada bloco rola sozinho, mantendo fixos o cabeçalho e o título do bloco; empilhados, a página rola inteira.

### 💼 Links do painel abrem no navegador

Clicar num item que tem link abre o endereço no navegador padrão. Os detalhes com link próprio, como as PRs listadas dentro de um card, também abrem ao clicar. Itens sem link não reagem ao clique.

**Definição de pronto:**

- [ ] Clicar numa PR do painel abre a PR no navegador.
- [ ] Clicar num card abre o card no navegador.
- [ ] Clicar numa PR listada dentro de um card abre aquela PR.
- [ ] O cursor muda ao passar sobre o que é clicável, e só sobre isso.

### 💼 pr-merge-check gera painel em vez de página web

A skill deixa de gerar a página web e gera o arquivo de painel do dia, com o mesmo conteúdo de hoje:

- Bloco **PRs abertas**, com as seções "Com impeditivo" (erro), "Prontas para merge" (ok) e "Aguardando review" (neutro). Cada PR mostra o repositório acima do título, o título com o número no fim, a branch e a base, e, quando tiver impeditivo, uma etiqueta por motivo.
- Bloco **Cards do board**, com as seções "Coluna errada" (erro), "Para conferir" (aviso) e "Coluna certa" (ok). Cada card mostra a coluna atual (e para qual deveria ir), o título e o número, o motivo e a lista de PRs e branches ligadas a ele.

Se a conferência dos cards falhar, o bloco de cards mostra a mensagem de erro e o bloco de PRs sai normalmente, como hoje. O histórico continua: um arquivo por dia e uma cópia do mais recente, apagando os arquivos com mais de 10 dias. Rodar a skill de novo no mesmo dia substitui o arquivo do dia. A descrição e as instruções da skill passam a falar em painel no Utas, sem citar mais a página web.

**Definição de pronto:**

- [ ] Rodar a skill gera o painel do dia e a cópia do mais recente, e não gera mais a página web.
- [ ] O painel mostra as mesmas PRs, nas mesmas seções e com os mesmos motivos que a página web mostraria.
- [ ] O painel mostra os mesmos cards, com a coluna atual, a coluna esperada, o motivo e as PRs e branches ligadas.
- [ ] Com a conferência dos cards falhando, o bloco de PRs sai completo e o de cards mostra o erro.
- [ ] Sem nenhuma PR aberta, o bloco de PRs mostra "Nenhuma PR aberta.".
- [ ] Os painéis com mais de 10 dias são apagados, assim como todas as páginas web antigas da skill.
- [ ] O texto da skill não menciona mais a página web.

### 💼 Abertura automática no Utas

Quando pedido, a skill abre o painel no Utas ao terminar. Se o Utas já estiver aberto, o painel entra como aba nova na janela existente. Se o painel do dia já estiver aberto numa aba, essa aba é ativada e recarregada.

A skill encontra o Utas primeiro pela configuração explícita do usuário e, se ela não existir, pelos programas acessíveis no terminal. Se não encontrar, avisa como configurar e informa onde o painel foi salvo, sem falhar.

**Definição de pronto:**

- [ ] Com o Utas fechado, a skill abre o Utas já mostrando o painel.
- [ ] Com o Utas aberto, o painel aparece numa aba nova da mesma janela, que vem para a frente.
- [ ] Rodar a skill de novo no mesmo dia, com o painel aberto, recarrega a aba existente em vez de abrir outra.
- [ ] Sem o Utas configurado ou acessível, a skill termina sem erro, explica como configurar e mostra o caminho do painel.

### 💼 Notificação abre o painel no Utas

A notificação do sistema continua informando quantas PRs têm impeditivo. Clicar nela abre o painel do dia no Utas.

No Windows, isso depende de registrar o Utas como responsável por um endereço próprio. Um script do repositório do Utas faz esse registro para o usuário atual, sem precisar de administrador. Sem o registro, ou sem o Utas encontrado, a notificação aparece normalmente, mas sem ação ao clicar. No macOS, o clique executa a abertura no Utas diretamente.

**Definição de pronto:**

- [ ] No Windows, com o registro feito, clicar na notificação abre o painel no Utas (aba nova ou janela nova).
- [ ] No Windows, sem o registro, a notificação aparece e o clique não abre nada nem mostra erro.
- [ ] Rodar o script de registro duas vezes não causa erro nem duplica nada.
- [ ] Caminhos com espaços ou acentos abrem corretamente pelo clique.
- [ ] No macOS, clicar na notificação abre o painel no Utas.

---

## 🕳️ Tocas de Coelho

**P: O formato novo é específico de PRs, genérico ou Markdown?**
R: Genérico (painel com blocos, seções e itens). A skill converte PRs e cards para ele, e o Utas não conhece PR nem card.

**P: A página web continua sendo gerada, como reserva?**
R: Não. É removida, para não manter dois formatos.

**P: Como a skill abre o resultado?**
R: Chama o Utas com o arquivo do painel. Se não achar o Utas, avisa e imprime o caminho.

**P: Como a skill encontra o Utas?**
R: Primeiro pela variável de ambiente com o caminho do executável. Se ela não existir, procura o comando `utas` no PATH. Se não achar nenhum dos dois, avisa como configurar.

**P: O F5 numa aba de painel refaz a varredura das PRs?**
R: Não. Só relê o arquivo. O Utas não chama Python, `gh` nem a skill. Para dados novos, roda-se a skill de novo.

**P: O que fazer com o clique na notificação, já que um arquivo de dados abriria no editor padrão e não no Utas?**
R: Abrir no Utas. No Windows, registrando um endereço próprio do Utas para o usuário atual, por script do repositório do Utas. Sem o registro, a notificação fica sem ação de clique. No macOS, o próprio notificador executa a abertura.

**P: Os blocos ficam lado a lado ou numa lista única?**
R: Lado a lado, com seções dentro de cada bloco, reproduzindo o layout da página web atual. Em janela estreita, empilham.

**P: O que acontece ao clicar num item?**
R: Abre o link no navegador padrão. O mesmo vale para os detalhes com link próprio.

**P: O que fazer com as páginas web antigas que já estão no disco?**
R: A limpeza diária passa a apagá-las também, sem passo manual.

**P: O painel segue o visual claro da página antiga ou o tema escuro do Utas?**
R: O tema escuro do Utas.

**P: Como a PR é identificada no item?**
R: Repositório acima do título e número só no fim do título, por exemplo "api" e "Exporta o relatório mensal em CSV (#123)". O mesmo vale para os cards.

**P: É preciso mexer no agendamento diário do macOS para o clique da notificação achar o Utas?**
R: Não. O agendamento fica como está.

## 🔧 Detalhes Técnicos

**Escopo: app e skill.** A skill mora neste repositório, em `.claude/skills/pr-merge-check/` (`SKILL.md` e `scripts/daily.py`), mas a pasta `.claude/` está no `.gitignore`: as mudanças nela ficam só no disco e não entram nos commits. `scan.py` e `cards.py` não mudam, porque o painel é montado em `daily.py` a partir do que eles já devolvem. A montagem do painel fica numa função pura (dados do scan e dos cards → dicionário do painel), testável com pytest sem chamar o `gh`.

**Formato do painel.** O tipo do documento vem do campo `kind` na raiz. `"kind": "painel"` é painel. Sem `kind`, o documento é apresentação, e os JSONs existentes continuam válidos. Estrutura:

```json
{
  "kind": "painel",
  "title": "PRs abertas",
  "subtitle": "08/12/2026 09:00",
  "blocks": [
    {
      "title": "PRs abertas",
      "subtitle": null,
      "message": null,
      "sections": [
        {
          "title": "Com impeditivo",
          "level": "error",
          "items": [
            {
              "overline": "api",
              "title": "Exporta o relatório mensal em CSV (#123)",
              "subtitle": "feat/exporta-csv → main",
              "url": "https://github.com/...",
              "level": "error",
              "tags": ["conflito com a base", "CI falhando: lint"],
              "note": null,
              "details": [{ "text": "api #123 — OPEN", "url": "https://..." }]
            }
          ]
        }
      ]
    }
  ]
}
```

- `level`: `ok`, `warning`, `error` ou `neutral`. O padrão do item é o da seção; o da seção é `neutral`.
- Só `kind`, `blocks`, `sections`, `items` e `items[].title` são obrigatórios. Cada bloco precisa de `sections` ou de `message`.
- As etiquetas usam a cor do nível do item.
- O schema novo fica em `schema/utas-painel.schema.json`. O `schema/utas.schema.json` atual tem `additionalProperties: false` e precisa aceitar `kind: "apresentacao"` opcional, para os dois formatos poderem declarar o tipo.

**Mapeamento na skill (`daily.py`).** Funções puras, testadas em `.claude/skills/pr-merge-check/tests/test_daily.py`: `pr_item`, `card_item`, `section`, `prs_block(prs)`, `cards_block(cards, error)` e `build_painel(prs, cards, cards_error, now)`.

- PR → `overline` = nome curto do repositório, `title` = título + ` (#número)` (regra do usuário: repositório e título, número só no fim), `subtitle` = `branch → base`, `url`, `tags` = `reasons(pr)` (só na seção com impeditivo).
- Card → `overline` = `status` mais " → devia estar em X" quando `expected` difere, `title` = título + ` (#número)`, `note` = `reason`, `level` = `level` do card (`weak` vira `warning`), `details` = PRs (`repo #número — estado`, com URL) e branches (`branch X`, sem URL).
- `load_cards()` devolve `(cards, erro)`. Com exceção em `scan_cards()`, o bloco de cards sai só com `message`. Seções vazias são omitidas.
- Painel: título `PRs abertas`, subtítulo `dd/mm/aaaa HH:MM`. O bloco de cards tem o subtítulo `Desenvolvimento e Revisão`.

**Saída e histórico.** `write_painel(painel, now)` grava `~/.claude/pr-merge-check-reports/AAAA-MM-DD.json` (UTF-8, `indent=2`) e `latest.json`, que é um symlink ou, no Windows sem permissão, uma cópia. `prune_old_reports` apaga os `%Y-%m-%d.json` com mais de 10 dias e qualquer `.html` da pasta. `PAGE`, `card`, `card_block`, `cards_section`, `section_cards` e `open_file` foram removidos.

**Localizar o Utas.** `find_utas()`: `UTAS_EXE`, se o arquivo existir, senão `shutil.which("utas")`. `open_in_utas(path)` (`--open`) chama `subprocess.Popen([exe, abspath])` sem esperar (com `start_new_session` fora do Windows). Sem Utas, avisa no stderr como configurar e mostra o caminho do painel, sem falhar.

**Instância única.** `SingleInstance.forwardToRunning` já entrega caminhos à janela aberta, e `_HomePageState._open` já reativa e recarrega a aba de um caminho que já está aberto. A abertura repetida no mesmo dia aproveita isso sem mudança.

**Endereço `utas:` no Windows.**

- `scripts/registrar-protocolo.ps1 [-ExePath <utas.exe>]` cria `HKCU:\Software\Classes\utas` (padrão `URL:Utas`, `URL Protocol` vazio) e `shell\open\command` = `"<utas.exe>" "%1"`. Sem `-ExePath`, o padrão é `build\windows\x64\runner\Release\utas.exe` na raiz do repositório. Se o exe não existir, falha com uma mensagem clara. As chaves são sobrescritas, por isso o script é idempotente, e não precisa de administrador.
- O endereço é `utas:` + caminho absoluto em percent-encoding (`utas_url(path)` = `"utas:" + urllib.parse.quote(abspath, safe="")`).
- `pathFromUtasArg(String)` em `lib/services/utas_uri.dart` casa `utas:` sem diferenciar maiúsculas, tira `//` do início e `/` do fim e aplica `Uri.decodeComponent`. Os outros argumentos passam intactos. O `main.dart` aplica essa função a `initialPaths` antes de `forwardToRunning`.
- O toast (`toast_xml`) recebe `activationType="protocol" launch="utas:..."` só quando `protocol_registered()` encontra `HKCU\Software\Classes\utas` (via `winreg`). Sem a chave, o toast sai sem `launch`.

**macOS.** `mac_notifier_args` passa ao `terminal-notifier` `-execute "<utas> <caminho>"` (com `shlex.quote`) no lugar de `-open`, desde que `find_utas()` tenha achado o Utas. Sem ele, a notificação fica sem ação. O agendamento do launchd não mudou.

**Abas no Utas.**

- Em `lib/services/presentation_loader.dart`, `sealed class LoadedDocument` tem duas variantes: `LoadedPresentation` e `LoadedPainel`. `DocumentLoader.load(path)` lê o JSON uma vez e despacha pelo `kind`: ausente ou `apresentacao` vai para a apresentação, `painel` vai para o painel, e qualquer outro valor lança `FormatException('"kind" desconhecido: ...')`. `PresentationLoader.load` continua existindo e reaproveita a leitura.
- `_PresentationTab.loaded` é um `LoadedDocument?`. `_load` usa o `DocumentLoader` e só preserva o índice de etapa em apresentação. `_go` e `_goTo` não fazem nada fora de apresentação. `_buildTabContent` separa `_buildPainel` (`PainelView` com o banner de erro de recarga, sem `_BottomBar`) de `_buildPresentation`.
- A aba de painel usa o `title` do painel e o ícone `dashboard_outlined`. O seletor de arquivos virou "JSON do Utas", e a tela vazia cita apresentação ou painel.

**Tela do painel.** Em `lib/ui/painel_view.dart`, o `PainelView(painel, onReload, onOpenLink)` mostra um cabeçalho com título, subtítulo e botão de recarregar. O `LayoutBuilder` calcula as colunas com no mínimo 380 px cada. Quando todos os blocos cabem numa linha, o cabeçalho fica fixo e cada bloco tem o próprio `SingleChildScrollView` (chave `painel-block-scroll-<i>`) abaixo do seu título. Senão, tudo fica num `SingleChildScrollView` só (chave `painel-scroll`). O `_Link` envolve só o que tem `url` com `MouseRegion(cursor: click)` e `onTap`. O `onOpenLink` padrão chama `launchUrl(..., mode: LaunchMode.externalApplication)` (`url_launcher` no `pubspec.yaml`).

**Visual.** Cores de `lib/ui/app_colors.dart` (tema escuro): `error` → `AppColors.error`, `warning` → `AppColors.warning`, `ok` → `AppColors.accent` e `neutral` → `AppColors.textSecondary`. As etiquetas usam os `*Fill`, e o `neutralFill` foi criado nesta entrega.

### Arquivos Relevantes

| Arquivo | Contexto |
| ------- | -------- |
| `lib/main.dart` | Lê os argumentos e converte `utas:` em caminho (`pathFromUtasArg`) antes de repassar à instância aberta. |
| `lib/services/utas_uri.dart` | Novo: `pathFromUtasArg`. |
| `lib/services/presentation_loader.dart` | `LoadedDocument` (selada), `LoadedPresentation`, `LoadedPainel`, `DocumentLoader` (despacho por `kind`) e `PresentationLoader`. |
| `lib/models/painel.dart` | Novo: `Painel`, `PainelBlock`, `PainelSection`, `PainelItem`, `PainelDetail` e `PainelLevel`, com validação por `FormatException` e o caminho do campo. |
| `lib/models/presentation.dart` | Modelo da apresentação (sem mudança). |
| `lib/ui/painel_view.dart` | Novo: tela do painel. |
| `lib/ui/home_page.dart` | Abas aceitam painel, atalhos de etapa só em apresentação, seletor "JSON do Utas". |
| `lib/ui/app_colors.dart` | Paleta. Ganhou o `neutralFill`. |
| `lib/services/single_instance.dart` | Repassa caminhos para a janela já aberta (sem mudança). |
| `schema/utas.schema.json` | Aceita `kind: "apresentacao"` opcional. |
| `schema/utas-painel.schema.json` | Novo: schema do painel. |
| `examples/painel.json` | Novo: painel de exemplo (dois blocos, os níveis, item sem link, detalhe com e sem link, bloco só com mensagem). |
| `scripts/registrar-protocolo.ps1` | Novo: registra o endereço `utas:` para o usuário atual. |
| `test/presentation_loader_test.dart` | Casos de painel e de despacho por `kind`. |
| `test/painel_view_test.dart` | Novo: renderização, empilhamento, links, cursor e rolagem do painel. |
| `test/widget_test.dart` | Painel e apresentação em abas, F5 e erro de formato. |
| `test/utas_uri_test.dart` | Novo: conversão de `utas:`. |
| `pubspec.yaml` | Recebe o `url_launcher`. |
| `README.md` | Documenta o formato de painel, o `kind`, os links, o `UTAS_EXE` e o registro do `utas:`. |
| `.claude/skills/pr-merge-check/scripts/daily.py` | Gera o painel, abre no Utas e ajusta a notificação (fora do Git). |
| `.claude/skills/pr-merge-check/SKILL.md` | Descrição e instruções falam em painel no Utas (fora do Git). |
| `.claude/skills/pr-merge-check/tests/test_daily.py` | Novo: 16 testes pytest (montagem do painel, histórico, `utas:`, notificação) (fora do Git). |
