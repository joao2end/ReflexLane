---
name: rl-decisao
description: Registra uma decisão de design do Reflex Lane na memória compartilhada (docs/decisoes.md) e atualiza o design.md. Use sempre que o usuário decidir ou aprovar algo (mecânica, número, controle, arte, escopo, ferramenta) ou quando um agente precisar propor uma decisão.
---

# rl-decisao

1. Leia `docs/decisoes.md` e ache o maior ID (`D-0xx`). A nova é o próximo número.
2. Verifique se a decisão contradiz ou refina uma existente:
   - contradiz → marque a antiga `Status: Substituída por D-0yy` (não apague o texto) e explique na nova o que mudou;
   - refina → cite a antiga na nova ("Refina D-0xx").
3. Adicione a entrada no fim, no formato do arquivo:
   ```
   ### D-0yy · Título curto
   - Status: Aceita | Proposta
   - Data: AAAA-MM-DD
   - Área: ...
   - Decisão: ...
   - Porquê: ... (o motivo que o usuário deu; se não deu, omita)
   - Impacto: arquivos/sistemas/testes afetados
   ```
   `Aceita` só com o "sim" do usuário nesta conversa; senão `Proposta`.
4. Atualize a seção correspondente de `docs/design.md` (e remova a Questão aberta se ela foi respondida). Se for arte, `docs/arte.md`; se for performance, `docs/performance.md` e `scripts/perf-budget.json`.
5. Se a decisão fixa um valor de regra (tempo, contagem, tecla), atualize `game/data/rules.gd` **e** peça ao `rl-testador` para atualizar `game/tests/guardrails/test_decisoes.gd` e re-travar.
6. Commit: `docs: D-0yy <título>`.
7. Diga ao usuário em uma linha: "Registrei D-0yy: <título>."
