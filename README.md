# Utas

Visualizador de documentos gerados por IA. Abre dois tipos de JSON: a **apresentação**
de código (etapas com explicação + arquivo + intervalo de linhas, cada uma com o trecho
destacado em verde) e o **painel** (relatório em blocos, seções e itens).

## Instalação

Baixe o instalador da versão mais recente na página de
[Releases](https://github.com/JoaoCasali/Utas/releases).

### Windows

1. Baixe `Utas-Setup-X.Y.Z.exe` e execute. Não precisa de administrador.
2. O instalador não é assinado, então o SmartScreen pode avisar: clique em
   **Mais informações** e depois em **Executar assim mesmo**.
3. Ele instala o Utas para o usuário atual (`%LOCALAPPDATA%\Programs\Utas`), cria o atalho
   no Menu Iniciar (o da área de trabalho é opcional), registra o endereço `utas:` e
   acrescenta a pasta do Utas ao PATH.
4. Abra um **terminal novo** e rode `utas arquivo.json`.

Instalar uma versão nova por cima atualiza o app (se ele estiver aberto, o instalador pede
para fechá-lo). A desinstalação, por Aplicativos instalados, remove o app, os atalhos, o
endereço `utas:` e a entrada do PATH.

### macOS

1. Baixe `Utas-X.Y.Z.dmg`, abra e arraste o **Utas** para **Aplicativos**.
2. O app não é assinado nem notarizado. Na primeira abertura, libere-o em
   Ajustes do Sistema > Privacidade e Segurança > **Abrir Mesmo Assim**, ou, no terminal:
   `xattr -dr com.apple.quarantine /Applications/Utas.app`
3. Para usar o comando `utas` no terminal:
   `sudo ln -sf /Applications/Utas.app/Contents/MacOS/Utas /usr/local/bin/utas`
4. Para usar o comando `utas-scan` (veja [Painel com fonte](#painel-com-fonte-prs-que-se-atualizam)):
   `sudo ln -sf /Applications/Utas.app/Contents/MacOS/utas-scan /usr/local/bin/utas-scan`

O app roda sem o sandbox do macOS, para poder ler os JSONs passados pelo terminal e os
arquivos de código que eles citam.

## Uso

```
utas                       # abre a tela inicial (botão "Abrir JSON")
utas caminho/apresentacao.json
utas a.json b.json         # cada JSON em uma aba
```

O Utas roda em instância única: com ele já aberto, `utas x.json` abre `x.json` numa
aba nova da janela existente e a traz para a frente. Debug e Release são independentes
(portas de loopback 47318 e 47317).

Atalhos: `→` / `Espaço` / `PageDown` próxima · `←` / `PageUp` anterior ·
`Home` / `End` primeira/última · `F5` ou `Ctrl+R` recarrega · `Ctrl+O` abre JSON(s) em nova aba ·
`Ctrl+W` (ou clique do meio) fecha a aba · `Ctrl+Tab` / `Ctrl+PageDown` próxima aba ·
`Ctrl+Shift+Tab` / `Ctrl+PageUp` aba anterior · num painel, `Ctrl+C` (`Cmd+C` no macOS)
copia os itens selecionados e `Esc` limpa a seleção.

## Formato do JSON

Especificação: [`schema/utas.schema.json`](schema/utas.schema.json). Exemplo:
[`examples/demo.json`](examples/demo.json).

```json
{
  "title": "Implementação do login",
  "root": ".",
  "steps": [
    {
      "title": "Middleware",
      "text": "Validamos o token **antes** de liberar a rota.",
      "file": "src/auth/middleware.ts",
      "startLine": 12,
      "endLine": 28,
      "snippet": "export function requireAuth(req, res, next) {\n..."
    }
  ]
}
```

- `text` aceita Markdown.
- Linhas são 1-based e inclusivas.
- Caminhos relativos são resolvidos a partir de `root`; `root` relativo é resolvido
  a partir da pasta do JSON (padrão: a própria pasta do JSON).
- `snippet` é opcional, mas recomendado: se o arquivo mudar depois, o app reencontra
  o trecho e avisa que ele mudou de lugar.

O campo `kind` na raiz diz o tipo do documento: `"apresentacao"` ou, quando ausente, é
apresentação (os JSONs antigos continuam válidos); `"painel"` é painel.

## Painel

Relatório genérico, sem relação com código: blocos lado a lado (empilham quando a janela
é estreita), cada um com seções e itens. Especificação:
[`schema/utas-painel.schema.json`](schema/utas-painel.schema.json). Exemplo:
[`examples/painel.json`](examples/painel.json).

```json
{
  "kind": "painel",
  "title": "Resumo do dia",
  "subtitle": "08/12/2026 09:00",
  "blocks": [
    {
      "title": "PRs abertas",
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
              "tags": ["conflito com a base", "CI falhando: lint"],
              "note": null,
              "details": [{ "text": "api #123 — OPEN", "url": "https://..." }]
            }
          ]
        }
      ]
    },
    { "title": "Outro bloco", "message": "Nenhum item." }
  ]
}
```

- Só `kind`, `blocks`, `sections`, `items` e `items[].title` são obrigatórios. Cada bloco
  precisa de `sections` ou de `message` (texto no lugar das seções).
- `layout` (opcional): `"kanban"` transforma cada bloco numa coluna da altura da tela, com
  rolagem própria e a contagem ao lado do título; em janela estreita, as colunas rolam para
  o lado. O `level` do bloco dá a cor do título da coluna. Sem `layout`, vale `"blocos"`. Exemplo:
  [`examples/kanban.json`](examples/kanban.json).
- O cabeçalho mostra o nome do arquivo e "atualizado em ..."; o caminho completo aparece ao
  passar o mouse. A data é a do `subtitle`, se ele começar com `dd/mm/aaaa`; senão, a da
  última gravação do JSON (ou a da busca, num painel com fonte).
- `level`: `ok` (verde), `warning` (amarelo), `error` (vermelho) ou `neutral` (cinza). O
  padrão da seção é `neutral`; o do item é o da seção. As `tags` usam a cor do item.
- Clicar num item com `url` o seleciona e destaca; clicar de novo desmarca. O botão na
  lateral direita do item o abre no navegador padrão, e um detalhe com `url` abre ao
  clicar. Itens sem `url` não são selecionáveis.
- Com algo selecionado, o topo mostra "Copiar (N)" e o botão de limpar a seleção. A cópia
  é texto simples, uma linha `título - url` por item, na ordem da tela, sem os detalhes;
  depois dela a seleção é limpa. `Ctrl+C` (`Cmd+C` no macOS) também copia, e `Esc` também
  limpa. Cada aba tem a própria seleção, e itens com a mesma `url` contam como um. Numa
  atualização, continua selecionado o que segue no painel.
- `F5` / `Ctrl+R` relê o arquivo (num painel com fonte, busca de novo; veja abaixo). Num
  painel de blocos prontos, os dados novos ficam com quem gerou o painel. Os atalhos de
  etapa não fazem nada numa aba de painel.

### Painel com fonte: PRs que se atualizam

Em vez de `blocks`, o painel pode trazer uma `source`, e o Utas busca os dados sozinho.
Há duas fontes: `github-prs`, desta seção, e `github-cards`, da
[seguinte](#painel-com-fonte-cards-de-um-board). A `github-prs` mostra as suas PRs abertas num kanban de duas colunas: com
impeditivo (com etiquetas do que resolver; um rascunho entra aqui, em amarelo) e sem impeditivo, esta
separada em prontas para merge e aguardando review.
Se alguma PR não puder ser lida, aparece a coluna "Não consegui ler". Exemplo: [`examples/prs.json`](examples/prs.json).

```json
{
  "kind": "painel",
  "title": "PRs abertas",
  "source": { "type": "github-prs", "refreshMinutes": 15, "owner": "minha-org" }
}
```

- `source` e `blocks` são exclusivos: os dois juntos não abrem.
- `refreshMinutes` (opcional): de quantos em quantos minutos o painel se atualiza. Padrão
  15; o mínimo é 5 (um valor menor vira 5). O cabeçalho, ao lado do botão de recarregar,
  mostra "a cada N min" e, se o JSON pediu menos que o mínimo, um ícone de aviso com o
  valor pedido.
- `owner` (opcional): só as PRs deste dono (organização ou usuário).
- `F5`, `Ctrl+R` e o botão de recarregar buscam de novo e reiniciam a contagem. Fechar a
  aba para as buscas. Se uma atualização falhar (sem internet, por exemplo), o painel
  mantém os dados e mostra o aviso com a hora deles.
- A busca usa o [GitHub CLI](https://cli.github.com) (`gh`), que precisa estar instalado e
  autenticado (`gh auth login`). Sem ele, o painel explica o que fazer. O JSON não guarda
  credenciais.

### Painel com fonte: cards de um board

Com a fonte `github-cards`, o Utas lê um board do GitHub Projects, acha as PRs de cada card e
confere se o card está na coluna que as suas regras pedem. Exemplo:
[`examples/cards.json`](examples/cards.json).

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

- `owner` (obrigatório): organização ou usuário dono do board (o login; `@me` não vale).
- `board` (obrigatório): o número do board (o `N` de `github.com/orgs/<org>/projects/N`).
- `watch` (obrigatório): as colunas acompanhadas, com os nomes do campo `Status` do board.
  Entram só os cards que são issues, estão nessas colunas e estão atribuídos a você.
- `rules` (obrigatório): a regra de cada situação; pode omitir situações.
- `refreshMinutes` (opcional): como no painel de PRs, assim como o recarregar e o aviso de falha.

| Situação | Quando |
| --- | --- |
| `noPr` | nenhuma PR encontrada |
| `draft` | todas as PRs abertas são rascunho |
| `ready` | todas as PRs abertas estão prontas para revisão |
| `mixed` | há PR aberta em rascunho e outra pronta |
| `merged` | nenhuma PR aberta e pelo menos uma mergeada |
| `closed` | só há PRs fechadas sem merge |

Cada regra tem `column` (onde o card deve estar), `level` (`error`, o padrão, ou `warning`)
ou os dois. O kanban tem três colunas:

- **Coluna certa:** o card está na coluna da regra.
- **Coluna errada:** está fora dela, com gravidade de erro.
- **Para conferir:** está fora dela, com gravidade de aviso; a situação não tem regra; ou não
  deu para ler as PRs do card.

Uma regra só com `level` diz que a situação é um problema em qualquer coluna. Se o JSON
citar uma coluna que o board não tem, o painel não mostra cards: aponta o nome errado e lista
as colunas do board.

As PRs de um card são as vinculadas à issue dele e as que a citam (na descrição ou num
comentário), destas só as de quem é responsável pelo card. Contam as dos repositórios do dono
do board, então ponha o link da issue na descrição de cada PR.

A fonte usa o GitHub CLI na versão **2.87.0 ou mais nova**, e o login precisa do escopo
`read:project`: `gh auth refresh -s read:project`.

### Pasta padrão dos JSONs

O **Abrir JSON** (`Ctrl+O`) começa numa pasta própria, criada na primeira abertura:

- Windows: `paineis`, dentro da pasta de instalação (`%LOCALAPPDATA%\Programs\Utas\paineis`).
  Reinstalar ou desinstalar não apaga os arquivos dela.
- macOS: `~/Library/Application Support/Utas/paineis`, que sobrevive à troca do app.

### Comando `utas-scan`

O mesmo código que alimenta o painel vira um comando de terminal, sem abrir janela e sem
Python (o instalador do Windows o põe no PATH; no macOS, crie o link como na instalação):

```
utas-scan prs [--owner X]        # imprime em JSON as PRs abertas e seus impeditivos
utas-scan cards painel.json      # imprime em JSON os cards do painel, já conferidos
utas-scan notify painel.json     # notificação do sistema com o resumo; o clique abre o painel
utas-scan pasta                  # cria e imprime a pasta padrão dos JSONs
```

`prs` e `cards` saem com código 0 e o JSON em `stdout`, ou com 1 e a mensagem em `stderr`.
`cards` usa a fonte `github-cards` do painel e traz, por card, `id`, `title`, `url`, `column`,
`expected`, `situation`, `result` (`ok`, `warning` ou `error`), `reason` e `prs`. `notify`
é só das PRs (recusa um painel de cards): lê o `owner` da `source` e também notifica a falha. Sem comando ou com comando
inválido, o uso sai com código 64. Para o aviso diário, agende `utas-scan notify
<pasta>/prs.json` no Agendador de Tarefas (Windows) ou no launchd (macOS). O clique na
notificação usa o endereço `utas:` (Windows) ou o `terminal-notifier` com o Utas
encontrado (macOS: `UTAS_EXE` ou `utas` no PATH).

### Endereço `utas:` (Windows)

`utas:<caminho absoluto em percent-encoding>` abre o arquivo no Utas, por exemplo ao
clicar numa notificação. **O instalador do Windows já registra o endereço**: o passo abaixo
é só para quem gera o app pelo código-fonte. Registre-o para o usuário atual (sem administrador; pode rodar
mais de uma vez):

```
flutter build windows --release
scripts/registrar-protocolo.ps1 [-ExePath caminho\utas.exe]   # padrão: o utas.exe do Release
```

## Skills recomendadas

A pasta [`skills/`](skills/) guarda skills do Claude Code que eu recomendo para usar junto
com o Utas. São **exemplos**: mostram como a IA pode gerar documentos para o Utas abrir, e
vêm sem nada específico de um time ou empresa. Os valores de cada uma estão como
placeholders (`<ENTRE_SINAIS>`), e a própria skill manda a IA configurá-los com você no
primeiro uso.

Para instalar, copie a pasta da skill para `.claude/skills/` do seu projeto ou para
`~/.claude/skills/` e chame a skill (por exemplo, `/pr-merge-check`). No primeiro uso, a IA
roda a checagem da skill, vê o que falta e pergunta o necessário antes de rodar. A
configuração fica na sua cópia e não volta para este repositório.

| Skill | O que faz | Configura no primeiro uso |
| --- | --- | --- |
| [`pr-merge-check`](skills/pr-merge-check/SKILL.md) | Panorama das suas PRs abertas (impeditivos, prontas, aguardando review) num painel do Utas que se atualiza sozinho, com notificação diária opcional | se quer conferir os cards de um board do GitHub Projects, em que modo (automático, personalizado ou os dois), board, colunas e regras; no personalizado, também repositórios e pasta das specs |

A `pr-merge-check` cria na pasta padrão o `prs.json` (painel com fonte `github-prs`) e o
abre no Utas; o Utas busca e atualiza as PRs sozinho, sem Python. Os cards de um board do
GitHub Projects são opcionais, cada modo com o seu arquivo e a sua aba: o automático é um
`cards-auto.json` com a fonte `github-cards` (sem Python) e o personalizado é o `cards.json`
que o `cards.py --write` grava. O aviso diário é só `utas-scan notify`. Ela acha o executável pelo
comando `utas` no PATH.

Os testes das skills ficam em `skills/<skill>/tests/` e rodam com
`.venv/Scripts/python -m pytest skills`.

## Instrução para a IA (colar no CLAUDE.md / prompt)

> Ao terminar uma implementação, gere `.utas/apresentacao.json` seguindo
> `schema/utas.schema.json`, com `"root": ".."`. Cada etapa explica um trecho que você
> escreveu, em ordem lógica de leitura. Inclua `snippet` com o conteúdo exato das
> linhas. Depois execute `utas .utas/apresentacao.json`.

## Desenvolvimento

```
scripts/iniciar.ps1 [a.json ...]               # flutter run -d windows numa janela própria
scripts/parar.ps1                              # fecha o que o iniciar.ps1 abriu
flutter run -d windows -a examples/demo.json   # ou -d macos
flutter test
flutter build windows --release                # build/windows/x64/runner/Release/utas.exe
dart compile exe bin/utas_scan.dart -o build/windows/x64/runner/Release/utas-scan.exe   # comando utas-scan
flutter build macos --release
```

### Soltar uma versão

Os instaladores são gerados pelo GitHub Actions (`.github/workflows/release.yml`) a cada tag
`vX.Y.Z`.

1. Suba `version:` no `pubspec.yaml` (por exemplo, `1.1.0+2`) e faça o commit na `main`.
2. Crie e envie a tag: `git tag v1.1.0` e `git push origin v1.1.0`.
3. Acompanhe o workflow na aba Actions. Ele confere que a tag bate com o `pubspec.yaml`
   (senão falha sem criar Release), roda `flutter analyze` e `flutter test`, gera o
   instalador do Windows (Inno Setup) e o DMG do macOS (com o `utas-scan` de cada sistema; no
   macOS, um binário para Apple e um para Intel, escolhidos por `macos/utas-scan.sh`) e cria um **rascunho** de Release.
4. Na página de Releases, confira os dois arquivos (`Utas-Setup-1.1.0.exe` e
   `Utas-1.1.0.dmg`), escreva as notas e publique.

Se a tag divergir do `pubspec.yaml` ou for preciso refazer: apague o rascunho (se existir) e
a tag (`git tag -d v1.1.0` e `git push origin :refs/tags/v1.1.0`), corrija e repita. Rodar o
workflow de novo com o rascunho já existente falha, então apague o rascunho antes.

Para gerar o instalador do Windows à mão: `flutter build windows --release`,
`dart compile exe bin/utas_scan.dart -o build/windows/x64/runner/Release/utas-scan.exe` (o
instalador leva o `utas-scan.exe` junto) e
`ISCC.exe /DAppVersion=1.1.0 windows\installer\utas.iss` (saída em `build/installer/`).

## Licença

[MIT](LICENSE).
