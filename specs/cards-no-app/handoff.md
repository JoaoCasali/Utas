# Handoff: Painel de cards que se atualiza no Utas

## Estado na conclusão

Concluída. O Utas aceita a fonte `github-cards`: lê o board, acha as PRs de cada card pela issue, aplica as regras do JSON e se atualiza no intervalo. O `utas-scan cards` dá o mesmo resultado no terminal, e a skill de exemplo oferece os modos automático, personalizado ou os dois.

- **Review:** uma rodada, sem problemas.
- **Testes:** `flutter analyze` limpo e 191 testes do app; ruff limpo e 21 testes das skills de exemplo.
- **Board real, pelo terminal (só leitura):** os mesmos cards da leitura sem o filtro do servidor, e o mesmo resultado e número de PRs do `cards.py` em todos. Todos estavam na coluna certa, então as divergências só foram vistas nos testes. Uma coluna inexistente deu o erro esperado. O filtro com aspas funciona no Windows.
- **Não verificado:** a janela do app não foi aberta, e o macOS não foi testado.

## Pendências

Nenhuma.

## A confirmar antes do merge

Nada.

## Fluxo de ponta a ponta

1. A pessoa cria um JSON com a fonte `github-cards` (à mão, a partir de `examples/cards.json`, ou pela skill, em `<pasta>/cards-auto.json`) e o abre no Utas.
2. O Utas valida o JSON. Campo faltando, situação desconhecida ou regra vazia impedem a abertura, com o motivo.
3. Ele lê as colunas do board e confere os nomes citados. Se algum não existir, mostra o nome errado e as colunas do board.
4. Lê os cards da pessoa nas colunas acompanhadas e, até 6 por vez, as PRs de cada um pela issue.
5. Reconhece a situação, aplica a regra e monta as três colunas. Falha num card só leva esse card para "Para conferir".
6. A cada intervalo, ou ao recarregar, relê o JSON e o board. Se a atualização falhar, mantém os últimos dados com o erro e a hora.
7. No terminal, `utas-scan cards <json>` faz os passos 2 a 5 e imprime o resultado.

## Verificação manual

Copie `examples/cards.json` para **fora do repositório**, que é público, e preencha com o seu board. Abra com a skill `levantar-ambiente`, passando esse arquivo.

**Painel**
1. Aparecem as três colunas, mesmo vazias, só com cards seus e das colunas de `watch`.
2. O clique no card abre a issue, e o clique numa PR abre a PR.
3. Mova um card no GitHub e recarregue (F5): ele muda de coluna no painel.
4. Troque a `column` de uma regra e recarregue: o resultado muda. Com `level` `error` o card vai para "Coluna errada"; com `warning`, para "Para conferir".
5. Apague a regra de uma situação que tenha card: ele vai para "Para conferir", com "sem regra para esta situação".
6. Ponha em `watch` só uma coluna sem cards seus: aparece "Nenhum card seu nessas colunas.".
7. Ponha uma coluna que não existe: os cards somem, e aparecem o nome errado e as colunas do board.
8. Desligue a rede e recarregue: os cards continuam, com o erro e a hora dos dados.
9. Abra `examples/prs.json` e `examples/painel.json`: continuam como antes.

**Vínculo**
1. Uma PR vinculada à issue aparece, seja de quem for.
2. Uma PR que só cita a issue aparece se for de um responsável pelo card, e não aparece se for de outra pessoa.

**Terminal**
1. `dart run bin/utas_scan.dart cards <json>` traz os mesmos resultados do painel.
2. `dart run bin/utas_scan.dart notify <json>` recusa o JSON de cards. Ele mostra uma notificação do sistema.

**Skill**
Numa cópia nova de `skills/pr-merge-check`, faça o primeiro uso nos três modos e confira as abas abertas. Na cópia já configurada, ela não deve perguntar nada.

Falta de permissão, `gh` antigo e `gh` deslogado só têm teste automatizado, para não mexer no login da máquina.

## Limitações conhecidas

- O vínculo é só pela issue: uma PR que não a cita faz o card contar como "sem PR".
- São lidos até 500 cards, 50 PRs vinculadas e as 100 últimas citações de cada issue.
- O board precisa ter o campo `Status`, com esse nome.
- Uma falha de rede ao procurar o dono do board aparece como `unknown owner type`, texto do próprio `gh`; o painel orienta conferir o dono e a conexão.
- A cópia instalada da skill, em `.claude/skills/pr-merge-check`, não foi alterada. Para usar o modo automático nela, atualize o `SKILL.md` ou crie o `cards-auto.json` à mão.

## Decisões

- **2026-12-27 · planejamento** — as 13 subtarefas vêm das 8 tarefas do plano, cobrem toda a Definição de pronto e não saem do pitch → Subtarefas aprovadas pelo fluxo. (fluxo)
- **2026-12-27 · review** — rodada C1.1 sem bugs e com todos os itens do pitch atendidos no código → nada a corrigir; segue para a documentação. (fluxo)
- **2026-12-27 · aprovação** — conferência no app com os exemplos e um board real → aprovado para a `main` e para a versão 1.1.0; a pedido, saíram as setas ao lado de "Anterior" e "Próxima". (usuário)
