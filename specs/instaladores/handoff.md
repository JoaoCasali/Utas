# Handoff: Instaladores do Utas (Windows e macOS)

## Estado na conclusão

Concluída. Foram entregues:

- o instalador Inno Setup do Windows (`windows/installer/utas.iss`): instalação por usuário, sem administrador, com PATH, endereço `utas:`, Menu Iniciar e atalho opcional na área de trabalho;
- no Windows, nome "Utas" e editor "João Casali" no `.exe` e na janela;
- no macOS, o app sem sandbox e com o nome `Utas.app`;
- o workflow `.github/workflows/release.yml`, que confere a versão, roda análise e testes, gera o instalador e o DMG e cria um rascunho de Release;
- o README com instalação e "Soltar uma versão".

Resultados da verificação:

- **Review C1.1:** sem bugs. O revisor fez uma revisão manual e não rodou a skill code-review.
- **Testes do app:** `flutter analyze` limpo e `flutter test` com 28 testes passando.
- **Testes locais do instalador:** `flutter build windows --release` compila com o acento e o ISCC 6.7.3 gera `Utas-Setup-1.0.0.exe`. Instalei em silêncio duas vezes e desinstalei: o PATH não duplicou, e a entrada do PATH, a chave `utas` e a pasta foram removidas.

## Pendências

Nenhuma.

## A confirmar antes do merge

Nada.

## Fluxo de ponta a ponta

1. **Soltar uma versão:** subir `version:` no `pubspec.yaml`, fazer commit na `main` e depois `git tag vX.Y.Z` e `git push origin vX.Y.Z`.
2. **`verificar` (Ubuntu):** compara a tag com o `pubspec.yaml`, sem o `+build`. Se forem diferentes, falha com `Tag v… diferente da versão do pubspec.yaml (…)`. Depois roda `flutter analyze` e `flutter test`. Uma falha aqui impede os builds e a Release.
3. **`build-windows`:** roda `flutter build windows --release`, acha ou instala o Inno Setup e roda `ISCC /DAppVersion=X.Y.Z`. O resultado, `Utas-Setup-X.Y.Z.exe`, sobe como artifact.
4. **`build-macos`:** roda `flutter build macos --release` e confere com `lipo -archs` que o binário tem `x86_64` e `arm64`. Monta o DMG com `Utas.app` e um link para Aplicativos. O resultado, `Utas-X.Y.Z.dmg`, sobe como artifact.
5. **`release`:** cria a Release como rascunho, com os dois arquivos. A publicação, com as notas, é manual.
6. **Usuário no Windows:** baixa e executa o instalador, passando pelo SmartScreen. O Utas é instalado em `%LOCALAPPDATA%\Programs\Utas` e a pasta entra no `HKCU\Environment\Path`. A chave `HKCU\Software\Classes\utas` é gravada e o atalho é criado no Menu Iniciar. Num terminal novo, `utas x.json` funciona, e a pr-merge-check acha o app por `shutil.which`.
7. **Usuário no macOS:** abre o DMG, arrasta o Utas para Aplicativos e o libera em Privacidade e Segurança. Depois cria o `utas` com o `ln -sf` do README.

## Verificação manual

**Windows.** O instalador local é gerado com `flutter build windows --release` e `ISCC.exe /DAppVersion=1.0.0 windows\installer\utas.iss`. O ISCC já está instalado em `%LOCALAPPDATA%\Programs\Inno Setup 6`, e o arquivo sai em `build\installer\Utas-Setup-1.0.0.exe`.

1. **Sem elevação:** execute o instalador. Não pode aparecer o UAC.
2. **Nome, versão e editor:** confira no assistente e depois em Configurações > Aplicativos instalados. Deve aparecer "Utas", versão 1.0.0, editor "João Casali".
3. **Atalhos:** o Utas aparece no Menu Iniciar. Instale uma vez com a opção da área de trabalho desmarcada e confira que não há atalho lá. Instale de novo com ela marcada e confira que o atalho aparece.
4. **Comando no terminal:** num terminal **novo**, rode `utas examples\demo.json` na raiz do repositório. A apresentação abre e a janela tem o título "Utas".
5. **pr-merge-check:** com `UTAS_EXE` removido (`Remove-Item Env:UTAS_EXE`), rode a skill pr-merge-check. O painel abre no Utas instalado.
6. **Endereço `utas:`:** em Win+R, abra `utas:` seguido do caminho codificado de um JSON (por exemplo, `utas:C%3A%5C...%5Cdemo.json`). O arquivo abre no Utas instalado.
7. **Atualização com o app aberto:** com o Utas aberto, rode o instalador de novo. Ele deve avisar, fechar o app e concluir, deixando uma única entrada em Aplicativos instalados. Rode `(Get-ItemProperty HKCU:\Environment).Path` e confira que há uma só ocorrência de `Programs\Utas`.
8. **Desinstalação:** desinstale. A pasta, os atalhos, a entrada do PATH e a chave `HKCU:\Software\Classes\utas` devem sumir, e um terminal novo não pode mais achar `utas`.

**Release.** Depois do merge, envie uma tag com versão **diferente** do pubspec (por exemplo, `v9.9.9`). O workflow deve falhar mostrando as duas versões, sem Release. Apague a tag. Depois envie `v1.0.0`. Deve surgir um rascunho com `Utas-Setup-1.0.0.exe` e `Utas-1.0.0.dmg`, que não aparece para quem não é dono do repositório. Para testar o caminho de falha de análise ou teste, a sugestão é um branch de teste com um teste quebrado; isso não é obrigatório.

**macOS** (num Mac, com o DMG do rascunho):

1. O DMG mostra o Utas e o atalho Applications. Arrastar instala o app.
2. O nome "Utas" aparece no Finder, no Dock e na barra de menu.
3. Libere o app pelo README e confira que ele abre.
4. Depois do `ln -sf` do README, rode `utas examples/demo.json`. A apresentação abre com o trecho de código destacado, o que prova que o sandbox saiu.
5. Com o app aberto, `utas outro.json` abre o arquivo numa aba nova.
6. Se houver Macs dos dois tipos, teste num Intel e num Apple. O log do CI mostra as arquiteturas.

## Limitações conhecidas

- **macOS não testado:** nada do macOS foi executado, porque o build, o DMG, os argumentos pelo link simbólico e a segunda instância exigem um Mac. Que os argumentos chegam ao `main` pelo link simbólico é uma dedução, não um fato verificado.
- **Workflow não testado:** não foi executado nem validado por `actionlint`, que não estava disponível; só foi conferido na leitura. A suposição de que o choco instala o Inno em `Program Files (x86)\Inno Setup 6` também não foi confirmada.
- **Sem assinatura:** os instaladores não são assinados, então o SmartScreen e o Gatekeeper avisam.
- **Rascunho repetido:** rodar o workflow de novo com o rascunho já existente falha, e é preciso apagar o rascunho antes.
- **PATH na desinstalação:** a desinstalação regrava o PATH do usuário sem as entradas vazias e sem o `;` final, além de tirar a do Utas. Isso é inofensivo, mas o texto não fica byte a byte igual ao de antes.
- **`utas:` de build local:** a desinstalação remove a chave `utas` mesmo que ela tenha sido reapontada para um build local. Nesse caso, basta rodar `scripts/registrar-protocolo.ps1` de novo.

## Decisões

- **2026-12-09 · planejamento** — Aprovação das 7 subtarefas no modo autônomo → Subtarefas aprovadas pelo fluxo: todas vêm das tarefas 1–5 do plano e cobrem a Definição de pronto dos quatro elementos, sem nada fora do pitch. (fluxo)
- **2026-12-09 · review** — Rodada C1.1 sem bugs confirmados → seguir para a documentação. O aviso do executar ("PATH não idêntico após desinstalar") foi conferido no `[Code]`: `SemNoPath` descarta só entradas vazias e o `;` final, o que é inofensivo; o PATH real do usuário está íntegro e a chave `utas` foi removida. (fluxo)
- **2026-12-10 · ajuste pós-fluxo** — O nome do app aparecia com a versão ("Utas versão 1.0.0") no assistente e em Aplicativos instalados → `AppVerName=Utas` e `UninstallDisplayName=Utas` no `utas.iss`; a versão fica só na coluna Versão e no nome do arquivo do instalador. (usuário)
- **2026-12-10 · ajuste pós-fluxo** — Logo do Utas → "U" verde `#22c55e` de cantos arredondados sobre quadrado escuro `#18191c` (opção 2, variante A, escolhida entre um U arredondado e um colchete reto). Substitui `windows/runner/resources/app_icon.ico` (16–256 px, usado também pelo instalador e pelos atalhos) e os PNGs de `macos/Runner/Assets.xcassets/AppIcon.appiconset/` (com a margem da grade da Apple). (usuário)
