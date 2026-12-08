# Handoff: Painel da pr-merge-check no Utas

## Estado na conclusão

Concluída. O Utas abre um segundo tipo de documento, o **painel** (`"kind": "painel"`), com blocos lado a lado que empilham em janela estreita, seções com contagem e nível, itens com links que abrem no navegador, F5 relendo o arquivo e erro de formato com o caminho do campo. As apresentações continuam como antes. A pr-merge-check gera `AAAA-MM-DD.json` e `latest.json` em vez da página web, abre o painel no Utas com `--open` e, no Windows, o clique na notificação abre o painel pelo endereço `utas:` (registrado por `scripts/registrar-protocolo.ps1`).

Review C1.1 sem problemas. App: `flutter analyze` limpo e `flutter test` 27/27. Skills: `pytest` 16/16; `ruff` com 11 avisos já existentes (eram 13 no pre-flight), nenhum no código novo.

## Pendências

Nenhuma.

## A confirmar antes do merge

Nada.

## Fluxo de ponta a ponta

1. A pr-merge-check roda (agendada ou por `/pr-merge-check`). `scan()` lista as PRs, e `load_cards()` confere os cards. Se a conferência falhar, devolve o erro sem derrubar o resto.
2. `build_painel` converte PRs e cards no JSON genérico do painel. `write_painel` grava o arquivo do dia e o `latest.json` e apaga os `.json` com mais de 10 dias e todo `.html` da pasta.
3. Com `--open`, `find_utas()` procura o `UTAS_EXE` e depois o `utas` no PATH, e chama `utas.exe <caminho>`. Se o Utas já estiver aberto, a segunda instância repassa o caminho à janela existente (`SingleInstance`), que abre uma aba nova ou reativa e recarrega a aba do mesmo arquivo. Sem Utas, a skill avisa no stderr e mostra o caminho.
4. A notificação informa quantas PRs têm impeditivo. No Windows, se a chave `HKCU\Software\Classes\utas` existir, o clique dispara `utas:<caminho codificado>`. O Windows chama `utas.exe "utas:..."`, e o `main.dart` converte o argumento em caminho (`pathFromUtasArg`) antes de abrir. No macOS, o `terminal-notifier` executa `<utas> <caminho>`.
5. No Utas, o `DocumentLoader` lê o JSON e despacha pelo `kind`. A aba de painel mostra o `PainelView`, e clicar num item ou detalhe com `url` abre o navegador padrão.

## Verificação manual

Para abrir o app: skill `levantar-ambiente` com `examples/painel.json` e `examples/demo.json`.

1. **Painel e apresentação juntos:** com os dois JSONs abertos, cada aba mostra o seu conteúdo. A de painel tem ícone de painel e o título do JSON.
2. **Layout:** com a janela larga, os blocos ficam lado a lado. Ao estreitar a janela, eles ficam um embaixo do outro sem cortar texto. Com a janela baixa, a rolagem vertical alcança o fim.
3. **Seções e itens:** cada seção mostra o título, a contagem e a cor certa (vermelho para erro, amarelo para aviso, verde para ok, cinza para neutro). Os itens mostram a identificação, o título, o subtítulo, as etiquetas na cor do item, a nota e os detalhes, e a borda esquerda segue o nível. O bloco só com mensagem mostra a mensagem.
4. **Links:** o cursor vira mão só sobre item ou detalhe com link. Clicar abre o navegador. Item sem link não reage.
5. **Atalhos:** na aba de painel, setas, Espaço, Home e End não fazem nada. Na aba de apresentação, continuam funcionando.
6. **F5:** edite um título em `examples/painel.json`, aperte F5 (ou Ctrl+R) na aba e veja o texto novo.
7. **Erro de formato:** apague o `title` de um item e recarregue. Deve aparecer uma mensagem como `blocks[0].sections[0].items[0].title é obrigatório (string).`. Também teste `"kind": "xyz"`.
8. **Skill sem Utas:** sem `UTAS_EXE` e sem `utas` no PATH, rode `python .claude/skills/pr-merge-check/scripts/daily.py --open --no-notify`. Deve terminar sem erro, explicar como configurar e mostrar o caminho do `.json`. Na pasta `~/.claude/pr-merge-check-reports/` devem estar o `.json` do dia e o `latest.json`, e nenhum `.html`.
9. **Conteúdo da skill:** compare o painel com o que o `gh` mostra das suas PRs: as mesmas PRs nas seções certas, com etiquetas só em "Com impeditivo", e os cards com a coluna atual, a coluna esperada, o motivo e as PRs e branches ligadas. Para o caso sem PRs e o de erro nos cards, os testes pytest cobrem. No app, dá para simular editando o JSON.
10. **Ponta a ponta no Windows:** rode `flutter build windows --release`, depois `scripts\registrar-protocolo.ps1` duas vezes (sem erro). Em seguida, com `$env:UTAS_EXE` apontando para o `utas.exe` de Release:
    - com o Utas fechado, `daily.py --open` abre o Utas já no painel;
    - com ele aberto, o painel entra como aba nova e a janela vem para a frente;
    - rodando de novo, a mesma aba é recarregada.
11. **Clique na notificação:** rode `daily.py` sem `--no-notify` e clique no toast, que deve abrir o painel no Utas. Teste também `Start-Process "utas:<caminho com espaço e acento codificado>"`. Depois apague `HKCU:\Software\Classes\utas`, rode de novo e confira que o toast aparece e o clique não faz nada.
12. **macOS:** num Mac com `terminal-notifier` e o Utas no PATH (ou `UTAS_EXE`), clicar na notificação abre o painel no Utas.

## Limitações conhecidas

- O clique na notificação do macOS (`-execute`) só foi coberto por teste unitário dos argumentos. Falta conferir num Mac.
- A verificação manual no app, o build Release e o ponta a ponta no Windows não foram feitos pelo fluxo.
- `pathFromUtasArg` lança exceção com um `%` malformado (por exemplo, `utas:%zz` digitado à mão). A skill sempre codifica o caminho, então isso não acontece pelo fluxo normal.
- O `schema/utas-painel.schema.json` não foi conferido contra um validador de JSON Schema, só lido junto com o modelo.
- A limpeza apaga todo `.html` da pasta de relatórios a cada execução, como pede o pitch. Qualquer `.html` posto lá à mão também some.
- No `registrar-protocolo.ps1`, o comentário diz que `New-Item -Force` "não apaga o que já existe na chave". No provedor do registro, porém, ele recria a chave. O resultado continua idempotente, porque o script regrava tudo em seguida, mas o comentário está impreciso (dedução, não testada).

## Decisões

- **2026-12-08 · branch** — O `preparar-branch.ps1` acusou `?? specs/` como mudança fora da spec (o `git status --porcelain` agrupa pastas não rastreadas), e a etapa parou. → Corrigir o script com `-uall` nas duas chamadas de `git status` e commitar na `main` (`e42c9a1`) antes de seguir. (usuário)
- **2026-12-08 · pre-flight** — O ruff acusou 13 avisos já existentes nos scripts da pr-merge-check (`cards.py`, `daily.py`, `scan.py`). → Seguir tratando-os como já existentes (modo autônomo). Os avisos de `daily.py` em código que a spec reescreve podem sumir com a mudança, e os demais ficam como estão. (fluxo)
- **2026-12-08 · implementar** — O subagente do pre-flight devolveu o relatório sem ter marcado o Andamento nem registrado a linha de base. → O `/implementar` fez o registro e a marcação. (fluxo)
- **2026-12-08 · planejamento** — Subtarefas aprovadas pelo fluxo: 10 subtarefas, todas tiradas das tarefas 1 a 7 do plano, cobrindo os 29 itens da Definição de pronto sem sair do pitch. Os itens "Utas aberto vem para a frente" e "recarrega a aba existente" se apoiam no `SingleInstance`/`_open` atuais, como diz o pitch, e o item do macOS fica sem verificação local. (fluxo)
- **2026-12-08 · review** — Rodada C1.1 sem bugs confirmados. Os dois pontos que o revisor deixou de fora (`%` malformado em `utas:` digitado à mão; schema do painel sem validador) foram descartados por não terem cenário realista dentro do pitch. → Seguir para a documentação. (fluxo)
- **2026-12-08 · ajuste pós-entrega** — Com o painel real aberto, o usuário pediu que os blocos (PRs e cards) rolassem cada um sozinho, e reforçou que o painel continua genérico, com as skills só como exemplo de uso. → Lado a lado, cada bloco ganha a própria rolagem, com o cabeçalho do painel e os títulos dos blocos fixos. Empilhado (ou em várias linhas), segue uma rolagem só, para não aninhar rolagens. O comportamento é do painel, sem campo novo no JSON. Ajuste feito direto na branch, fora do `/implementar`, com teste de widget novo. (usuário)
