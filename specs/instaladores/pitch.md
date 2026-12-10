# Pitch: Instaladores do Utas (Windows e macOS)

## 🧠 Problema

Hoje, para usar o Utas, a pessoa precisa clonar o repositório, instalar o Flutter e gerar o app na própria máquina. Depois disso, ainda faz à mão o que deixa o Utas útil no dia a dia: colocar o comando `utas` no PATH (ou definir uma variável de ambiente para a skill achar o app) e rodar um script para registrar o endereço `utas:` usado pelo clique na notificação.

O repositório é público, mas não há nada pronto para baixar. Quem não desenvolve em Flutter não consegue usar o Utas, e quem desenvolve repete os mesmos passos a cada versão. No macOS é pior: além de gerar o app, o Utas roda isolado pelo sistema e não consegue ler os arquivos que recebe pelo terminal nem o código citado na apresentação.

## 💡 Solução Proposta

Cada versão do Utas passa a sair com um instalador para Windows e um para macOS, publicados numa Release do GitHub. Basta baixar e instalar, sem Flutter e sem permissão de administrador no Windows.

No Windows, o instalador deixa o Utas pronto para uso: atalho no Menu Iniciar, comando `utas` no terminal e endereço `utas:` registrado. Instalar uma versão nova por cima atualiza tudo, e desinstalar remove tudo. No macOS, o instalador é a imagem de disco de sempre, com o Utas para arrastar para Aplicativos.

Os instaladores são gerados automaticamente quando uma versão é marcada no repositório. A geração roda a análise e os testes antes e para se algo falhar. O resultado fica num rascunho de Release para conferência antes de publicar.

O valor está em qualquer pessoa conseguir usar o Utas em poucos cliques e em cada versão nova sair sem trabalho manual de empacotamento.

---

## 🧩 Principais Elementos

### 💼 Instalador do Windows

Um instalador comum, de assistente, que instala o Utas só para o usuário atual, sem pedir administrador. Ao terminar, o Utas fica:

- no Menu Iniciar, com a opção (desmarcada por padrão) de criar também um atalho na área de trabalho;
- disponível como comando `utas` em qualquer terminal novo, inclusive para a skill pr-merge-check, que passa a achar o app sem configuração extra;
- registrado para o endereço `utas:`, para que o clique na notificação abra o painel.

O instalador e o app aparecem como "Utas", com editor "João Casali", tanto no assistente quanto em "Aplicativos instalados". O título da janela também passa a ser "Utas".

Instalar uma versão nova com o Utas aberto mostra um aviso e fecha o app antes de substituir os arquivos, mantendo uma instalação só. Desinstalar remove o app, os atalhos, o comando `utas` do PATH e o registro do endereço `utas:`.

O instalador não é assinado. Na primeira execução, o Windows mostra o aviso do SmartScreen, e o README explica como seguir.

**Definição de pronto:**

- [ ] Rodar o instalador numa conta sem administrador instala o Utas sem pedir elevação.
- [ ] O assistente e "Aplicativos instalados" mostram o nome "Utas", a versão certa e o editor "João Casali".
- [ ] Depois de instalar, o Utas aparece no Menu Iniciar; o atalho na área de trabalho só é criado quando a opção é marcada.
- [ ] Num terminal aberto depois da instalação, `utas examples/demo.json` abre a apresentação.
- [ ] Com o Utas instalado e sem a variável de ambiente da skill, a pr-merge-check abre o painel no Utas.
- [ ] Abrir um endereço `utas:` (por exemplo, pela caixa Executar) abre o arquivo no Utas instalado.
- [ ] A janela do Utas tem o título "Utas".
- [ ] Instalar uma versão nova com o Utas aberto avisa, fecha o app e conclui; continua existindo uma única entrada em "Aplicativos instalados".
- [ ] Instalar de novo por cima não duplica o Utas no PATH.
- [ ] Desinstalar remove o app, os atalhos, a entrada do PATH e o endereço `utas:`; um terminal novo não acha mais o comando `utas`.

### 💼 Instalador do macOS

Uma imagem de disco com o Utas e um atalho para a pasta Aplicativos, no padrão "arraste para instalar". O app aparece como "Utas" no Finder, no Dock e no menu.

O Utas deixa de rodar isolado pelo sistema no macOS. Assim, ele lê qualquer JSON recebido pelo terminal e os arquivos de código citados na apresentação, como no Windows.

O comando `utas` no terminal não é criado pelo instalador. O README mostra o comando, executado uma vez, que cria o atalho do terminal para o app instalado (pede a senha do usuário). O app não é assinado. Na primeira abertura, o macOS bloqueia o Utas, e o README explica como liberar.

**Definição de pronto:**

- [ ] Abrir a imagem de disco mostra o Utas e o atalho para Aplicativos; arrastar instala o app.
- [ ] O app aparece como "Utas" no Finder, no Dock e na barra de menu.
- [ ] Depois de liberado conforme o README, o Utas abre normalmente.
- [ ] Depois do comando do README, `utas examples/demo.json` no terminal abre a apresentação, com o trecho de código destacado.
- [ ] Com o Utas já aberto, `utas x.json` abre o arquivo numa aba nova da mesma janela.
- [ ] O app roda em Macs com processador Apple e Intel.

### 💼 Geração automática da Release

Marcar uma versão no repositório (por exemplo, `v1.2.0`) dispara a geração. Antes de gerar qualquer instalador, ela confere se a versão marcada é a mesma declarada no projeto, roda a análise e os testes do app e para no primeiro problema.

Se tudo passar, gera o instalador do Windows e a imagem de disco do macOS e cria um rascunho de Release com os dois arquivos, nomeados com a versão. O rascunho não é publicado sozinho: a publicação, com as notas da versão, é manual.

O fluxo para soltar uma versão (subir a versão no projeto, marcar, conferir e publicar o rascunho) fica descrito no README.

**Definição de pronto:**

- [ ] Marcar uma versão igual à do projeto gera um rascunho de Release com o instalador do Windows e a imagem de disco do macOS, os dois com a versão no nome.
- [ ] Marcar uma versão diferente da do projeto faz a geração falhar com uma mensagem que mostra as duas versões, sem criar Release.
- [ ] Uma falha de análise ou de teste interrompe a geração, sem criar Release.
- [ ] O rascunho não fica público até ser publicado à mão.
- [ ] Os arquivos baixados do rascunho instalam conforme os critérios dos dois elementos acima.

### 💼 README

O README ganha uma seção de instalação no início, voltada a quem só quer usar o Utas: onde baixar, como passar pelo aviso do Windows e pelo bloqueio do macOS, e o comando que cria o `utas` no terminal do macOS. A seção de desenvolvimento ganha o passo a passo para soltar uma versão. As instruções de registrar o endereço `utas:` à mão passam a valer só para quem gera o app pelo código-fonte.

**Definição de pronto:**

- [ ] Uma pessoa sem Flutter instala e usa o Utas no Windows e no macOS seguindo só o README.
- [ ] O README descreve como soltar uma versão, do ajuste da versão à publicação do rascunho.
- [ ] O README deixa claro que registrar o endereço `utas:` à mão só é preciso sem o instalador.

---

## 🕳️ Tocas de Coelho

**P: Para quais sistemas?**
R: Windows e macOS. Linux fica fora.

**P: Qual formato de instalador no Windows?**
R: Inno Setup, instalação por usuário, sem administrador. MSIX foi descartado por exigir certificado e limitar PATH e registro; ZIP portátil, por deixar a integração manual.

**P: Onde os instaladores são gerados?**
R: Só no GitHub Actions, disparado por tag de versão. Não há script local de empacotamento.

**P: O que o instalador do Windows integra?**
R: Comando `utas` no PATH, endereço `utas:` e atalho no Menu Iniciar. Atalho na área de trabalho é opcional e vem desmarcado. Associação com arquivos `.json` fica fora.

**P: Os instaladores são assinados?**
R: Não. O README explica como passar pelo aviso do SmartScreen e pelo bloqueio do Gatekeeper. Assinatura e notarização ficam fora.

**P: Como fica o comando `utas` no macOS?**
R: Instrução no README para criar o link simbólico uma vez. O DMG não cria o comando, e não haverá `.pkg`.

**P: O Utas continua em sandbox no macOS?**
R: Não. O sandbox só é obrigatório na Mac App Store e impede ler arquivos recebidos pelo terminal e o código citado na apresentação. Ele é desligado.

**P: De onde vem a versão?**
R: Do `pubspec.yaml`. A tag (`vX.Y.Z`) precisa ser igual à versão do pubspec, sem o número de build; se divergir, o CI falha.

**P: A Release sai publicada?**
R: Não. Sai como rascunho, e a publicação com as notas é manual.

**P: E se o Utas estiver aberto durante a atualização?**
R: O instalador avisa e fecha o app antes de substituir. A desinstalação remove app, atalhos, PATH e endereço `utas:`. O endereço é removido mesmo que, depois da instalação, alguém o tenha apontado para um build pelo código-fonte com o `registrar-protocolo.ps1`; nesse caso, basta rodar o script de novo.

**P: O CI roda análise e testes?**
R: Sim, `flutter analyze` e `flutter test`, e uma falha bloqueia a Release. Os testes das skills (pytest) ficam fora do CI deste pitch.

**P: Qual nome e editor aparecem?**
R: "Utas" e "João Casali". O título da janela e os metadados do executável no Windows e do app no macOS passam a dizer "Utas". O comando no terminal continua `utas`, em minúsculas.

## 🔧 Detalhes Técnicos

**Estado atual**

- Não existe `.github/` nem nenhum script de empacotamento. O build é manual: `flutter build windows --release` gera `build/windows/x64/runner/Release/` (o `utas.exe` + `flutter_windows.dll` + DLLs dos plugins + pasta `data/`). O instalador precisa levar a pasta inteira, não só o `.exe`.
- Versão em `pubspec.yaml`: `version: 1.0.0+1`. O Flutter já repassa a versão para o `.exe` (`FLUTTER_VERSION*` em `windows/runner/Runner.rc`) e para o `.app` (`FLUTTER_BUILD_NAME`).
- Flutter local: 3.44.4 stable. O CI deve fixar a mesma versão (por exemplo, `subosito/flutter-action` com `flutter-version: 3.44.4`).
- `scripts/registrar-protocolo.ps1` grava em `HKCU\Software\Classes\utas`: `(default)=URL:Utas`, `URL Protocol=""` e `shell\open\command = "<exe>" "%1"`. O instalador replica isso na seção `[Registry]` do Inno, com `Flags: uninsdeletekey` na chave `utas`. O script continua no repositório para quem gera pelo código-fonte.
- `lib/services/utas_uri.dart` (`pathFromUtasArg`) já trata o argumento `utas:` recebido. Não precisa mudar.
- `lib/services/single_instance.dart`: Release escuta na porta de loopback 47317. A segunda instância (`utas x.json` com o app aberto) entrega os caminhos e sai, o que já cobre o critério da aba nova. No macOS, depende do entitlement `com.apple.security.network.server`, presente nos dois arquivos de entitlements.
- `skills/pr-merge-check/scripts/daily.py` (`find_utas`) usa `UTAS_EXE` ou `shutil.which("utas")`. Com o diretório de instalação no PATH do usuário, `which` acha o `utas.exe` sem mudança na skill.

**Windows (Inno Setup)**

- Script `windows/installer/utas.iss` (UTF-8 com BOM, por causa do acento), compilado no CI com `ISCC.exe`, passando a versão por `/DAppVersion=X.Y.Z`; sem o parâmetro, a versão é `0.0.0-dev`, para compilar à mão. O CI usa o `ISCC.exe` de `Program Files (x86)\Inno Setup 6` se existir e, senão, instala com `choco install innosetup`. Assistente em português do Brasil e inglês, pelo idioma do sistema.
- `PrivilegesRequired=lowest`, `DefaultDirName={localappdata}\Programs\Utas`, `AppName=Utas`, `AppPublisher=João Casali`, `AppId={{D86D05CC-F1E2-4D2A-B7FF-73445C53C245}`, fixo e marcado no script como "nunca altere" (é ele que faz a versão nova substituir a antiga em vez de criar outra entrada).
- `CloseApplications=yes` (Restart Manager) cobre o "avisa e fecha o app".
- O Inno não tem suporte nativo a PATH. Em `[Code]`, `CurStepChanged(ssPostInstall)` acrescenta `{app}` a `HKCU\Environment\Path` (gravado como `REG_EXPAND_SZ`) só se `TemNoPath` não achar a pasta (comparação sem maiúsculas e sem a barra final). Na desinstalação, `CurUninstallStepChanged(usPostUninstall)` regrava o PATH por `SemNoPath`, que tira só essa entrada (e descarta entradas vazias). `ChangesEnvironment=yes` avisa os outros processos (terminais novos enxergam o PATH; os já abertos, não).
- `[Tasks]` com `desktopicon` e `Flags: unchecked`. `[Icons]` para `{userprograms}\Utas` e, com a task, `{userdesktop}\Utas`.
- Saída: `build/installer/Utas-Setup-X.Y.Z.exe`. Ícone: `windows/runner/resources/app_icon.ico`.
- Nome e editor no executável: em `windows/runner/Runner.rc`, `CompanyName` vira `João Casali`, `ProductName` e `FileDescription` viram `Utas`, e `LegalCopyright` passa a ter o nome dele. O arquivo `.rc` precisa continuar compilando com o acento (conferir a codificação do arquivo). Título da janela: `window.Create(L"utas", ...)` em `windows/runner/main.cpp` vira `L"Utas"`. `BINARY_NAME` em `windows/CMakeLists.txt` continua `utas`, para manter o comando e o `utas.exe`.

**macOS**

- Sandbox: `com.apple.security.app-sandbox` saiu de `macos/Runner/Release.entitlements` e `macos/Runner/DebugProfile.entitlements`. O Debug mantém `allow-jit` e `network.server`; o Release ganhou `network.server` (inócuo sem sandbox, deixa explícito o uso da porta 47317).
- Nome: `PRODUCT_NAME = Utas` em `macos/Runner/Configs/AppInfo.xcconfig`, o que muda o bundle para `Utas.app` e o executável interno para `Utas`; as referências fixas a `utas.app` e o `TEST_HOST` no `project.pbxproj` e no `Runner.xcscheme` acompanham. `PRODUCT_COPYRIGHT = Copyright © 2026 João Casali`. `PRODUCT_BUNDLE_IDENTIFIER` (`com.utas.utas`) não muda.
- Comando no README: `sudo ln -sf /Applications/Utas.app/Contents/MacOS/Utas /usr/local/bin/utas`. Os argumentos chegam ao `main` do Dart como no Windows. Isso é dedução: verificar num Mac se a janela abre e se a segunda instância entrega o arquivo.
- DMG: `hdiutil create -format UDZO` a partir de uma pasta temporária com `Utas.app` e um link para `/Applications`, sem dependência extra. Saída: `Utas-X.Y.Z.dmg`.
- Liberar o app sem assinatura: no macOS atual, abrir uma vez, depois Ajustes do Sistema > Privacidade e Segurança > "Abrir Mesmo Assim"; alternativa no terminal: `xattr -dr com.apple.quarantine /Applications/Utas.app`.
- O `flutter build macos --release` deve gerar binário universal (arm64 + x86_64). O CI confere com `lipo -archs` e falha se faltar uma das duas.
- Endereço `utas:` no macOS fica fora: a skill usa o `-execute` do `terminal-notifier` no macOS, e o `Info.plist` não declara `CFBundleURLTypes`.

**CI (`.github/workflows/release.yml`)**

- Gatilho: `push` de tags `v*`.
- Flutter fixado em `3.44.4` (`subosito/flutter-action@v2`). Permissão do workflow `contents: read`; só o job `release` tem `contents: write`.
- Job `verificar` (`ubuntu-latest`): lê `version:` do `pubspec.yaml`, tira o `+build` e compara com a tag sem `v`. Se divergir, falha com `Tag vA.B.C diferente da versão do pubspec.yaml (X.Y.Z)`. Depois, `flutter analyze` e `flutter test`. Exporta a versão; os jobs de build dependem dele (`needs`).
- `build-windows` (`windows-latest`): `flutter build windows --release`, compilar o `.iss` e subir o `.exe` como artifact.
- `build-macos` (`macos-latest`): `flutter build macos --release`, checagem `lipo -archs`, gerar o DMG e subir como artifact.
- `release` (`needs` os dois builds): baixa os artifacts e roda `gh release create <tag> --draft --title <tag>` com os dois arquivos. Rodar de novo com o rascunho já existente falha: apaga-se o rascunho e roda de novo (README).

### Arquivos Relevantes

| Arquivo | Contexto |
| ------- | -------- |
| `pubspec.yaml` | Fonte da versão (`version:`), comparada com a tag no CI |
| `windows/CMakeLists.txt` | `BINARY_NAME "utas"`: nome do executável, que continua minúsculo |
| `windows/runner/Runner.rc` | Metadados do `.exe` (empresa, produto, copyright), que passam a "Utas" / "João Casali" |
| `windows/runner/main.cpp` | Título da janela (`L"utas"` → `L"Utas"`) |
| `windows/installer/utas.iss` | Instalador Inno Setup: metadados, arquivos, atalhos, endereço `utas:` e `[Code]` do PATH |
| `.github/workflows/release.yml` | Workflow da Release: `verificar`, `build-windows`, `build-macos`, `release` (rascunho) |
| `windows/runner/resources/app_icon.ico` | Ícone do instalador e dos atalhos |
| `scripts/registrar-protocolo.ps1` | Referência das chaves do endereço `utas:` que o instalador replica; continua para builds pelo código-fonte |
| `lib/services/utas_uri.dart` | Tratamento do argumento `utas:` (sem mudança) |
| `lib/services/single_instance.dart` | Instância única por porta de loopback; base do critério "abre em aba nova" e do entitlement de rede no macOS |
| `lib/main.dart` | Recebe os argumentos da linha de comando (`main(List<String> args)`) |
| `macos/Runner/Release.entitlements` | Sandbox a remover no build distribuído |
| `macos/Runner/DebugProfile.entitlements` | Sandbox a remover no debug, para manter o comportamento igual |
| `macos/Runner/Configs/AppInfo.xcconfig` | `PRODUCT_NAME` e `PRODUCT_COPYRIGHT` (nome "Utas" e editor) |
| `macos/Runner.xcodeproj/project.pbxproj`, `macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme` | Referências ao bundle `Utas.app` e `TEST_HOST` |
| `macos/Runner/Info.plist` | Sem `CFBundleURLTypes`; o endereço `utas:` no macOS fica fora |
| `skills/pr-merge-check/scripts/daily.py` | `find_utas` acha o app pelo PATH; nenhuma mudança esperada |
| `README.md` | Nova seção de instalação, fluxo de Release e ajuste das instruções de `utas:` |
