# Plano: Instaladores do Utas (Windows e macOS)

## Contexto

Spec: `specs/instaladores/pitch.md`. Hoje o Utas só roda para quem clona, instala o Flutter e faz o build, e a integração (PATH, endereço `utas:`) é manual. No macOS o sandbox impede ler os JSONs recebidos pelo terminal e o código citado. Esta entrega cria um instalador Inno Setup para Windows (por usuário, sem admin, com PATH, `utas:` e atalhos), uma imagem de disco para macOS (sem sandbox, nome "Utas") e um workflow do GitHub Actions que, a cada tag `vX.Y.Z`, confere a versão, roda análise e testes, gera os dois instaladores e cria um rascunho de Release. O README ganha instalação para usuários e o fluxo de soltar versão.

Depois de aprovado, este plano é gravado em `specs/instaladores/plan.md` para o `/implementar`.

## Branch

- Nome: `feat/instaladores`
- Base: `main`

## Decisões de desenho (dentro do que o pitch fixa)

- **Idiomas do assistente do Windows:** `brazilianportuguese` e `english` (arquivos que já vêm com o Inno), escolha automática pelo idioma do sistema (`ShowLanguageDialog=auto`). O pitch não fixa isso; é decisão do plano.
- **AppId:** um GUID gerado uma vez na execução (`[guid]::NewGuid()`), gravado no `.iss` com comentário "nunca altere".
- **Versão no `.iss`:** `#ifndef AppVersion` → `#define AppVersion "0.0.0-dev"`, para o script compilar também à mão; o CI passa `/DAppVersion=X.Y.Z`.
- **PATH:** `[Registry]` não é usado para o PATH (sobrescreveria). Em `[Code]`: `CurStepChanged(ssPostInstall)` lê `HKCU\Environment\Path`, acrescenta `{app}` só se não houver entrada igual (comparação sem diferenciar maiúsculas e ignorando `\` final) e grava como `REG_EXPAND_SZ`; `CurUninstallStepChanged(usPostUninstall)` remove só essa entrada. `ChangesEnvironment=yes`.
- **Inno Setup no CI:** não confiar que vem no runner. Passo que usa o `ISCC.exe` se existir em `${env:ProgramFiles(x86)}\Inno Setup 6\` e, senão, `choco install innosetup -y`.
- **Arquiteturas no macOS:** a dedução do pitch (build universal por padrão) vira checagem no CI: `lipo -archs` precisa listar `x86_64` e `arm64`, senão o job falha.
- **Nome do bundle:** além do `PRODUCT_NAME`, atualizar as referências fixas `utas.app` / `TEST_HOST .../utas` no `project.pbxproj` e no `Runner.xcscheme` para `Utas.app` / `Utas`, para o projeto não ficar com nomes divergentes.
- **Release:** `gh release create "$TAG" --draft --title "$TAG" --repo "$GITHUB_REPOSITORY" <arquivos>` com `GH_TOKEN`. Re-executar o workflow com o rascunho já existente falha; nesse caso apaga-se o rascunho e roda de novo (documentado no README).

## Tarefas

### 1. Nome e editor no Windows
- `windows/runner/Runner.rc`: `CompanyName` = `João Casali`, `FileDescription` e `ProductName` = `Utas`, `LegalCopyright` = `Copyright (C) 2026 João Casali`. O arquivo já tem `#pragma code_page(65001)`; salvar em UTF-8 (sem BOM) e conferir que o build compila com o acento. `InternalName` e `OriginalFilename` continuam `utas`/`utas.exe`.
- `windows/runner/main.cpp`: `window.Create(L"Utas", ...)`.

### 2. Instalador do Windows
- `windows/installer/utas.iss` (novo): `AppName=Utas`, `AppPublisher=João Casali`, `AppVersion={#AppVersion}`, `AppId` fixo, `PrivilegesRequired=lowest`, `DefaultDirName={localappdata}\Programs\Utas`, `DisableProgramGroupPage=yes`, `CloseApplications=yes`, `ChangesEnvironment=yes`, `SetupIconFile` e `UninstallDisplayIcon` com `app_icon.ico`/`{app}\utas.exe`, `OutputBaseFilename=Utas-Setup-{#AppVersion}`, `ArchitecturesAllowed=x64compatible`, `ArchitecturesInstallIn64BitMode=x64compatible`. Arquivo `.iss` salvo em UTF-8 com BOM (exigência do Inno para o acento).
- `[Files]`: tudo de `build\windows\x64\runner\Release\*` com `recursesubdirs createallsubdirs ignoreversion`.
- `[Tasks]` `desktopicon` com `Flags: unchecked`; `[Icons]` `{userprograms}\Utas` e `{userdesktop}\Utas` (task).
- `[Registry]` em `HKCU\Software\Classes\utas`: `(default)=URL:Utas`, `URL Protocol=""`, `shell\open\command` = `"{app}\utas.exe" "%1"`, com `uninsdeletekey` na chave `utas` (mesmo conteúdo do `scripts/registrar-protocolo.ps1`).
- `[Code]` do PATH conforme as decisões.

### 3. macOS: sandbox e nome
- `macos/Runner/Release.entitlements`: sem `app-sandbox`; manter `network.server` (inócuo sem sandbox, deixa explícito o uso da porta 47317).
- `macos/Runner/DebugProfile.entitlements`: sem `app-sandbox`; mantém `allow-jit` e `network.server`.
- `macos/Runner/Configs/AppInfo.xcconfig`: `PRODUCT_NAME = Utas`, `PRODUCT_COPYRIGHT = Copyright © 2026 João Casali`.
- `macos/Runner.xcodeproj/project.pbxproj` e `xcshareddata/xcschemes/Runner.xcscheme`: `utas.app` → `Utas.app` e `TEST_HOST .../Utas`.

### 4. Workflow de Release
- `.github/workflows/release.yml` (novo), gatilho `push: tags: ['v*']`, `subosito/flutter-action@v2` com `flutter-version: 3.44.4`, `channel: stable`, `cache: true`.
- `verificar` (`ubuntu-latest`): lê `version:` do `pubspec.yaml`, corta o `+build`, compara com `${GITHUB_REF_NAME#v}`; divergente → `::error::Tag vA.B.C diferente da versão do pubspec.yaml (X.Y.Z)` e `exit 1`. Depois `flutter pub get`, `flutter analyze`, `flutter test`. Exporta a versão como output.
- `build-windows` (`windows-latest`, `needs: verificar`): `flutter build windows --release`, localizar/instalar o Inno, `ISCC.exe /DAppVersion=<versão> windows\installer\utas.iss`, `upload-artifact` do `Utas-Setup-<versão>.exe`.
- `build-macos` (`macos-latest`, `needs: verificar`): `flutter build macos --release`, checagem `lipo -archs`, pasta temporária com `Utas.app` + `ln -s /Applications`, `hdiutil create -volname Utas -srcfolder <pasta> -ov -format UDZO Utas-<versão>.dmg`, `upload-artifact`.
- `release` (`ubuntu-latest`, `needs` os dois builds, `permissions: contents: write`): `download-artifact` e `gh release create ... --draft`.
- Permissões no nível do workflow: `contents: read`; só o job `release` sobe para `write`.

### 5. README
- Seção **Instalação** logo no início: link para a página de Releases; Windows (baixar `Utas-Setup-X.Y.Z.exe`, SmartScreen: "Mais informações" → "Executar assim mesmo"; o que o instalador faz; abrir terminal novo); macOS (arrastar para Aplicativos, liberar pelo Ajustes do Sistema > Privacidade e Segurança > "Abrir Mesmo Assim" ou `xattr -dr com.apple.quarantine /Applications/Utas.app`, e `sudo ln -sf /Applications/Utas.app/Contents/MacOS/Utas /usr/local/bin/utas`).
- `### Endereço utas: (Windows)`: deixar claro que é só para quem gera pelo código-fonte; o instalador já registra.
- **Desenvolvimento** ganha **Soltar uma versão**: subir `version:` no `pubspec.yaml`, commit na `main`, `git tag vX.Y.Z` + `git push origin vX.Y.Z`, acompanhar o Actions, conferir/baixar os arquivos do rascunho, escrever as notas e publicar; o que fazer se a versão divergir ou se precisar refazer (apagar rascunho e tag).

## Verificação

- App: `flutter analyze` e `flutter test` (as mudanças de runner/entitlements não afetam os testes, mas a linha de base precisa continuar verde).
- Windows, local: `flutter build windows --release` (confere que o `.rc` com acento compila); propriedades do `utas.exe` mostram "Utas"/"João Casali"; título da janela "Utas". Com o Inno instalado localmente (`winget install JRSoftware.InnoSetup`), `ISCC /DAppVersion=1.0.0 windows\installer\utas.iss` e conferir os critérios do pitch: instala sem UAC; "Aplicativos instalados" com nome/versão/editor; Menu Iniciar e atalho opcional; terminal novo com `utas examples/demo.json`; `daily.py --open` sem `UTAS_EXE`; `Start-Process "utas:<caminho codificado>"`; reinstalar com o app aberto (aviso, fecha, uma entrada só, PATH sem duplicar, conferir `HKCU\Environment\Path`); desinstalar (PATH, chave `utas`, atalhos e pasta removidos; terminal novo sem `utas`).
- Workflow: `actionlint` se disponível. O teste real exige push de uma tag — fica a cargo do usuário depois do merge (sugestão: tag com versão divergente primeiro para ver a falha, depois a certa; apagar o rascunho se for teste).
- **Não verificável aqui:** tudo do macOS (DMG, nome no Finder/Dock, liberação, `utas` no terminal, segunda instância, Intel/Apple). Fica como pendente de teste num Mac no handoff, com a checagem `lipo` do CI cobrindo as arquiteturas.

## Andamento

Branch: `feat/instaladores`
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

- [x] 1. Nome, editor e título no Windows (Runner.rc em UTF-8 com acento; `L"Utas"`) e conferir com `flutter build windows --release` | atende: Windows "nome/versão/editor", "título Utas" | arquivos: `windows/runner/Runner.rc`, `windows/runner/main.cpp`
- [x] 2. Script Inno Setup: cabeçalho (AppId fixo, por usuário, sem admin, CloseApplications, ChangesEnvironment, idiomas, ícone, saída `Utas-Setup-<versão>`), `[Files]`, `[Tasks]`/`[Icons]` (Menu Iniciar, área de trabalho desmarcada) e `[Registry]` do endereço `utas:` com `uninsdeletekey` | atende: Windows "sem elevação", "nome/versão/editor", "Menu Iniciar/atalho opcional", "endereço utas:", "versão nova com app aberto, uma entrada", "desinstalar remove app/atalhos/utas:" | arquivos: `windows/installer/utas.iss`
- [x] 3. `[Code]` do PATH no `.iss`: acrescenta `{app}` em `HKCU\Environment\Path` sem duplicar (REG_EXPAND_SZ) e remove só essa entrada na desinstalação; compilar com ISCC se disponível | atende: Windows "`utas` no terminal", "pr-merge-check sem variável", "não duplica no PATH", "desinstalar remove PATH" | arquivos: `windows/installer/utas.iss`
- [x] 4. macOS: tirar o sandbox dos dois entitlements (Release ganha `network.server`), `PRODUCT_NAME = Utas` e copyright, e `utas.app`/`TEST_HOST` → `Utas` no pbxproj e no xcscheme | atende: macOS "nome Utas no Finder/Dock/menu", "`utas` no terminal com código destacado", "segunda instância em aba nova" | arquivos: `macos/Runner/Release.entitlements`, `macos/Runner/DebugProfile.entitlements`, `macos/Runner/Configs/AppInfo.xcconfig`, `macos/Runner.xcodeproj/project.pbxproj`, `macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme`
- [x] 5. Workflow `release.yml`: job `verificar` (versão da tag × pubspec com erro mostrando as duas, `flutter analyze`, `flutter test`) | atende: Release "versão diferente falha sem Release", "falha de análise/teste interrompe" | arquivos: `.github/workflows/release.yml`
- [x] 6. Workflow: jobs `build-windows` (build, Inno localizado ou instalado, ISCC com versão, artifact), `build-macos` (build, `lipo -archs` com x86_64 e arm64, DMG com link para Aplicativos, artifact) e `release` (rascunho com `gh release create --draft`, `contents: write` só nele); `actionlint` se disponível | atende: Release "rascunho com os dois arquivos com versão no nome", "rascunho não público", "arquivos instalam"; macOS "DMG com atalho para Aplicativos", "Apple e Intel" | arquivos: `.github/workflows/release.yml`
- [x] 7. README: seção Instalação (Windows com SmartScreen; macOS com liberação e `ln -sf`), `utas:` à mão só sem instalador, e "Soltar uma versão" em Desenvolvimento | atende: README (os três itens); macOS "liberado conforme o README abre", "comando do README" | arquivos: `README.md`

### Observações

- Contextualização: o código bate com o plano (Runner.rc em ASCII com `#pragma code_page(65001)`, título `L"utas"` em main.cpp, `PRODUCT_NAME = utas`, referências `utas.app` no pbxproj e no xcscheme, `version: 1.0.0+1`, sem `.github/`, `find_utas` usa `UTAS_EXE`/`which`).
- Contextualização: o plano diz "manter `network.server`" no `Release.entitlements`, mas hoje ele só tem `app-sandbox`; a tarefa 3 na prática **adiciona** `network.server` (como o pitch prevê).
- Contextualização: os critérios do macOS e os que dependem de push de tag não são verificáveis nesta máquina (Windows); ficam para a Verificação manual do handoff, como o plano já prevê.
- Execução: `ISCC` instalado via winget e script compilado; teste local de instalar duas vezes e desinstalar (silencioso): PATH sem duplicar e sem a entrada ao desinstalar, chave `utas:` e pasta removidas. `actionlint` indisponível; workflow só conferido na leitura. macOS não verificável aqui.
- Pre-flight: app ok (flutter analyze sem problemas, flutter test 28 passaram), skills não rodado (o plano não mexe nas skills).
- Review C1.1: sem problemas (revisão manual do diff; a skill code-review não foi rodada pelo revisor). Pendente de verificação real: macOS e disparo do workflow por tag.
