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
`Ctrl+Shift+Tab` / `Ctrl+PageUp` aba anterior.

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
  "title": "PRs abertas",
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
              "subtitle": "feat/fotos-obra → main",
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
- `level`: `ok` (verde), `warning` (amarelo), `error` (vermelho) ou `neutral` (cinza). O
  padrão da seção é `neutral`; o do item é o da seção. As `tags` usam a cor do item.
- Item ou detalhe com `url` abre no navegador padrão ao clicar (o cursor só muda neles).
- `F5` / `Ctrl+R` relê o arquivo; os dados novos ficam com quem gerou o painel. Os atalhos
  de etapa não fazem nada numa aba de painel.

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
| [`pr-merge-check`](skills/pr-merge-check/SKILL.md) | Panorama das suas PRs abertas (impeditivos, prontas, aguardando review) num painel do Utas, com notificação diária opcional | se quer conferir os cards de um board do GitHub Projects e, se quiser, org, número do board, colunas, repositórios e pasta das specs |

A `pr-merge-check` gera `~/.claude/pr-merge-check-reports/AAAA-MM-DD.json` (e
`latest.json`) e, com `--open`, abre no Utas. Ela acha o executável pela variável de
ambiente `UTAS_EXE` (caminho do `utas.exe`) ou, na falta dela, pelo comando `utas` no PATH.
Sem nenhum dos dois, só avisa e mostra o caminho do painel. O clique na notificação usa o
endereço `utas:` (Windows, depois do registro acima) ou o `-execute` do `terminal-notifier`
(macOS).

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
flutter build macos --release
```

### Soltar uma versão

Os instaladores são gerados pelo GitHub Actions (`.github/workflows/release.yml`) a cada tag
`vX.Y.Z`.

1. Suba `version:` no `pubspec.yaml` (por exemplo, `1.1.0+2`) e faça o commit na `main`.
2. Crie e envie a tag: `git tag v1.1.0` e `git push origin v1.1.0`.
3. Acompanhe o workflow na aba Actions. Ele confere que a tag bate com o `pubspec.yaml`
   (senão falha sem criar Release), roda `flutter analyze` e `flutter test`, gera o
   instalador do Windows (Inno Setup) e o DMG do macOS e cria um **rascunho** de Release.
4. Na página de Releases, confira os dois arquivos (`Utas-Setup-1.1.0.exe` e
   `Utas-1.1.0.dmg`), escreva as notas e publique.

Se a tag divergir do `pubspec.yaml` ou for preciso refazer: apague o rascunho (se existir) e
a tag (`git tag -d v1.1.0` e `git push origin :refs/tags/v1.1.0`), corrija e repita. Rodar o
workflow de novo com o rascunho já existente falha, então apague o rascunho antes.

Para gerar o instalador do Windows à mão: `flutter build windows --release` e
`ISCC.exe /DAppVersion=1.1.0 windows\installer\utas.iss` (saída em `build/installer/`).

## Licença

[MIT](LICENSE).
