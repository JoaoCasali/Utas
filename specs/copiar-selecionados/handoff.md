# Handoff: Copiar PRs e cards selecionados

## Estado na conclusão

Concluída. Clicar num item do painel o seleciona, um botão na lateral direita abre o link, e o topo copia ou limpa os selecionados da aba, também por `Ctrl+C` (`Cmd+C` no macOS) e `Esc`.

- Review: uma rodada, sem problemas.
- Testes: `flutter analyze` limpo e `flutter test` com 208 testes passando (eram 191).
- Verificação manual: feita e aprovada em 29/12/2026.

## Pendências

Nenhuma.

## A confirmar antes do merge

Nada.

## Fluxo de ponta a ponta

1. A pessoa clica num item com link. Ele ganha borda e fundo verdes, e o link entra na seleção daquela aba.
2. O topo mostra "Copiar (N)" e o botão de limpar. N conta links distintos.
3. "Copiar" ou `Ctrl+C` põe na área de transferência uma linha `título - link` por item, na ordem da tela.
4. A seleção é limpa, e "Copiado" aparece por 2 segundos. Se a cópia falhar, nada muda.
5. Quando o painel se atualiza, seguem selecionados os links que continuam nele. Se a busca falhar, a seleção fica como estava.

## Verificação manual

Nos exemplos do repositório todos os itens usam o mesmo link, então clicar em um destaca todos. Para testar itens separados, salve o JSON abaixo como `selecao.json` fora do repositório e abra-o com a skill `levantar-ambiente`, junto de `examples/painel.json`, `examples/prs.json` e `examples/demo.json`.

```json
{
  "kind": "painel",
  "title": "Teste de seleção",
  "layout": "kanban",
  "blocks": [
    { "title": "A fazer", "sections": [{ "level": "ok", "items": [
      { "title": "Primeiro (#1)", "url": "https://github.com/?item=1" },
      { "title": "Segundo (#2)", "url": "https://github.com/?item=2",
        "details": [
          { "text": "PR do card", "url": "https://github.com/?pr=9" },
          { "text": "linha sem link" }
        ] }
    ] }] },
    { "title": "Feito", "sections": [{ "items": [
      { "title": "Terceiro (#3)", "url": "https://github.com/?item=3" },
      { "title": "Sem link (#4)" }
    ] }] }
  ]
}
```

1. **Selecionar:** clique em "Terceiro", "Segundo" e "Primeiro", nessa ordem. Os três ficam destacados, o navegador não abre e o topo mostra "Copiar (3)". Confira se o destaque se distingue da barra verde de "Primeiro". Clique de novo num deles: o destaque sai.
2. **Sem link:** "Sem link" não reage ao clique e não tem o botão de abrir.
3. **Abrir:** o botão à direita de "Primeiro" abre o link, e "PR do card" abre a PR. Nenhum dos dois muda a seleção. Clicar em "linha sem link" seleciona "Segundo".
4. **Copiar:** com os três selecionados, copie e cole num editor. Saem três linhas, na ordem Primeiro, Segundo, Terceiro, sem "PR do card". "Copiado" aparece por um instante e nada fica selecionado. Repita com `Ctrl+C`.
5. **Limpar:** selecione e use o botão de limpar; repita com `Esc`. A área de transferência não muda. Sem seleção, `Ctrl+C` também não a altera.
6. **Abas:** selecione itens aqui e no `painel.json`, e alterne. Cada aba mantém os seus, e a cópia leva só os da aba aberta.
7. **Atualizar:** selecione os três, mova "Primeiro" para "Feito" no arquivo, apague "Terceiro", salve e tecle `F5`. "Primeiro" segue selecionado, e o topo mostra "Copiar (2)".
8. **Falha ao atualizar:** com itens selecionados, deixe o JSON inválido e tecle `F5`. O erro aparece, e a seleção continua.
9. **Link repetido:** no `painel.json`, clicar num item com link destaca todos, e o topo mostra "Copiar (1)".
10. **PRs reais:** no `prs.json`, com a janela estreita e itens selecionados, os botões e a periodicidade aparecem inteiros.
11. **Texto:** no `painel.json`, com um item selecionado, selecione um trecho de "Nenhum card seu nessas colunas." e tecle `Ctrl+C`: vai o trecho. No `demo.json`, copiar um trecho da explicação continua funcionando.

Só por teste automatizado: falha da área de transferência e `Cmd+C`.

## Limitações conhecidas

- Em `examples/painel.json` e `examples/kanban.json` todos os links são `https://github.com/`, então os itens são selecionados em conjunto. Dar um link próprio a cada item deixaria os exemplos mais fiéis; ficou de fora por não estar no plano.
- As dicas do topo citam `Ctrl+C` também no macOS, onde `Cmd+C` funciona.

## Decisões

- **2026-12-29 · implementar** — Modo da execução → autônomo. (usuário)
- **2026-12-29 · planejamento** — As 8 subtarefas cobrem toda a Definição de pronto e vêm todas das tarefas do plano → Subtarefas aprovadas pelo fluxo. (fluxo)
- **2026-12-29 · execução** — Item com `url` vazia ou só com espaços → tratado como sem link, para que esses itens não sejam selecionados juntos. (fluxo)
- **2026-12-29 · execução** — Barra a 640 px estourava só com a regra de largura do plano → a periodicidade também é descontada antes de limitar o título; sem botões, a barra não muda. (fluxo)
- **2026-12-29 · review** — Rodada C1.1 → sem problemas; nenhum bug a corrigir ou descartado. (fluxo)
- **2026-12-29 · verificação manual** — A periodicidade ficava longe do recarregar, com os botões novos no meio → os dois viram um botão só, com ícone e texto, como o "Copiar". (usuário)
- **2026-12-29 · verificação manual** — Funcionalidade testada no app → aprovada para o merge na `main`. (usuário)
