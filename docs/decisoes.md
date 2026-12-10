# Registro de decisões (memória compartilhada)

Este arquivo é a **memória de design compartilhada por todos os agentes** que trabalham no Reflex Lane (Claude principal, subagentes, sessões futuras). Ele é a fonte da verdade sobre *o que já foi decidido e por quê*.

## Regras

1. **Ler antes de trabalhar.** Todo agente lê este arquivo inteiro antes de implementar, modelar ou propor mudança de design.
2. **Registrar no mesmo turno.** Quando o usuário decidir algo (ou aprovar uma proposta), adicione a entrada aqui no mesmo turno, antes de seguir com o código. Use a skill `rl-decisao`.
3. **Nunca apagar.** Decisão que mudou vira `Substituída por D-0xx`; a nova entrada explica o que mudou e por quê.
4. **Só o usuário decide.** Agentes podem registrar propostas com status `Proposta`; só vira `Aceita` com o "sim" do usuário.
5. **Código segue o registro.** Se o código divergir de uma decisão aceita, o código está errado (ou é hora de uma nova decisão).
6. `docs/design.md` é o resumo legível do jogo; este arquivo é o histórico. Ao aceitar uma decisão, atualize também a seção correspondente do `design.md`.

## Formato

```
### D-0xx · Título curto
- Status: Aceita | Proposta | Substituída por D-0yy
- Data: AAAA-MM-DD
- Área: engine | controles | modo-kiting | modo-farm | dificuldade | pontuação | arte | animação | performance | modos-futuros | processo
- Decisão: o que foi decidido, em uma ou duas frases.
- Porquê: o motivo (se o usuário deu).
- Impacto: arquivos/sistemas afetados (opcional).
```

---

## Decisões

### D-001 · Engine: Godot 4.7 com GDScript
- Status: Aceita
- Data: 2026-12-10
- Área: engine
- Decisão: O jogo é feito em Godot 4.7 (versão fixada: 4.7.2 stable) usando GDScript. Plataforma: Windows, uso pessoal.
- Porquê: escolha do usuário.

### D-002 · Performance é a prioridade número um
- Status: Aceita
- Data: 2026-12-10
- Área: performance
- Decisão: Performance (FPS estável e baixa latência de input) vem antes de fidelidade visual. Tamanho do build não é crítico.
- Porquê: é um jogo de treino de reflexo; qualquer engasgo invalida o treino.
- Impacto: `docs/performance.md` define os orçamentos; `scripts/perf.ps1` os verifica.

### D-003 · Câmera isométrica
- Status: Aceita
- Data: 2026-12-10
- Área: engine
- Decisão: Visão isométrica (câmera inclinada fixa sobre a arena, estilo MOBA).

### D-004 · Controles padrão do LoL
- Status: Aceita
- Data: 2026-12-10
- Área: controles
- Decisão: Clique direito move/ataca alvo, A = ataque (attack-move), Q/W/E/R = habilidades, D/F = feitiços de invocador (ex.: Flash).
- Porquê: o objetivo é treinar a memória muscular do LoL.

### D-005 · Primeira versão: modos Kiting e Farm
- Status: Aceita
- Data: 2026-12-10
- Área: modo-kiting, modo-farm
- Decisão: A v1 tem apenas os modos Kiting e Farm.

### D-006 · Sucesso no Kiting
- Status: Aceita
- Data: 2026-12-10
- Área: modo-kiting
- Decisão: Kiting bem-sucedido = não tomar nenhum acerto enquanto se move e ataca. O número de inimigos aumenta a cada fase, até no máximo 5.

### D-007 · Farm: minions sofrem dano progressivo
- Status: Aceita
- Data: 2026-12-10
- Área: modo-farm
- Decisão: No Farm, os minions tomam dano progressivo de outros inimigos (como numa wave real), e o jogador precisa acertar o último golpe.

### D-008 · Duração máxima da partida: 5 minutos
- Status: Aceita
- Data: 2026-12-10
- Área: modo-kiting, modo-farm
- Decisão: Cada partida dura no máximo 5 minutos.

### D-009 · Pontuação em forma de elo
- Status: Aceita
- Data: 2026-12-10
- Área: pontuação
- Decisão: O resultado é exibido como um elo (Ferro…Desafiante), calculado a partir de CS/min, HP restante e tempo.
- Impacto: fórmula exata ainda em aberto (ver Questões abertas em `docs/design.md`).

### D-010 · Dificuldade fixa por elo escolhido
- Status: Aceita
- Data: 2026-12-10
- Área: dificuldade
- Decisão: O jogador escolhe um elo antes da partida e a dificuldade é fixa para aquele elo. Bronze: inimigos fracos. Desafiante: jogador mais fraco e inimigos mais fortes.

### D-011 · Marcadores de alcance somem com o elo
- Status: Aceita
- Data: 2026-12-10
- Área: dificuldade
- Decisão: Indicadores de alcance de ataque e de habilidades ficam visíveis em elos baixos e desaparecem em elos altos.

### D-012 · Modos futuros
- Status: Aceita
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: Depois da v1: modo Combos (insec, skill+flash, passiva+skills) e modo Controle de Wave (freeze, waves para lutar/proteger/negar farm/recall).

### D-013 · Direção de arte: abstrata, futurista, elemental
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Personagens originais, futuristas e abstratos, feitos de gosma, cristais e plantas; um personagem por elemento. Baixo detalhe mas forma única. Não pode parecer LoL. Personagens e minions são o destaque; efeitos discretos porém legíveis.
- Impacto: `docs/arte.md`.

### D-014 · Animações obrigatórias
- Status: Aceita
- Data: 2026-12-10
- Área: animação
- Decisão: Personagens e minions têm animações (no mínimo idle, andar, atacar, levar dano, morrer).

### D-015 · Modelos criados do zero no Blender via Python
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: O Claude modela do zero no Blender (instalado no PC do usuário) através de scripts Python, exportando glTF para o projeto Godot. O addon Blender MCP pode ser usado para iterar ao vivo, mas o asset final precisa ser reproduzível a partir do script.
- Impacto: `art/blender/`, `scripts/assets.ps1`, `playbook/blender.md`.

### D-016 · Harness antes do jogo
- Status: Aceita
- Data: 2026-12-10
- Área: processo
- Decisão: Antes de qualquer código de jogo, monta-se um harness (docs, testes, scripts de verificação, pipeline de assets, checagem de performance) para o Claude construir e verificar o jogo de forma confiável ao longo de várias sessões.

### D-017 · Memória compartilhada de decisões
- Status: Aceita
- Data: 2026-12-10
- Área: processo
- Decisão: As decisões de design ficam neste arquivo (`docs/decisoes.md`), lido e atualizado por todos os agentes de desenvolvimento, conforme as regras acima.
- Porquê: pedido do usuário, para que todos os agentes compartilhem o mesmo contexto de design.

### D-018 · Testes primeiro, com agentes separados
- Status: Aceita
- Data: 2026-12-10
- Área: processo
- Decisão: Antes de implementar qualquer funcionalidade ou corrigir qualquer bug, são escritos os testes/cenários que garantem o funcionamento. Testes são escritos por um agente (`rl-testador`), a implementação por outro (`rl-implementador`) e a verificação por um terceiro (`rl-verificador`), cada um com contexto próprio. Os testes ficam travados (`tests.lock.json`); o implementador não pode alterá-los.
- Porquê: pedido do usuário, para garantir o funcionamento e evitar viés de quem implementa testar o próprio código.
- Impacto: `.claude/agents/`, skill `rl-build`, `scripts/tests-lock.ps1`, `scripts/tests-guard.ps1`, `playbook/qa.md`.

### D-019 · Paleta de cores inicial
- Status: Proposta
- Data: 2026-12-10
- Área: arte
- Decisão: Paleta em `art/palette.json` (água/ciano, cristal/âmbar, planta/verde, vazio/roxo, aliado azul, inimigo vermelho, arena azul-escuro). Fonte única para Blender e Godot.
- Impacto: aguardando o ok do usuário nas cores; a estrutura (fonte única) já vale como guardrail (D-020).

### D-020 · Guardrails de estabilidade estética e mecânica
- Status: Aceita
- Data: 2026-12-10
- Área: processo
- Decisão: A estabilidade do jogo é protegida por checagens automáticas: regras fixadas por decisão (`rules.gd` + testes), cenários determinísticos, lint de código, paleta única com testes de coerência, validação de orçamento/escala/animações dos modelos, revisão de silhueta, regressão visual com imagens golden e orçamento de performance. Golden visual, orçamentos e paleta só mudam com o ok do usuário.
- Porquê: pedido do usuário para manter a estabilidade estética e mecânica do jogo.
- Impacto: `playbook/qa.md` (tabela completa), `scripts/check.ps1`.

### D-021 · Monitoramento: log estruturado próprio; MCP do Godot opcional
- Status: Aceita
- Data: 2026-12-10
- Área: processo
- Decisão: O monitoramento principal é o log estruturado do jogo (autoload `Log`, JSONL, com eventos de jogo, snapshots de estado e erros do motor), lido por `scripts/logs.ps1` e pelos cenários (`expect_log`). Servidores MCP do Godot são opcionais e só instalados com o "sim" do usuário. Candidatos avaliados em 2026-12-10: Godot MCP (Coding-Solo, editor/rodar/saída de debug), letsagents/godot-mcp (erros em runtime, inspeção de nós, breakpoints, screenshots), Vollkorn-Games/godot-mcp (estado do jogo, input em sequência com checkpoints, erros via Logger), game-runtime-mcp (estado, screenshots, replay de cenários). O Blender MCP já está conectado.
- Porquê: pedido do usuário por uma forma de monitorar o que acontece no jogo; o log próprio funciona em testes headless e não depende de terceiros.
- Impacto: `game/harness/log.gd`, `scripts/logs.ps1`, `playbook/qa.md`.
### D-022 · O harness nunca abre janela na tela do usuário
- Status: Aceita
- Data: 2026-12-10
- Área: processo
- Decisão: Testes, lint, cenários e comparação de imagens rodam com `--headless`. O que precisa renderizar de verdade (screenshots, performance, cenários com `-Watch`) roda numa área de trabalho do Windows separada e invisível (`Invoke-Hidden` em `scripts/_env.ps1`): sem janela, sem item na barra de tarefas, sem roubar o foco. Janela visível só com `-Visible` ou `run.ps1`, e só quando o usuário pedir.
- Porquê: a janela do Godot abrindo a cada checagem atrapalhava o fluxo de trabalho do usuário.
- Impacto: `scripts/_env.ps1`, `shot.ps1`, `perf.ps1`, `scenario.ps1`. Medições de perf na área invisível servem para detectar regressão; o número absoluto de FPS na tela real pode ser medido com `perf.ps1 -Visible` quando o usuário quiser.