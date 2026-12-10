---
name: rl-build
description: Fluxo obrigatório para implementar qualquer funcionalidade nova ou corrigir bug no Reflex Lane - testes primeiro (rl-testador), implementação (rl-implementador), verificação independente (rl-verificador). Use sempre que o usuário pedir uma feature, um item do backlog ou uma correção.
---

# rl-build — teste primeiro, três agentes

Nada de código de jogo é escrito antes de existir um teste que falha. Testes, implementação e verificação são feitos por **agentes diferentes**, cada um com contexto próprio, para evitar viés (D-018).

## 0. Preparar (você, o orquestrador)

1. Leia `docs/decisoes.md`, `docs/backlog.md` e escolha o item (o pedido do usuário ou o próximo do marco atual).
2. A especificação está clara? Se o item depende de uma Questão aberta do `docs/design.md`, pergunte ao usuário antes e registre a resposta com `rl-decisao`.
3. `git status` limpo (ou commit do que estiver pendente) para o diff de cada fase ficar legível.

4. Kanban (D-057): crie/mova o cartão com `.\scripts\kanban.ps1 -Title "<tarefa>" -Stage AFazer` (depois `Testes`, `Implementando`, `AguardandoDecisao`, `Feito` em cada fase).

## 1. Testes — agente `rl-testador`

Lance o subagente `rl-testador` com: o item do backlog, as decisões envolvidas (IDs) e, se for bug, a descrição/reprodução. Não passe código nem ideias de implementação.

Confira o relatório: testes novos existem, **falham pelo motivo certo** e `tests.lock.json` foi atualizado. Commit: `test: <item>`.

## 2. Implementação — agente `rl-implementador`

Lance o subagente `rl-implementador` com: o item, as decisões e o **contrato** do relatório do testador. Não diga como os testes foram escritos além do contrato.

Se ele relatar que um teste parece errado: volte ao passo 1 com o `rl-testador` (nunca deixe o implementador mexer no teste). Commit: `feat: <item>` ou `fix: <item>`.

## 3. Verificação — agente `rl-verificador`

Lance o subagente `rl-verificador` (contexto novo) com o item e as decisões. Não repasse os relatórios anteriores como verdade; ele verifica tudo.

- **REPROVADO** → devolva os problemas ao agente responsável (teste ou implementação) e repita a partir daí.
- **APROVADO** → marque o item no `docs/backlog.md`, commit `chore: verifica <item>`.

## 4. Fechar

Relate ao usuário: o que foi feito, veredito do verificador, screenshot (se visual), números de perf e perguntas pendentes. Decisões novas que o usuário aprovar vão para `docs/decisoes.md` com `rl-decisao`.

## Exceções

- Mudança só de documentação ou de harness (scripts, playbook): pode ser feita direto, mas rode `check.ps1 -Fast`.
- Ajuste puramente visual de asset: `rl-asset` (ainda passa pelo `rl-verificador`).
