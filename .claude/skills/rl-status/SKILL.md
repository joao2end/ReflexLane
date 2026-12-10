---
name: rl-status
description: Mostra o estado do Reflex Lane - marco atual, próximos itens, decisões recentes, questões abertas e saúde das checagens. Use no início de uma sessão ou quando o usuário perguntar "onde estamos".
---

# rl-status

1. `git log --oneline -10` e `git status --short`.
2. `docs/backlog.md`: marco atual (primeiro com item aberto), itens feitos e o próximo.
3. `docs/decisoes.md`: últimas 5 decisões e todas as `Proposta` aguardando o usuário.
4. `docs/design.md`: Questões abertas.
5. `.\scripts\check.ps1 -Fast` e, se existir, `out/perf/smoke.json` (último FPS/p99).
6. Responda curto, em português: onde estamos, o que está bloqueado no usuário, qual o próximo passo recomendado.
