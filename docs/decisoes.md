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
- Status: Aceita (refinada por D-023, D-024, D-025)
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
- Status: Aceita (refinada por D-026)
- Data: 2026-12-10
- Área: dificuldade
- Decisão: Indicadores de alcance de ataque e de habilidades ficam visíveis em elos baixos e desaparecem em elos altos.

### D-012 · Modos futuros
- Status: Aceita
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: Depois da v1: modo Combos (insec, skill+flash, passiva+skills) e modo Controle de Wave (freeze, waves para lutar/proteger/negar farm/recall).

### D-013 · Direção de arte: abstrata, futurista, elemental
- Status: Substituída por D-040 (inimigos e minions) e D-041 (personagem jogável)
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
- Status: Substituída por D-040 (inimigos e minions) e D-041 (personagem jogável)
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
- Status: Aceita (aprovada pelo usuário em 2026-12-10)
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

### D-023 · Acerto no Kiting reinicia a fase
- Status: Aceita (refinada por D-037)
- Data: 2026-12-10
- Área: modo-kiting
- Decisão: Refina D-006. Tomar um acerto não encerra a partida: a fase atual recomeça (inimigos e posições voltam ao início da fase). A partida só termina ao vencer a última fase ou ao fim dos 5 minutos (D-008).
- Impacto: `KitingRun` (estado da fase), `tests/kiting/`.

### D-024 · Fases do Kiting: fase n tem n inimigos
- Status: Aceita
- Data: 2026-12-10
- Área: modo-kiting
- Decisão: Refina D-006. A fase 1 tem 1 inimigo, a fase 2 tem 2, até a fase 5 com 5. Vencer a fase 5 vence o modo.

### D-025 · O que conta como acerto no Kiting
- Status: Aceita
- Data: 2026-12-10
- Área: modo-kiting
- Decisão: Refina D-006. Qualquer dano inimigo conta como acerto: ataque básico, projétil e habilidade.

### D-026 · Marcadores de alcance até Diamante
- Status: Aceita
- Data: 2026-12-10
- Área: dificuldade
- Decisão: Refina D-011. Marcadores de alcance visíveis de Ferro a Diamante; escondidos em Mestre, Grão-Mestre e Desafiante.

### D-027 · Waves do Farm
- Status: Aceita
- Data: 2026-12-10
- Área: modo-farm
- Decisão: Uma wave de 6 minions a cada 30 segundos.

### D-028 · Extremos da pontuação
- Status: Aceita
- Data: 2026-12-10
- Área: pontuação
- Decisão: Refina D-009. 0 CS/min com 0 de vida resulta em Ferro; 12 CS/min com vida cheia resulta em Desafiante. Os pesos da fórmula serão propostos a partir de pesquisa de referências de CS/min por elo (pedido do usuário) e só valem depois do "sim".

### D-029 · Valores por elo definidos por testes de balanceamento
- Status: Aceita
- Data: 2026-12-10
- Área: dificuldade
- Decisão: Os números de cada elo (velocidade de ataque, alcance, dano, velocidade dos inimigos) são ajustados por testes/simulações automatizadas de balanceamento (ex.: bot de kiting com tempo de reação por elo), não por chute.
- Porquê: pedido do usuário ("faça testes para balancear os valores").
- Impacto: `game/data/elos.tres`, novos testes de balanceamento.

### D-030 · Elenco da v1
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: 1 personagem jogável, 2 tipos de inimigo e minions.

### D-031 · Kit do personagem jogável: mecânicas da Vayne
- Status: Aceita
- Data: 2026-12-10
- Área: controles
- Decisão: As habilidades do jogável copiam as mecânicas da Vayne do LoL: Q = rolamento curto que fortalece o próximo ataque básico; W (passiva) = a cada 3 acertos seguidos no mesmo alvo, dano verdadeiro extra; E = disparo que empurra o alvo e atordoa se ele bater numa parede; R = bônus de dano de ataque por um tempo, e o Q deixa invisível por um instante. Nomes, aparência e efeitos são originais (D-013): só a mecânica é copiada.
- Porquê: pedido do usuário.

### D-032 · Feitiços D e F
- Status: Aceita (aprovada pelo usuário em 2026-12-10)
- Data: 2026-12-10
- Área: controles
- Decisão: D = Flash (teleporte curto na direção do cursor); F = Curar (cura instantânea pequena e bônus de velocidade de movimento curto). Proposta do Claude, aprovada pelo usuário.

### D-033 · Tecla S para parar e espaço para centralizar a câmera
- Status: Aceita
- Data: 2026-12-10
- Área: controles
- Decisão: S para o personagem (cancela movimento e ataque). Espaço (segurado) centraliza a câmera no personagem.
- Impacto: Input Map, `game/data/rules.gd`, `tests/guardrails/test_decisoes.gd`.

### D-034 · Som na v1
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: A v1 tem som (ataques, acertos, last hit, início/fim de fase).

### D-035 · Elementos e materiais
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Água = gosma; terra e luz = cristal; natureza = planta; vazio = mistura de gosma com cristal.

### D-036 · Fórmula de elo baseada em CS/min por elo do LoL
- Status: Aceita (aprovada pelo usuário em 2026-12-10)
- Data: 2026-12-10
- Área: pontuação
- Decisão: Não existe um padrão oficial da Riot; os dados públicos mais completos (Am I Tilted via Gameboost, NA, ADC) dão em média ~5,5 CS/min em Ferro, 6,3 em Prata, 7,0 em Ouro e 7,4 em Esmeralda, e guias citam 9–10 CS/min como meta de Desafiante/pro. Como o treino não tem distrações de partida real, a régua fica um pouco acima. **Farm**: faixa base pelo CS/min (Ferro < 5,0 ≤ Bronze < 5,5 ≤ Prata < 6,3 ≤ Ouro < 7,0 ≤ Platina < 7,4 ≤ Esmeralda < 8,0 ≤ Diamante < 9,0 ≤ Mestre < 10,0 ≤ Grão-Mestre < 11,0 ≤ Desafiante); depois a vida restante ajusta: abaixo de 25% desce 2 faixas, abaixo de 50% desce 1, acima de 90% sobe 1 (limitado à escada). Tempo: só conta para CS/min (partida curta não ganha bônus). Respeita D-028. **Kiting** (sem CS): faixa = 2 por fase vencida (0–10), menos 1 para cada 2 reinícios de fase, mais 1 se venceu as 5 fases em menos de 3 minutos; limitado de Ferro a Desafiante.
- Porquê: usuário pediu para pesquisar um padrão existente.
- Impacto: `game/src/core/elo_score.gd`, `tests/core/test_elo_score.gd` (tabela de casos depois do "sim").

### D-037 · Reinício de fase volta tudo ao estado inicial
- Status: Aceita
- Data: 2026-12-10
- Área: modo-kiting
- Decisão: Refina D-023. Ao reiniciar a fase, tudo volta ao estado de início da fase: inimigos (posição e vida) e também o personagem (posição, vida, alvo e comandos pendentes).
- Porquê: resposta do usuário ("volta ao estado original de início").
- Impacto: `kiting_mode.gd`, `player.gd`, `tests/kiting/test_kiting_mode.gd`.

### D-038 · Nomes e valores iniciais do kit do jogável
- Status: Aceita (aprovada pelo usuário em 2026-12-10)
- Data: 2026-12-10
- Área: controles
- Decisão: Nomes originais (personagem de água/gosma): Q Deslize, W Ressaca (passiva), E Lança da Maré, R Hora da Cheia; D Flash, F Curar. Valores iniciais em `game/data/kit_jogavel.tres` (a balancear por D-029): Q rola 2,5 m em 0,25 s, +25 de dano, recarga 3 s; W +40 de dano verdadeiro no 3º acerto; E alcance 5,5 m, empurra 3,5 m, atordoa 1,5 s, recarga 8 s; R 6 s, +30 de dano, invisível 1 s, recarga 40 s; Flash 4 m, recarga 30 s; Curar +100 de vida e +1,5 de velocidade por 1,5 s, recarga 40 s. Invisível: inimigos não começam novos ataques.
- Impacto: `game/src/core/player.gd`, `game/data/kit_jogavel.tres`.

### D-039 · Attack-move com A, como no LoL
- Status: Aceita (refinada por D-053)
- Data: 2026-12-10
- Área: controles
- Decisão: Refina D-004. A arma o attack-move; o clique esquerdo seguinte ataca o inimigo mais próximo do clique (se houver um perto do clique) ou, no chão vazio, anda até o ponto e ataca o primeiro inimigo que entrar no alcance. Clique direito depois do A cancela e vira movimento normal. Clique esquerdo sem A não ataca. Serve para kitar: A + clique, recua com clique direito, repete.
- Porquê: o usuário quer kitar com o A, como no LoL.
- Impacto: `game/src/core/player.gd`, `tests/controles/test_attack_move.gd`.

### D-040 · Inimigos e minions com o pacote Bestiary da Quaternius
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Substitui D-013 e D-015 para inimigos e minions: eles usam os modelos do pacote "Bestiary - Dungeon Monsters Kit" da Quaternius (licença QAL: uso livre no jogo, sem redistribuir os modelos como pacote; repositório privado). Versão gratuita: Imp e Puglin, 3 variações de cor cada. O personagem jogável continua original (D-013, D-015).
- Porquê: pedido do usuário ("os modelos que eu mandei vão ser os minions e monstros").
- Impacto: `game/assets/`, `docs/arte.md`, cenas dos inimigos e minions. Pendentes com o usuário: animações (o pacote não tem), orçamento de polígonos (Imp 15 mil, Puglin 7,5 mil triângulos), compra da versão completa.

### D-041 · Personagem jogável com o pacote Modular Character Outfits - Fantasy
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Os heróis usam o pacote "Modular Character Outfits - Fantasy" da Quaternius (CC0). O jogável do kit estilo Vayne (D-031) é mulher: roupa Female_Ranger (caçadora de capuz), escolhida pelo Claude. Substitui D-013 e D-015 para o personagem jogável.
- Porquê: pedido do usuário ("para os heróis, utilize esse resource; para representar a Vayne, que seja mulher").
- Impacto: as roupas precisam da cabeça do pacote "Universal Base Characters" e das animações da "Universal Animation Library" (ambos da Quaternius, CC0). Female_Ranger: ~27 mil triângulos, 65 ossos, sem animações.

### D-042 · Integração dos modelos Quaternius: orçamento, animações e cores
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Os modelos Quaternius passam por um script do Blender (`art/blender/assets/`) que importa os arquivos de `art/vendor/quaternius/`, reduz polígonos (decimate) e aplica as animações da Universal Animation Library (CC0) com os nomes do projeto (`idle`, `walk`, `attack`, `hit`, `death`). Novos limites de triângulos: heroína ≤ 15.000, inimigo ≤ 8.000, minion ≤ 4.000; `perf.ps1` precisa continuar dentro do orçamento. Os modelos mantêm as texturas próprias; a paleta (D-019) vale para os indicadores de time (anel azul/vermelho no chão) e efeitos. Heroína = roupa Female_Ranger + cabeça/cabelo do Universal Base Characters (CC0); inimigo = Imp; minion = Puglin.
- Porquê: o usuário autorizou usar as bibliotecas e deixou a escolha entre reduzir polígonos ou subir o limite.
- Impacto: `docs/arte.md`, `game/assets/models/`, `tests/arte/test_modelos_quaternius.gd`.

### D-043 · Torres e estruturas que lançam projéteis: Steampunk Turret Pack
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Torres e estruturas que disparam projéteis usam o "Steampunk Turret Pack" da Quaternius (CC0, 37 torres, FBX/OBJ/Blend; download em pasta do Google Drive indicada na página do pacote). Entram pelo mesmo pipeline do Blender (D-042), quando a funcionalidade de torre for construída.
- Porquê: pedido do usuário.
- Impacto: `art/vendor/quaternius/turrets/` (quando baixado), futuros testes de torre.

### D-044 · Interface: barra de habilidades com recarga e dica de teclas
- Status: Aceita
- Data: 2026-12-10
- Área: controles
- Decisão: A interface mostra uma barra com Q, W, E, R, D e F: a tecla de cada uma (lida do Input Map, para continuar certa se o jogador remapear), um escurecimento proporcional à recarga e o número de segundos restantes (arredondado para cima). Também mostra uma dica fixa com as teclas das ações: clique direito mover/atacar, A + clique attack-move, S parar, espaço centralizar a câmera. Vale nos dois modos.
- Porquê: pedido do usuário.
- Impacto: HUD dos modos, `tests/hud/test_hud_habilidades.gd`.

### D-045 · Fluxo multi-agente com um gerente de integração
- Status: Aceita
- Data: 2026-12-10
- Área: processo
- Decisão: Refina D-018. Um agente gerente (o Claude da conversa) controla todo o fluxo que entra no jogo: fila de tarefas (`docs/backlog.md`), decisões, ordem de integração, trava dos testes e verificação final. Para cada tarefa, um agente testador escreve os testes num branch próprio; o gerente revisa, junta e trava; um agente implementador separado faz passar, num branch/worktree próprio; o gerente verifica (testes, guard, lint, perf, screenshot) e junta no `main` em sequência, uma tarefa por vez. Tarefas que mexem nos mesmos arquivos não rodam em paralelo.
- Porquê: pedido do usuário ("um agente gerencia todo o fluxo; os outros implementam as tarefas pendentes").
- Impacto: `CLAUDE.md`, `.claude/agents/`.

### D-046 · Origem dos sons da v1
- Status: Substituída por D-058
- Data: 2026-12-10
- Área: arte
- Decisão: Os sons da v1 são gerados por um script versionado no repositório (síntese simples, sem download), salvos em `game/assets/sons/` com créditos em `CREDITOS.md`. Pool fixo de até 32 vozes. Detalhes no contrato `game/tests/CONTRATO_som.md`. O usuário pode trocar por sons CC0 baixados depois, com o "sim" dele.
- Porquê: D-034 pede som na v1; gerar evita baixar arquivos sem autorização (regra do CLAUDE.md). Escolha do gerente; reversível.

### D-047 · Menu principal, tela de resultado e Esc
- Status: Aceita
- Data: 2026-12-10
- Área: controles
- Decisão: O jogo abre num menu (cena principal) onde se escolhe o modo (padrão Kiting) e o elo (padrão Bronze) e se aperta "Jogar". No fim da partida aparece a tela de resultado por cima do modo, com o elo obtido (D-036) e os números usados, e os botões "Jogar de novo" e "Menu". Esc dentro de um modo volta ao menu. Detalhes em `game/tests/CONTRATO_menu_resultado.md`.
- Porquê: itens do backlog (seleção de elo, tela de resultado); defaults escolhidos pelo gerente, reversíveis.

### D-048 · Torres entram no modo Controle de Wave
- Status: Aceita
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: As torres (D-043) aparecem no modo Controle de Wave (torre aliada e torre inimiga na lane), não no Kiting nem no Farm.
- Porquê: resposta do usuário.

### D-049 · Modo Combos
- Status: Aceita
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: Cada exercício pede um combo (ex.: E + Flash para jogar o alvo na parede; Q + 3 acertos seguidos; R + Q invisível + ataque) que precisa ser executado dentro de uma janela de tempo. A nota vem da taxa de acerto e do tempo de execução.
- Porquê: proposta do Claude aprovada pelo usuário.

### D-050 · Modo Controle de Wave: sucesso por tempo sustentado
- Status: Aceita
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: Cada objetivo (congelar a wave, wave para lutar, wave para se proteger, negar farm, wave para voltar à base) é cumprido quando o jogador mantém a condição do objetivo durante um tempo determinado.
- Porquê: resposta do usuário ("conseguir fazer durante determinado tempo").

### D-051 · Modo Reflexo: desviar de habilidades
- Status: Aceita
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: O modo Reflexo é dinâmico: habilidades inimigas (projéteis lineares, áreas com aviso, etc.) são lançadas no jogador, que precisa desviar movendo-se/usando Flash. Mede desvios, acertos tomados e o tempo de reação desde o aviso. Não é "clicar quando aparece um sinal".
- Porquê: resposta do usuário.

### D-052 · Templates de exportação do Godot
- Status: Aceita
- Data: 2026-12-10
- Área: processo
- Decisão: O usuário autorizou baixar os templates de exportação do Godot 4.7.2 (~1 GB) para gerar o .exe do Windows.

### D-053 · A + clique ataca o inimigo mais próximo do clique, a qualquer distância
- Status: Aceita
- Data: 2026-12-10
- Área: controles
- Decisão: Refina D-039. Com o A armado, o clique esquerdo não precisa ser em cima do inimigo: o jogo calcula o inimigo vivo mais próximo do ponto clicado (sem raio limite) e ataca ele. Só sem nenhum inimigo vivo o personagem anda até o ponto.
- Porquê: correção do usuário.
- Impacto: `player.gd` (attack-move), `tests/controles/test_attack_move.gd`.

### D-054 · Progressão de elo: vencer tudo promove para o próximo elo
- Status: Aceita
- Data: 2026-12-10
- Área: dificuldade
- Decisão: Completar com sucesso todas as fases de um elo (no Kiting, vencer a fase 5) promove o jogador ao elo seguinte (Ferro → Bronze → Prata → Ouro → … → Desafiante), que passa a ter a dificuldade daquele elo (D-010). A tela de resultado oferece "Próximo elo" (e é o botão principal quando houve sucesso), e o menu já abre no maior elo alcançado, que fica salvo entre sessões (junto com o histórico de elo). O menu continua permitindo escolher qualquer elo, para treino livre (D-010, D-047). A nota de desempenho (D-036) continua sendo mostrada como avaliação da partida.
- Porquê: pedido do usuário.
- Impacto: tela de resultado, menu, save local (`user://progresso.json`), testes de progressão.

### D-055 · Balanceamento por simulação: tempo de reação típico por elo
- Status: Aceita
- Data: 2026-12-10
- Área: dificuldade
- Decisão: Refina D-029. Os valores de `elos.tres` são ajustados até um robô com o tempo de reação típico de cada elo (Ferro 450 ms, Bronze 400, Prata 350, Ouro 300, Platina 260, Esmeralda 230, Diamante 200, Mestre 180, Grão-Mestre 160, Desafiante 140; precisão 0,9) vencer o próprio elo entre 40% e 80% das vezes, vencer menos dois elos acima, e um robô perfeito vencer em todos. No Farm, o CS/min do robô típico fica na faixa do seu elo (D-036); para isso o Farm passa a ter parâmetros por elo (vida dos minions e dano dos aliados) em `elos.tres` (D-010). Escolha do gerente; ajustável.
- Impacto: `game/src/sim/`, `game/data/elos.tres`, `tests/balanceamento/`.

### D-056 · Q (Deslize) reseta o tempo do ataque básico
- Status: Aceita
- Data: 2026-12-10
- Área: controles
- Decisão: Refina D-031/D-038. Usar o Q zera a recarga do ataque básico (como o Rolamento da Vayne): o ataque fortalecido sai assim que o deslize termina, se o alvo estiver no alcance. A recarga do próprio Q e das outras habilidades não muda.
- Porquê: pedido do usuário ("ao usar o Q, o tempo de recarga do auto-ataque é zerado").

### D-057 · Kanban faz parte do fluxo de funcionalidades e bugs
- Status: Aceita
- Data: 2026-12-10
- Área: processo
- Decisão: Refina D-045. Mover o cartão no quadro Kanban do GitHub (https://github.com/users/joao2end/projects/2, campos Etapa e Status) é passo obrigatório do fluxo: tarefa nova → A fazer; testes → Testes; implementação → Implementando; esperando o usuário → Aguardando decisão; junto no main e verificado → Feito. Ferramenta: `scripts/kanban.ps1`.
- Porquê: pedido do usuário.
- Impacto: `CLAUDE.md`, `scripts/kanban.ps1`, skill `rl-build`.

### D-058 · Sons reais de bibliotecas gratuitas (Kenney CC0)
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Substitui D-046. Os sons gerados por script dão lugar a efeitos reais de bibliotecas gratuitas, começando pelos pacotes de áudio da Kenney (CC0; impacto, RPG, sci-fi, interface). Sonniss GDC (royalty-free) e Freesound CC0 ficam como reserva. Cobertura: disparo de projétil, rolamento, ataques, acertos, habilidades, inimigos atirando e cliques de interface. Créditos e licenças em `game/assets/sons/CREDITOS.md`; arquivos originais em `art/vendor/kenney/`.
- Porquê: aprovado pelo usuário.

### D-059 · Colisão entre unidades: ninguém fica em cima de ninguém
- Status: Aceita
- Data: 2026-12-10
- Área: modo-kiting
- Decisão: Inimigos, minions, o laner e a heroína nunca se sobrepõem: a distância no chão entre duas unidades vivas fica sempre ≥ 90% da soma dos raios. Vale no Kiting, no Farm e no Controle de Wave; como no LoL, a heroína também esbarra nos minions. Inimigos corpo a corpo continuam alcançando e acertando a heroína.
- Porquê: pedido do usuário (sobreposição prejudicava a visualização e o foco).
- Impacto: `tests/kiting/test_separacao_inimigos.gd`, modos e unidades.

### D-060 · Aprimoramentos no modo Reflexo
- Status: Aceita (proposta do gerente para os detalhes; ajustável)
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: Inspirado nos aprimoramentos do ARAM (desordem), com nomes e efeitos originais. No início da partida e a cada 60 s, o jogo pausa e oferece 3 aprimoramentos sorteados de um conjunto de ~12; o jogador escolhe um (clique ou teclas 1/2/3). Os efeitos acumulam e melhoram atributos e habilidades da heroína focados em desviar (ex.: velocidade de movimento, recarga do Flash, distância do Q, escudo que absorve um acerto, aviso das habilidades um pouco mais longo, Q com recarga menor, Curar que também acelera, tamanho do corpo menor). O tempo pausado não conta para a partida nem para a reação. A nota (D-051) continua a mesma; o resultado mostra os aprimoramentos escolhidos.
- Porquê: pedido do usuário.

### D-061 · Cenário futurista no modo Reflexo
- Status: Aceita; forma de construir substituída por D-062
- Data: 2026-12-10
- Área: arte
- Decisão: O modo Reflexo ganha uma arena futurista (piso em placas com linhas de neon, bordas holográficas, pilares e luzes de destaque) gerada por script do Blender (como D-015), dentro do orçamento de performance (D-002) e com a paleta (D-019); um arquivo de cenário por arena, com pelo menos 2 variações sorteadas por partida.
- Porquê: pedido do usuário.

### D-062 · Terreno modular com assets CC0 da internet
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Cenários são montados de forma dinâmica a partir de módulos de terreno (piso, bordas, paredes, decoração, luzes) vindos de kits 3D CC0 da Kenney (Space Kit, Tower Defense Kit, Nature Kit, Platformer Kit), no visual isométrico cartoon/low-poly do jogo. Uma biblioteca de módulos (dados), um formato de layout (grade de módulos com rotação) e um construtor que monta o layout com instâncias em lote (MultiMesh) para manter a performance (D-002). As arenas futuristas do Reflexo (D-061) são layouts desse sistema; o mesmo sistema serve para novos cenários.
- Porquê: pedido do usuário.
- Impacto: `art/vendor/kenney3d/`, `data/terreno/`, `src/core/terrain_builder.gd`, testes de arenas.

### D-063 · Iluminação com sol e céu, desfoque e motion blur
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Todos os modos ganham luz ambiente com sol (luz direcional com sombras) e céu (céu procedural no WorldEnvironment, iluminando a cena), mais desfoque de profundidade (DoF leve nas bordas da cena, sem borrar a área de jogo) e motion blur (efeito de pós-processamento próprio, já que o Godot 4 não tem nativo). Cada efeito é uma opção gráfica que o jogador liga/desliga numa tela de Opções; padrão ligado, como pedido. Tudo dentro do orçamento de performance (D-002); se o motion blur atrapalhar a leitura do treino, o usuário pode desligar.
- Porquê: pedido do usuário.

### D-064 · Reflexo: perigos sempre escapáveis e lista de novos tipos
- Status: Aceita
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: Refina D-051. (1) Todo perigo precisa ser escapável só andando, com o tempo de reação típico do elo (D-055): raio e largura limitados pelo tempo de aviso e pela velocidade do herói; o círculo atual fica menor/com mais aviso. (2) Novos tipos de perigo, inspirados em habilidades desviáveis do LoL mas com nomes e visual originais, implementados um por vez (teste primeiro), cada um com cartão no quadro: Bolha de Lentidão; Leque de Disparos; Orbe Pesado; Anel em Expansão; Varredura em Cone; Bumerangue; Disparo Ricochete; Míssil Teleguiado Lento; Raio de Longo Alcance; Linha de Arremesso; Poça Persistente; Feixe Giratório; Investida de Ida e Volta; Chuva de Fragmentos; Muralha Temporária; Gancho.
- Porquê: pedido do usuário (círculo grande demais e pouca variedade).

### D-065 · Farm vira uma lane de verdade
- Status: Aceita (objetivos propostos pelo gerente; ajustáveis)
- Data: 2026-12-10
- Área: modo-farm
- Decisão: Refina D-007/D-027. O Farm passa a ter torre aliada e torre inimiga, waves aliadas e inimigas que lutam entre si (reaproveitando a lane do Controle de Wave), e um adversário (laner inimigo com IA que farma e provoca a heroína com ataques). Objetivos claros na tela, com progresso: meta de CS por minuto do elo escolhido (faixas da D-036), last hit de minions sob a torre aliada, não perder o minion de cerco (canhão, a cada 3 waves), e não ficar abaixo de 30% de vida por causa do adversário. O resultado mostra cada objetivo cumprido ou não.
- Porquê: pedido do usuário (Farm estava simplificado demais).

### D-066 · Aprimoramentos mais fortes e mais frequentes
- Status: Cadência substituída por D-068 (força dos efeitos substituída por D-067)
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: Refina D-060. No Reflexo, a oferta de aprimoramentos vem no início, a cada 30 s e também a cada 10 desvios; os efeitos ficam maiores (ex.: +15% de velocidade, -30% de recarga, +1,5 m no Flash), para serem perceptíveis mesmo em partidas curtas de elo alto.
- Porquê: escolha do usuário ("mais fortes e mais frequentes").

### D-067 · Aprimoramentos claros: velocidade, recarga e vida
- Status: Aceita (leitura do gerente; ajustável)
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: Refina D-060/D-066. As cartas passam a ser melhorias diretas de atributo, em três categorias com ícone próprio: Velocidade de movimento (+15% / +25% / +35% conforme a raridade), Recarga das habilidades (−20% / −30% / −40% em Q, E, R, D e F) e Vida (+1 / +2 / +3 acertos de vida máxima no Reflexo, recuperando o mesmo tanto). O título da carta é o próprio efeito com o número (ex.: "+25% Velocidade de movimento"); ao escolher, a tela mostra o valor antes → depois (ex.: "5,0 → 6,25 m/s"). As cartas especiais anteriores (escudo, aviso maior, corpo menor, distância de Flash/Q) saem do sorteio por enquanto.
- Porquê: pedido do usuário ("as melhorias precisam ser mais claras: velocidade de movimento, tempo de recarga e vida").

### D-068 · Reflexo em turnos de 30 segundos
- Status: Aceita
- Data: 2026-12-10
- Área: modos-futuros
- Decisão: Substitui a cadência da D-066. A partida do Reflexo é dividida em turnos de 30 s, com o número do turno e uma contagem regressiva na tela. As cartas de aprimoramento aparecem no fim de cada 1 minuto de jogo, ou seja, a cada 2 turnos (com o jogo pausado); não há mais oferta no início da partida nem a cada 10 desvios. Uma partida de 5 minutos tem 10 turnos e até 4 ofertas (aos 1, 2, 3 e 4 minutos).
- Porquê: pedido do usuário ("as cartas estão vindo muito rápido; preciso de um turno de 30 segundos"; "a carta aparece no final de cada 1 minuto").


### D-069 · W vira habilidade ativa de velocidade; os 3 acertos viram passiva inata
- Status: Aceita
- Data: 2026-12-10
- Área: kit
- Decisão: Substitui o W da D-031/D-033. O W passa a ser ativo, "Correnteza": ao apertar, +40% de velocidade de movimento por 2 s, instantâneo (não interrompe nem reinicia o ataque básico), recarga 10 s; valores em `game/data/kit_jogavel.tres`, a balancear. O efeito dos 3 acertos seguidos no mesmo alvo (+40 de dano verdadeiro) continua existindo como passiva inata da heroína ("Ressaca", sem tecla), para o exercício "Q + 3 acertos" do modo Combos continuar valendo. A barra de habilidades mostra a recarga do W como as outras, e a carta de Recarga do Reflexo (D-067) passa a valer também para o W. Efeito visual leve de rastro/água nos pés enquanto dura.
- Porquê: pedido do usuário ("altere a habilidade do W para uma habilidade que o personagem consiga ganhar velocidade de movimento"). Números e a passiva inata são proposta do gerente para não quebrar o Combos; o usuário pode ajustar.

### D-070 · Mapa do Kiting futurista com o terreno modular
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: A arena do Kiting passa a usar o terreno modular futurista (D-061/D-062, kits Kenney já baixados), no mesmo estilo isométrico cartunizado: piso de placas, bordas e paredes com detalhes luminosos, alguns elementos de cenário fora da área de jogo. As paredes continuam onde o E (atordoar na parede) precisa delas e o chão continua legível (contraste com unidades, projéteis e marcadores). Montado uma vez (MultiMesh/instâncias), sem custo por frame, dentro do orçamento de perf (D-002).
- Porquê: pedido do usuário ("foque em melhorar o mapa agora, no modo de kiting; ambiente futurístico").

### D-071 · Motion blur ligado à velocidade da heroína
- Status: Aceita
- Data: 2026-12-10
- Área: render
- Decisão: Refina a D-063. Quando a opção Motion blur está ligada, a intensidade do blur acompanha a velocidade da heroína: zero parada, intensidade base andando na velocidade normal, e mais forte acima dela (W, Q, Flash, cartas de velocidade), com um teto. A transição é suave (sem piscar). Com a opção desligada, nada roda (custo zero).
- Porquê: pedido do usuário ("tenha os efeitos motion blur quando estiver correndo").

### D-072 · Animações mais detalhadas sem pesar
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: As animações ganham mais detalhe: transições suaves (blend) entre parado, andar e atacar; preparação e recuo no ataque básico; reação ao levar dano; morte; variação de parado; pequenos efeitos (poeira nos passos, brilho nas habilidades) com partículas em pool. Tudo precisa caber no orçamento de performance atual (D-002, `scripts/perf-budget.json`) no PC do usuário; o perf com 25 unidades não pode piorar além do orçamento.
- Porquê: pedido do usuário ("melhore as animações, traga mais detalhes; o jogo não pode ficar pesado").

### D-073 · Projéteis com chama, rastro e partículas
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Os projéteis (ataque básico e habilidades da heroína, tiros dos inimigos e das torres, projéteis do Reflexo) deixam de ser formas simples: ganham núcleo emissivo (chama/energia), rastro (malha de rastro ou partículas) e um pequeno impacto ao acertar. Cor por dono continua legível (heroína ≠ inimigo). Partículas e rastros em pool, pré-aquecidos (sem travada no primeiro uso), dentro do orçamento de perf (D-002).
- Porquê: pedido do usuário ("os projéteis estão com uma animação muito básica; poderiam ser chamas ou projéteis que deixassem um rastro ou partículas").

### D-074 · Mapa do Kiting maior e explorável
- Status: Aceita
- Data: 2026-12-10
- Área: arte
- Decisão: Amplia a D-070. O Kiting deixa de ser um plano fixo: o mapa é maior, com áreas variadas (caminhos, clareiras, obstáculos, plataformas elevadas com rampas), e a câmera segue a heroína. Os inimigos continuam chegando até ela pelo mapa (navegação com os obstáculos), as paredes servem para o E, e o terreno é montado uma vez a partir de dados, no estilo futurista cartunizado.
- Porquê: pedido do usuário ("o ambiente está apenas com um plano; poderia ser possível mover para mais lugares").

### D-075 · Névoa de guerra
- Status: Aceita
- Data: 2026-12-10
- Área: render
- Decisão: Áreas fora da visão da heroína ficam cobertas por névoa escura; unidades inimigas fora da visão não são desenhadas, e o que está fora da visão e da câmera não é atualizado visualmente (economia de perf). O raio de visão fica em dados. Vale no Kiting e no Farm; no Reflexo a arena inteira continua visível (os perigos precisam ser vistos para serem desviados).
- Porquê: pedido do usuário ("uma visão com a neblina das áreas que não é possível ver no momento, que não estão sendo renderizadas").

### D-076 · Iluminação cinematográfica
- Status: Aceita
- Data: 2026-12-10
- Área: render
- Decisão: Refina a D-063. A iluminação ganha composição cinematográfica: sol baixo com sombras suaves, luz de contorno (rim) nas unidades, neon emissivo no cenário com glow, névoa volumétrica leve, tonemapping filmic/ACES e correção de cor. Cada efeito caro tem chave nas Opções, e o padrão cabe no orçamento de perf no PC do usuário.
- Porquê: pedido do usuário ("trabalhe a iluminação para trazer uma aparência mais cinemática").

### D-077 · Removidos os modos Controle de Wave, Farm e Combos
- Status: Aceita
- Data: 2026-12-10
- Área: escopo
- Decisão: O jogo fica só com os modos Kiting e Reflexo. Os modos Controle de Wave, Farm (incluindo a lane da D-065, torres, minions e o balanceamento de CS por elo) e Combos saem do menu, do código, dos testes, do histórico/resultados e do quadro. O código antigo continua no histórico do git. O W ativo (D-069) e a passiva inata dos 3 acertos continuam no kit. A névoa de guerra (D-075) vale só no Kiting. Substitui as partes da D-065 e das decisões de Wave/Farm/Combos que dependem desses modos.
- Porquê: pedido do usuário ("Remova os modos Controle de Wave, Farm e Combos").

### D-078 · Névoa de guerra mais suave, mais clara e nos dois modos
- Status: Aceita
- Data: 2026-12-11
- Área: render
- Decisão: Refina a D-075. A borda da visão fica bem mais gradual (transição larga, com desfoque suave em vários metros, sem linha marcada) e a área fora da visão fica mais clara: uma penumbra que escurece e dessatura o cenário, sem cobri-lo de preto (o terreno e as formas continuam legíveis). A névoa passa a existir também no Reflexo. No Reflexo, os avisos dos perigos (áreas, linhas, cones) continuam desenhados por cima da névoa, para todo perigo seguir escapável (D-064); os próprios projéteis podem ficar na penumbra.
- Porquê: pedido do usuário ("a penumbra deve ter o limiar mais suave e com desfoque mais gradual; a cor não deve ser tão escura; essa penumbra deve existir nos 2 modos").

### D-079 · Terreno dinâmico no Reflexo
- Status: Aceita
- Data: 2026-12-11
- Área: modos-futuros
- Decisão: No Reflexo o terreno se move e surgem obstáculos durante a partida, sempre com aviso antes (nada aparece em cima do jogador sem tempo de reação, regra da D-055). Tipos iniciais: rampas (o piso sobe/desce e o jogador anda por cima), buracos (abrem com aviso; cair conta como um acerto e o jogador volta para o piso mais próximo), piso molhado (escorregadio: o jogador mantém parte do impulso e demora a parar/virar) e piso pegajoso (reduz a velocidade enquanto pisa). O terreno muda a cada turno de 30 s (D-068) a partir de dados por elo; nunca bloqueia todas as rotas de fuga de um perigo ativo. Valores em dados, a balancear.
- Porquê: pedido do usuário ("no modo de reflexo, preciso que o terreno se mova e surjam obstáculos como rampas, buracos, terrenos molhados e pegajosos"). Detalhes (buraco = acerto, mudança por turno, aviso antes) são proposta do gerente.

### D-080 · Trilha eletrônica gerada pelo jogo, no tempo dos inimigos
- Status: Aceita
- Data: 2026-12-11
- Área: som
- Decisão: O jogo tem trilha eletrônica gerada em tempo real por um sintetizador próprio (sem baixar arquivos), com BPM e tonalidade em dados e camadas que entram conforme a intensidade da partida. Os disparos dos inimigos ficam no tempo da batida: no Kiting, o início do ataque dos atiradores e do corpo a corpo é alinhado à grade de batidas (ou subdivisão), e no Reflexo os lançamentos dos perigos também; o som de cada disparo inimigo é um elemento rítmico da música. Os sons das habilidades e ataques da heroína ficam suaves e afinados na tonalidade da trilha, completando o beat sem atraso perceptível (o som toca na hora do comando). Como os tempos de ataque mudam, o balanceamento por bots (D-036/simulação) é refeito e as regras de escape (D-055/D-064) continuam valendo. Volume de música e efeitos com controle nas Opções.
- Porquê: pedido do usuário ("música no estilo eletrônico sincronizada com os projéteis lançados pelo inimigo; sons das habilidades e ataques da heroína suaves, que combinem com o fundo musical e completem o beat"); escolhas 1a e 2a recomendadas, aprovadas pelo usuário.

### D-081 · Sons das habilidades da heroína como bateria eletrônica suave
- Status: Aceita
- Data: 2026-12-11
- Área: som
- Decisão: Refina a D-080. Todas as habilidades e o ataque básico da heroína soam como elementos suaves de bateria eletrônica (ex.: rimshot, clap, hi-hat, tom eletrônico, shaker), um por habilidade, gerados por script (assets são código) e afinados na tonalidade da trilha, em volume abaixo da música, tocando na hora do comando.
- Porquê: pedido do usuário ("todas as skills do jogador devem ter um som suave de elementos de bateria eletrônica").

### D-082 · Atiradores do Kiting com alcance maior
- Status: Aceita
- Data: 2026-12-11
- Área: balanceamento
- Decisão: Os inimigos de ataque à distância do Kiting passam a atirar de mais longe: `ranged_attack_range` mínimo de 7 m em todo elo (antes 4,3–5,3 m), sempre maior que o alcance do ataque básico da heroína e pelo menos 3 m menor que o raio de visão (D-075). O balanceamento por bots é refeito com o novo alcance.
- Porquê: pedido do usuário ("aumente o alcance dos inimigos que atacam de longe"). O número (7 m) é proposta do gerente.

### D-083 · Reflexo sem indicadores de alcance da heroína
- Status: Aceita
- Data: 2026-12-11
- Área: ui
- Decisão: No Reflexo não aparecem o círculo de alcance do ataque básico nem os indicadores de alcance/limite dos projéteis e habilidades da heroína (ex.: anel de alcance ao mirar, linha/limite de habilidades). Os avisos dos perigos continuam (D-064). O Kiting segue igual.
- Porquê: pedido do usuário ("no modo de reflexo não faz sentido mostrar o alcance de ataque nem os limites dos projéteis"). Leitura do gerente: "limites dos projéteis" = indicadores de alcance da heroína, não os avisos dos perigos.

### D-084 · Natureza do cenário com o Ultimate Nature (Quaternius)
- Status: Aceita
- Data: 2026-12-11
- Área: arte
- Decisão: Elementos da natureza do cenário (árvores, arbustos, pedras, grama, flores) vêm do pacote Ultimate Nature da Quaternius (CC0), baixado em `art/vendor/quaternius/nature/` (FBX). Usados no trabalho de mais detalhes no cenário, combinando com o estilo cartunizado e respeitando o orçamento de performance.
- Porquê: indicação do usuário ("para elementos da natureza, utilize essa biblioteca de assets").

### D-085 · Reflexo como estrada em movimento, com rampas de salto
- Status: Aceita
- Data: 2026-12-11
- Área: modos-futuros
- Decisão: Substitui a parte de rampas e a forma de "terreno que muda" da D-079. O piso do Reflexo passa a se mover de verdade, como uma estrada correndo em uma direção (velocidade em dados por elo, sempre com o mesmo sentido). Os elementos do terreno (buracos, pisos molhados e pegajosos, e novos obstáculos sólidos como barreiras) surgem no horizonte da estrada e vêm junto com ela em direção à heroína, visíveis desde longe (o aviso é vê-los chegando; a regra de reação da D-055 continua). As rampas também vêm pela estrada: ao passar por uma rampa, a heroína salta, fica no ar por um tempo curto (dados) e, no ar, não é atingida por obstáculos do chão, buracos, pisos nem pelos perigos rasteiros; ela continua podendo se deslocar no ar com controle reduzido e cai adiante. A heroína não é empurrada pela estrada: o jogador continua controlando a posição dela na arena; só os elementos do terreno se movem. Os perigos (habilidades) da D-064 continuam vindo como hoje, e saltar de uma rampa é uma forma de desviar dos rasteiros. Valores em dados, a balancear.
- Porquê: pedido do usuário ("as rampas no modo de reflexo não fazem muito sentido; o terreno deveria estar se movendo, como uma estrada; a rampa faria sentido se possibilitasse o personagem saltar de algum lugar alto para desviar de obstáculos que vêm na estrada e de habilidades"). Detalhes (heroína não é arrastada, imunidade no ar, quais perigos são "rasteiros") são proposta do gerente.

### D-086 · Câmera do Kiting no estilo LoL
- Status: Aceita
- Data: 2026-12-11
- Área: controles
- Decisão: Substitui o enquadramento fixo da clareira (mapa D-074). A câmera do Kiting funciona como no LoL: sem nenhum salto automático para o centro do mapa; `Y` alterna entre câmera travada (segue a heroína suavemente, padrão) e câmera livre; com a câmera livre, levar o mouse à borda da tela desloca a câmera (edge pan, velocidade em dados) e a roda do meio arrastada também move; segurar `Espaço` centraliza na heroína enquanto estiver pressionado (D-033); a câmera fica limitada aos limites do mapa. As teclas entram no remapeamento de controles.
- Porquê: bug do usuário ("ao clicar para entrar no palco central, a câmera vai para o centro e fica fixa, e eu perco a visão do personagem; preciso que a movimentação da câmera seja similar à do League of Legends"). Padrão travado é proposta do gerente.

### D-087 · Efeitos sonoros menos artificiais
- Status: Aceita
- Data: 2026-12-11
- Área: som
- Decisão: Refina a D-081. Os efeitos da heroína e do jogo deixam de soar sintéticos: cada som parte de gravações reais CC0 (pacotes Kenney já no repositório: impact, interface, rpg, sci-fi) recortadas e tratadas com o FFmpeg (programa gratuito, já instalado) por um script versionado: camadas (transiente real + corpo), envelope natural, EQ suave, compressão leve, uma cauda curta de ambiência/reverb, normalização de loudness e variação aleatória pequena de tom e volume a cada disparo (para não repetir igual). Continuam no estilo de bateria eletrônica suave e afinados na trilha (D-080/D-081). A trilha gerada (D-080) também ganha o mesmo tratamento de mixagem (saturação leve, reverb e compressão no barramento de música).
- Porquê: pedido do usuário ("os efeitos de áudio estão muito artificiais"; "só deixa os sons menos artificiais"). Escolha da ferramenta (FFmpeg + gravações Kenney CC0) é do gerente, sem novos downloads.

### D-088 · Melhorias da mecânica da estrada do Reflexo
- Status: Aceita
- Data: 2026-12-11
- Área: modos-futuros
- Decisão: Refina a D-085, a partir de pesquisa sobre runners infinitos e jogos de desvio. (1) Velocidade em curva: a estrada começa devagar e acelera a cada turno até um teto; após um acerto, desacelera por alguns segundos. (2) Faixas marcadas: a estrada tem de 3 a 5 faixas (por elo) e cada obstáculo ocupa faixas inteiras. (3) Padrões montados: os obstáculos vêm em blocos desenhados (dados), sempre com saída garantida, apresentando um tipo novo de cada vez. (4) Rampa com propósito: a rampa vem logo antes de uma barreira ou buraco largo. (5) Sem empilhar ameaças: uma habilidade nunca cai na mesma faixa e no mesmo momento de um obstáculo novo. (6) Obstáculos no ritmo: cada obstáculo chega à linha da heroína na batida da trilha (D-080). (7) Densidade casada com a velocidade: o intervalo entre obstáculos é em tempo, e com a estrada mais rápida vêm menos elementos ao mesmo tempo. Junto vai a limpeza visual do piso (fundo calmo, linhas finas, sem efeitos sobrepostos) e a estrada mais lenta.
- Porquê: pedido do usuário ("precisamos refinar como funciona a movimentação do terreno... fica bem difícil de jogar com o terreno se movimentando rápido; pesquise como funciona em outros jogos"); lista proposta pelo gerente, "Implemente todos".

### D-089 · Distribuição pública pelo GitHub Releases
- Status: Aceita
- Data: 2026-12-11
- Área: escopo
- Decisão: O jogo passa a ser distribuído publicamente: cada build do `.exe` (export Windows da D-052, `.pck` embutido) é publicado como release no GitHub (`joao2end/ReflexLane`), com tag `v<versão>` e o commit do `main` empacotado nas notas. O `README.md` vira a vitrine do jogo para quem vai baixar (o que é, modos, controles, capturas, requisitos, botão de download apontando para `releases/latest`), e as instruções do harness ficam numa seção recolhida no fim. Primeira release: `v0.1.0`, do commit `ad075be`. O build da release é gerado numa cópia separada do repositório, sem tocar no `out/export` nem nos atalhos do jogo local.
- Porquê: pedido do usuário ("no github gere o build atualizado do .exe e crie um readme explicativo do jogo e moderno que atraia os usuários a baixar"). Tag, formato das notas e organização do README são escolhas do Claude.

### D-090 · Faixas da estrada com largura fixa e trilhos nas bordas
- Status: Aceita
- Data: 2026-12-11
- Área: modos-futuros
- Decisão: Detalha a D-088. Cada faixa tem largura fixa (3,5–4,5 m, em dados) e a estrada tem `faixas × largura` (3 faixas ≈ 12 m, 5 ≈ 20 m), centrada na arena. Fora da estrada não se anda: há trilhos nas bordas. Os perigos automáticos do Reflexo miram de forma que a fuga caiba dentro da estrada. Depois de um acerto, o salto dura o tempo necessário para ainda passar o obstáculo atrás da rampa.
- Porquê: com faixas dividindo a arena inteira (36 m), cada faixa teria 7–12 m e trocar de faixa seria lento demais. Decisão do gerente para tornar a D-088 jogável.

### D-091 · Estrada do Reflexo em perspectiva, rolagem lisa e salto em arco
- Status: Aceita
- Data: 2026-12-11
- Área: render
- Decisão: Refina a D-085. Com a estrada ligada, a câmera do Reflexo passa a ser em perspectiva (não ortográfica), atrás e acima da heroína, olhando para a frente da estrada, para o piso e os elementos convergirem para o horizonte e crescerem ao se aproximar. A rolagem do piso e o movimento dos elementos são lisos em todo quadro desenhado (interpolação, não saltos a 60 Hz). Ao subir a rampa, a heroína sobe de verdade pela superfície e sai dela num salto em arco contínuo e visível (sem teleporte nem travada), mantendo o controle reduzido no ar; nenhum recurso é criado ou compilado na hora do salto.
- Porquê: feedback do usuário ("ao subir na rampa eu deveria conseguir pular da rampa; hoje tá teleportando e o jogo meio que trava; a movimentação do terreno não tá natural, tá travada; não acompanha a perspectiva do jogador"). Câmera em perspectiva é a leitura do gerente para "acompanhar a perspectiva".

### D-092 · No Reflexo, o E vira um dash que atravessa obstáculos
- Status: Aceita
- Data: 2026-12-11
- Área: kit
- Decisão: Só no Reflexo, o E da heroína é um dash na direção do cursor: avança uma distância fixa (≈5 m) em pouco tempo (≈0,15 s), ignorando a colisão com barreiras, paredes e outros sólidos durante o movimento; passar por cima de um buraco durante o dash não conta como queda, mas terminar dentro de um buraco conta. O dash não sai da estrada (é limitado pelos trilhos das bordas) e, se terminaria dentro de um sólido, termina logo depois dele. Recarga própria em dados (≈6 s), mostrada na barra como as outras; a carta de Recarga (D-067) vale para ele. No Kiting o E continua sendo a Lança da Maré (D-031).
- Porquê: pedido do usuário ("no modo de reflexo, o E deve conseguir dar um dash e atravessar paredes... um avanço que ignora a colisão com objetos"). Números são proposta do gerente.

### D-093 · Armas e aprimoramentos coletáveis no mapa do Kiting
- Status: Aceita
- Data: 2026-12-11
- Área: modos-futuros
- Decisão: O mapa do Kiting (D-074) passa a ter itens coletáveis espalhados em pontos fixos fora da clareira central (incentivam explorar). Dois tipos: (1) Armas — a heroína usa uma por vez e troca ao pegar outra; a arma muda o ataque básico: Arco Longo (+40% alcance, −15% velocidade de ataque), Besta Rápida (+50% velocidade de ataque, −30% dano), Canhão de Maré (projétil mais lento que causa dano em área pequena, +40% dano, −20% velocidade de ataque); a arma padrão volta ao reiniciar a fase. (2) Aprimoramentos temporários (20 s, pegar de novo renova): +25% velocidade de movimento, −30% recarga das habilidades, +30% velocidade de ataque. Os itens reaparecem um tempo depois de coletados (em dados), giram/brilham para serem vistos, aparecem no minimapa da névoa só quando visíveis, e cada um tem ícone e som. Valores por elo em dados; a simulação de balanceamento roda sem itens (os bots não os coletam) para não mudar as faixas já validadas. No Reflexo não entram por enquanto (a estrada já tem seus elementos).
- Porquê: pedido do usuário ("espalhe tipos de armas no mapa; também aprimoramentos de velocidade de movimento, tempo de recarga e velocidade de ataque"). Lista de armas, números e regras são proposta do gerente.

### D-094 · Duração do treino do Kiting escolhida pelo jogador
- Status: Aceita
- Data: 2026-12-11
- Área: modos-futuros
- Decisão: No menu, ao escolher o Kiting, o jogador escolhe a duração do treino: 1, 2, 3, 5 (padrão) ou 10 minutos; a escolha fica salva para a próxima vez e aparece no histórico/resultado. O relógio da partida usa essa duração. A nota por elo (D-036) passa a ser normalizada pelo tempo: fases vencidas e reinícios contam por minuto (equivalente a 5 minutos), para que um treino curto e um longo bem jogados deem o mesmo elo; o bônus de "5 fases em menos de 3 min" vira proporcional à duração. A simulação de balanceamento continua em 5 minutos.
- Porquê: pedido do usuário ("você também deve possibilitar quanto tempo deve durar o treino do modo kite"). Opções e normalização são proposta do gerente.

### D-095 · Perigos do Reflexo com origem visível (lançadores fora da tela)
- Status: Aceita
- Data: 2026-12-11
- Área: modos-futuros
- Decisão: Com a estrada ligada, os perigos do Reflexo deixam de surgir do nada. Cada tipo tem uma origem coerente com a perspectiva: os que viajam pela pista (skillshot/laser, leque, bumerangue, orbe, bolha, investida) saem de lançadores no horizonte, à frente, e chegam pela estrada; os que atingem uma área (círculo, anel, cone) caem do céu, vindos de pontos acima e fora do campo de visão, com um projétil visível descendo em arco até a marca no chão. O aviso no chão (marca de onde vai cair/passar) continua, mas mais discreto e sincronizado com o voo. O tempo do aviso até o impacto segue as regras de reação por elo (D-055/D-064) e o balanceamento atual; nada fica mais difícil. Integra com faixas, padrões e a regra de não empilhar ameaças (D-088). Lançadores e projéteis em pool, sem custo extra relevante.
- Porquê: pedido do usuário ("os disparos para desviar estão vindo do nada; um laser deve vir da frente, do horizonte; projéteis deveriam cair do céu; crie pontos de lançamento fora do campo de visão e a animação saindo desse ponto e chegando na pista").

### D-096 · Submodos do Kiting: Misto, Range, Melee e Survivor
- Status: Aceita
- Data: 2026-12-11
- Área: modos-futuros
- Decisão: Ao escolher o Kiting no menu, o jogador escolhe o submodo: Misto (o Kiting de hoje, corpo a corpo + atiradores), Range (só inimigos que atacam de longe), Melee (só corpo a corpo) e Survivor. Misto, Range e Melee usam as fases, a duração escolhida (D-094) e a nota por elo; Range e Melee reaproveitam os parâmetros por elo, mantendo a regra de nunca ficar mais fácil no elo mais alto, e o balanceamento por bots ganha casos para eles. Survivor não tem elo nem duração: os inimigos surgem sem parar pelo mapa (fora da visão), com dificuldade que sobe com o tempo (mais inimigos, mais rápidos, mais atiradores) até um teto, e a partida acaba quando a heroína morre; a pontuação é tempo sobrevivido e abates, com recorde salvo e mostrado no resultado e no histórico. As armas e aprimoramentos do mapa (D-093) valem em todos os submodos.
- Porquê: pedido do usuário ("no modo de kiting eu preciso que exista outros modos de jogo dentro: kiting de range, kiting de melee e o modo survivor, que sempre vai ficar surgindo inimigos e a dificuldade vai ser progressiva, independente de elo"). Detalhes do Survivor são proposta do gerente.

### D-097 · Salto da rampa com física contínua e heroína correndo na estrada
- Status: Aceita
- Data: 2026-12-11
- Área: modos-futuros
- Decisão: Corrige o salto do Reflexo (D-091). (1) A barreira atrás da rampa nunca empurra nem trava quem está subindo a rampa; a decolagem acontece no topo e o arco passa a barreira com folga, e os padrões deixam espaço para pousar. (2) Física contínua: a velocidade vertical na decolagem é a da subida da rampa e a gravidade é constante (o tempo no ar depende da velocidade de entrada); a altura máxima de dados é ajustada a isso. (3) Sombra do salto sempre embaixo dela desde o primeiro quadro; animação de ar tocando o tempo todo; impulso e pouso sem estalo. (4) Estilo runner: com a estrada ligada, a heroína faz animação de corrida no lugar, sincronizada à velocidade da estrada, enquanto está no chão (também quando parada), em vez de deslizar parada.
- Porquê: feedback do usuário ("o salto permanece com aspecto estranho, parece teleporte, a física não está fazendo sentido"; "quando estou subindo na rampa estou ficando travado pois tem um obstáculo logo após"). Física com gravidade fixa e corrida no lugar são decisões do gerente a partir das medições (e da opção 1, runner, que segue como padrão).

### D-098 · No Reflexo com estrada, a névoa fica só no horizonte
- Status: Aceita
- Data: 2026-12-11
- Área: render
- Decisão: Refina a D-078 no Reflexo com a estrada ligada: a penumbra não esconde nada dentro da estrada até a linha de surgimento; ela fica só além dela, no horizonte, como um degradê de distância. Obstáculos, lançadores e perigos são vistos vindo de longe durante toda a trajetória. Sem estrada (e no Kiting) a névoa segue como na D-078.
- Porquê: feedback do usuário ("os objetos aparecem do nada; a penumbra está ocultando os objetos e deixando ver só quando chega perto; preciso que a penumbra fique lá no horizonte").

### D-099 · E do Reflexo com sensação de dash rápido (referência: E do Lucian)
- Status: Aceita
- Data: 2026-12-11
- Área: kit
- Decisão: Refina a D-092, usando a mecânica do E do Lucian (LoL) só como referência (nome, arte e efeitos continuam originais, D-013). A Investida passa a ser um avanço curto e muito responsivo na direção do cursor: ≈4,25 m em ≈0,18 s com aceleração forte no início e freada suave no fim (ease-out), sai no mesmo quadro do comando, interrompe o movimento atual, e a heroína termina parada e pronta para agir. Recarga base menor (≈4 s), e cada perigo desviado "por pouco" (o perigo resolve como desvio com a heroína a menos de ≈1 m da área/linha) reduz a recarga em ≈1 s. Ganha animação própria de impulso (corpo inclinado para frente), rastro leve de imagens/fitas e o som de escova já existente. Continua atravessando obstáculos e sem sair da estrada.
- Porquê: pedido do usuário ("o E no modo reflexo deveria dar um salto para frente como o E do Lucian; pode ser o do Lucian mesmo"). Números e a redução de recarga são proposta do gerente.

### D-100 · Teto de altura no salto da rampa
- Status: Aceita
- Data: 2026-12-11
- Área: modos-futuros
- Decisão: Refina a D-097. Subindo a rampa andando contra a estrada, a velocidade da heroína ao longo da rampa é limitada para que a velocidade vertical de decolagem não passe de um teto (em dados), e o pico do salto fica entre a altura da rampa + folga sobre a barreira e no máximo ≈3,5 m. A física continua contínua (a velocidade vertical na decolagem é a da subida) e a gravidade fixa.
- Porquê: com a rampa de 45° e a heroína andando a 5 m/s, o salto chegava a ≈9 m de altura, o que não é jogável. Decisão do gerente.

### D-101 · Cenário com mais detalhes
- Status: Aceita
- Data: 2026-12-11
- Área: arte
- Decisão: O cenário ganha mais detalhes nos dois modos, mantendo o estilo isométrico cartunizado futurista e a leitura (fundo calmo, perigos com contraste). Kiting: fora da área de jogo e nas bordas, natureza do pacote Ultimate Nature (D-084) misturada à base futurista — árvores, arbustos, pedras, grama e flores em canteiros e ilhas, com variação de escala/rotação; detalhes de chão (placas, fendas, luzes de piso) e props futuristas extras longe das rotas. Reflexo: laterais da estrada com vegetação e estruturas passando junto com a estrada (parallax), postes de luz e placas, nada dentro das faixas. Tudo montado uma vez por dados com MultiMesh/instâncias, LOD/culling, dentro do orçamento de performance; nada bloqueia visão ou caminho dentro da área jogável.
- Porquê: pedido do usuário ("preciso que trabalhe no cenário, trazendo mais detalhes"; "para elementos da natureza, utilize essa biblioteca").

### D-102 · ESC pausa a partida
- Status: Aceita
- Data: 2026-12-11
- Área: controles
- Decisão: Substitui o "Esc volta ao menu" da D-047. Em qualquer modo (Kiting e submodos, Reflexo), ESC pausa a partida em vez de encerrá-la: o jogo congela (tempo, inimigos, perigos, estrada, música baixa) e abre um menu de pausa com Continuar (ou ESC de novo), Opções e Sair para o menu (com confirmação). Sair pela pausa não grava resultado nem conta para o elo. Fora de partida, ESC volta uma tela.
- Porquê: pedido do usuário ("o ESC deve pausar o jogo, não deve encerrar o jogo atual").

### D-103 · Natureza só no Kiting, e visível na câmera
- Status: Aceita
- Data: 2026-12-11
- Área: arte
- Decisão: Corrige a D-101. A vegetação e as estruturas das laterais da estrada saem do Reflexo (a estrada fica como antes, só com trilhos). No Kiting, o cenário de natureza precisa aparecer de verdade na câmera atual: além do que fica fora dos muros, entram árvores baixas, arbustos, pedras, grama e flores em ilhas e canteiros não andáveis dentro do mapa (nos obstáculos, cantos e beiradas das rotas), sempre sem bloquear caminho, visão dos inimigos nem a leitura do chão; parte do cenário fica dentro do raio de visão em situações normais de jogo, e a névoa (penumbra clara, D-078) deixa as silhuetas da natureza reconhecíveis.
- Porquê: correção do usuário ("você colocou as árvores e o cenário no modo errado; deveria estar no modo de kiting, não no modo de reflexo").

### D-104 · Estilo visual B: Ruínas bioluminescentes
- Status: Aceita
- Data: 2026-12-14
- Área: arte
- Decisão: Substitui o visual "neon de computador" das D-062/D-070/D-085 (a mecânica e a geometria de colisão não mudam). Referência: `docs/img/estilo/estilo_B_bioluminescente.png` e o documento "ReflexLane: estilo visual para unir personagens e natureza". Cenário de ruínas antigas na floresta à noite: muros e obstáculos viram blocos de pedra chanfrados cinza-azulados (#3a4656) com runa/cristal ciano (#2fd6c8) no topo, mesmo tamanho e colisão; obstáculos internos viram ilhas de pedra baixas com plantas, flores emissivas ciano e 1–2 cristais violeta (#9b6cf2), flores raras rosa (#f27eb8); chão de laje escura azulada (#1d2a33) com placas sutis no lugar da grade neon (linhas muito fracas se ajudarem a medir distância); natureza recolorida ao luar (verde × 0,45–0,7 puxado para azul-petróleo). Personagens iguais, com rim light leve na cor do time e detalhe do elemento brilhando discretamente. Luz: luar direcional fraco e frio (#a9c2ff) com sombras suaves, luz pontual quente (#ffd9a0) seguindo a heroína com o raio da visão, emissão só em runas/cristais/flores/marcadores, glow leve, vaga-lumes esparsos fora da área de jogo. Reflexo: a estrada vira ponte/calçada de pedra antiga, os trilhos roxos viram faixas de runa ciano; rampas, buracos e pisos mantêm as cores de perigo. Times, alcance e dano não mudam de cor. Primeiro no Kiting, depois no Reflexo, com capturas de antes e depois, dentro do orçamento de performance.
- Porquê: escolha do usuário pela opção B no documento de estilo visual (os personagens e a natureza Quaternius destoavam da arena neon).

### D-105 · Novos monstros no Kiting e E vira escudo
- Status: Aceita
- Data: 2026-12-14
- Área: modos-futuros
- Decisão: O Kiting ganha dois tipos de monstro além do corpo a corpo e do atirador (D-021/D-082): (1) Gosmento — lança uma gosma orgânica em arco que, ao cair, deixa uma poça; quem fica na poça leva lentidão (≈40%) e dano ao longo do tempo enquanto estiver nela (e ≈1 s depois de sair); a poça dura alguns segundos; o lançamento é telegrafado e a área de queda aparece antes. (2) Atordoador — dispara um projétil mais lento e bem telegrafado; se acertar, a heroína fica atordoada por 1 s (não anda, não ataca, não usa habilidades). Os dois entram nas fases mais altas do Misto, no Range (submodo de ataque à distância) e no Survivor ao longo do tempo; números por elo em dados, mantendo a regra de nunca ficar mais fácil no elo mais alto, e o balanceamento por bots é refeito. Além disso, no Kiting o E deixa de ser a Lança da Maré e vira um escudo: ao apertar, por ≈2 s, a heroína bloqueia todos os projéteis de monstros que a atingiriam (fogo, gosma e o projétil atordoante); não bloqueia ataques corpo a corpo; recarga ≈8 s; visual de bolha d'água e som próprio. No Reflexo o E continua a Investida (D-099).
- Porquê: pedido do usuário ("preciso de mais variações de monstros: um que jogue uma gosma em formato orgânico, que dá slow e dano ao decorrer do tempo; outro que, se acertar o projétil, o jogador sofra um stun de 1 segundo; e a habilidade do E seja um escudo que bloqueia os projéteis dos monstros"). Números e em quais fases entram são proposta do gerente.

### D-106 · Reflexo: E avança para frente, R gancho nas argolas, Espaço pula
- Status: Aceita
- Data: 2026-12-14
- Área: kit
- Decisão: Só no Reflexo com a estrada ligada. (1) Refina D-092/D-099: a Investida (E) sempre avança para frente na estrada (em direção ao horizonte); o cursor só inclina a direção para os lados, até ≈45°, e nunca para trás; mantém distância, ease-out, atravessar obstáculos e trilhos. (2) O R vira um gancho: argolas flutuam no ar sobre a estrada e vêm junto com ela; apertar R prende a heroína à argola mais próxima dentro de um alcance (dados), ela é puxada até ela e fica pendurada por ≈1,5 s (ou até soltar com R de novo), no ar e imune a obstáculos do chão e perigos rasteiros como no salto (D-085), e então cai seguindo a física do salto (D-097); sem argola no alcance, o R não gasta recarga; recarga ≈6 s; as argolas aparecem com frequência suficiente para ser uma rota de desvio, nunca em cima de outra ameaça. (3) Espaço faz a heroína pular no lugar (física da D-097, pico ≈1,5 m), só no chão, com uma recarga curta (≈0,8 s); no ar ela fica imune ao que é rasteiro como no salto da rampa. No Kiting nada muda (R Hora da Cheia, Espaço centraliza a câmera).
- Porquê: pedido do usuário ("o dash deve ser um avanço para frente no modo de reflexo"; "o R deve ser um gancho que se prenda à estrutura mais próxima; implemente argolas flutuando; o R vai ser usado para se pendurar, para desviar de obstáculos"; "a tecla espaço deve possibilitar o personagem pular no modo de reflexo"). Números são proposta do gerente.

### D-107 · Mapa montado por módulos semânticos, com regras e aleatoriedade
- Status: Aceita
- Data: 2026-12-14
- Área: arte
- Decisão: Esclarece a D-062. "Modular" quer dizer montagem por módulos, não um mapa dividido em quadrados. O cenário passa a ser composto assim: (1) **Tipos de terreno** com formas orgânicas (manchas, faixas e curvas, não células): laje de ruína, grama, terra/trilha, água rasa/rio, pedra/rocha, clareira. Cada tipo é um módulo de dados (material do chão, cor da paleta do estilo B, regras). O chão mistura os tipos com bordas suaves e irregulares (máscara de tipos + ruído, num único material), sem emendas retas de ladrilho visíveis. (2) **Módulos de assets** (árvores, arbustos, pedras, flores, juncos, cristais, ruínas, postes de runa, pontes etc.) com etiquetas. (3) **Regras semânticas** ligam tipo de terreno a assets: o que pode nascer em cada tipo, densidade, espaçamento mínimo, faixa de escala e rotação, afinidades (ex.: juncos e pedras nas margens do rio, árvores perto da água e longe das rotas, ruínas e cristais na laje, flores em clareiras, postes ao longo da trilha) e proibições (nada que bloqueie rota, visão dos inimigos ou a leitura do chão; nada alto do lado da câmera). (4) Um **gerador** monta o mapa aplicando as regras com uma semente: mesma semente dá o mesmo mapa (testável); a partida usa uma semente nova, então os detalhes variam a cada partida dentro das regras. A geometria de jogo do Kiting (rotas, muros, obstáculos, colisão, plataformas e rampas) não muda, para manter o treino e o balanceamento (D-055/D-064); o que muda é como o mapa é composto e mostrado (os blocos de colisão ficam como ilhas/ruínas de formas orgânicas por cima). Rio e água rasa ficam fora da área andável ou só como visual raso. Montagem uma vez por partida, em lote (MultiMesh), dentro do orçamento de performance (D-002). Substitui a lista fixa de decoração gerada offline (D-101/D-103). Primeiro no Kiting; o Reflexo continua sem natureza na lateral (D-103).
- Porquê: esclarecimento do usuário ("quando eu falei modular, não necessariamente precisava dividir todo o mapa em quadrados... a construção seria semântica, onde tipos de terrenos se atrelariam a tipos de assets e você construiria o mapa de forma inteligente com base em regras, mas trazendo uma possibilidade de aleatoriedade"). Manter a geometria de jogo fixa é leitura do gerente.
- Impacto: `src/core/` (gerador semântico, chão misturado), `data/terreno/` (tipos de terreno, módulos de assets, regras), Kiting, testes de cenário.

### D-108 · Pulo do Espaço mais alto e mais rápido
- Status: Aceita
- Data: 2026-12-14
- Área: kit
- Decisão: Refina a D-106 no Reflexo. O pulo do Espaço sobe mais e fica no ar bem menos tempo: pico ≈2,2 m (antes 1,5 m) com uma gravidade própria e forte (25 m/s², dado `space_jump_gravity`), dando ≈0,84 s no ar (o mínimo para passar por cima de um buraco de 2 m na velocidade da estrada); recarga 0,7 s (antes ≈1,65 s com a gravidade lenta da rampa, 4,4 m/s²). A queda depois de soltar o gancho (R) usa a mesma gravidade forte. O salto da rampa (D-097/D-100) continua com a física dele, porque o alcance horizontal dele faz parte das regras de escape; dá para acelerar depois se o usuário quiser.
- Porquê: pedido do usuário ("tá demorando muito pra cair no chão. O pulo deve ser mais alto e mais rápido"). Números são proposta do gerente.

### D-109 · Reflexo em levas com dificuldade crescente e movimento mais realista
- Status: Aceita
- Data: 2026-12-14
- Área: modos-futuros
- Decisão: Só no Reflexo com estrada. (1) **Levas:** os obstáculos e perigos chegam em levas (≈10–14 s de ameaças), separadas por um respiro curto (≈2,5 s com a estrada livre e o aviso "Leva N"). Cada leva tem um tema montado a partir dos padrões (D-088) e a dificuldade sobe leva a leva por uma curva em dados: velocidade da estrada, intervalo entre elementos, faixas bloqueadas ao mesmo tempo, quantos tipos se misturam, lançadores e perigos aéreos (a partir da 3ª leva) e trechos que pedem pulo, gancho ou investida. Tipo novo aparece primeiro sozinho e numa leva mais calma. Levar um acerto baixa um degrau da curva na leva seguinte (em vez de travar a progressão). Sempre com saída garantida (D-055/D-064). Os turnos de 30 s e as cartas (D-068) continuam; as levas correm dentro deles. (2) **Movimento mais realista:** aceleração e freada curtas (sem velocidade instantânea), inclinação do corpo na direção do movimento, passada no ritmo da velocidade (pés sem deslizar), controle lateral reduzido no ar, pouso com leve compressão e poeira. (3) **Habilidades:** o gancho balança como pêndulo sob a argola e, ao soltar, ela sai com o embalo do balanço; a investida termina com um pequeno embalo para a frente; o pulo mantém a física da D-108. (4) **Obstáculos com reação física:** piso molhado faz escorregar (a heroína mantém o embalo e demora a mudar de direção), piso pegajoso prende e solta aos poucos, bater numa barreira dá um tropeço curto com recuo em vez de efeito seco, cair num buraco tem queda visível. Sem nenhum atraso na resposta aos comandos.
- Porquê: pedido do usuário ("precisamos refinar mais a movimentação, habilidades e obstáculos. Preciso de algo mais realista. Os obstáculos devem vir em levas e ir aumentando sua dificuldade gradativamente"). Os itens e números são proposta do gerente.

### D-110 · Projéteis do Reflexo entram um tipo de cada vez, sem sobrecarregar a estrada
- Status: Aceita
- Data: 2026-12-14
- Área: modos-futuros
- Decisão: Refina a D-109 (levas) e a D-095 (lançadores). Os projéteis/perigos lançados no Reflexo seguem uma progressão própria por leva: quando começam (3ª leva), vem **um único tipo** por um tempo (pelo menos uma leva inteira); cada tipo novo entra depois, primeiro sozinho, e só nas levas seguintes passa a se misturar com os anteriores, aumentando aos poucos quantos tipos dividem a leva. Limites sempre em dados por leva: **no máximo N projéteis no ar ao mesmo tempo** (1 na primeira leva com projéteis, crescendo devagar até um teto de ≈3), **intervalo mínimo entre disparos** (≈1,2 s no começo, nunca abaixo de ≈0,6 s), nunca dois do mesmo tipo disparados juntos, e um projétil nunca cai no mesmo momento e lugar de um obstáculo novo (D-088). Sempre existe uma rota livre para desviar (verificado pelo bot de escape, D-055/D-064). Nada de lançar vários de uma vez enchendo o mapa.
- Porquê: pedido do usuário ("agora todos os projéteis estão vindo de uma vez, não dando espaço para desviar... vem só um tipo de projétil por determinado tempo e depois vem outros tipos com avançados níveis... vai se misturando... mas não deve ser instanciados os mesmos projéteis ou os vários projéteis de uma vez só, sobrecarregando todo o mapa"). Números são proposta do gerente.

### D-111 · O E do Reflexo nunca leva a heroína para trás
- Status: Aceita
- Data: 2026-12-14
- Área: kit
- Decisão: Correção de bug (reforça D-106). Com a estrada ligada, depois de um E ela nunca termina atrás de onde apertou E, nem volta sozinha depois (só uma nova ordem de andar para trás a leva para trás). Três causas medidas e corrigidas: (1) o fim do dash era preso ao limite antigo da arena, que o embalo da D-109 e a caminhada ultrapassavam; agora andar, o dash e o embalo têm um só limite à frente (a linha onde os elementos nascem) e no limite o dash não anda em vez de voltar; (2) o E não cancelava o tropeço da barreira (D-109), que voltava depois do dash; agora cancela; (3) uma barreira que chegava durante o embalo a jogava para trás dela; com a estrada andando o fim do dash e do embalo é resolvido contra onde as barreiras vão estar, e ela fica do lado do horizonte (com a estrada parada o embalo continua parando na barreira).
- Porquê: relato do usuário ("o avanço do personagem no modo de reflexo ainda está voltando para posições anteriores... deve avançar para frente, não para trás, não voltar no tempo").

### D-112 · Estrada do Reflexo mais larga em todos os elos
- Status: Aceita
- Data: 2026-12-14
- Área: modos-futuros
- Decisão: Refina a D-088/D-090. Com a estrada ligada, a estrada tem sempre 5 faixas de 4,5 m (22,5 m) em todos os elos, em vez de 3 a 5 faixas de 4 m (12 a 20 m). A dificuldade por elo vem de quantas faixas são bloqueadas ao mesmo tempo, da velocidade e da mistura, não da largura. A câmera da estrada se ajusta para mostrar as duas bordas sempre, com a heroína no terço de baixo. Sempre há saída garantida (D-055/D-064). O plano maior (ordem de estreia por leva, troca de Q e W) está no documento "Plano do Reflexo: progressão, área e habilidades" e aguarda aprovação.
- Porquê: pedido do usuário ("a área atual onde posso me movimentar no jogo de reflexo está muito reduzida").

### D-113 · Reflexo como pista montada inteira que a heroína percorre
- Status: Aceita
- Data: 2026-12-14
- Área: modos-futuros
- Decisão: Redireciona o plano de progressão do Reflexo e muda a D-085/D-091/D-097 (estrada que se move sozinha). (1) **Pista montada**: no início da partida a pista inteira é montada de uma vez a partir dos padrões (D-088), com semente, em trechos que correspondem às levas (D-109) e ficam mais difíceis ao longo da distância; os obstáculos (barreiras, buracos, pisos, rampas, argolas, trechos de habilidade) ficam parados no lugar. (2) **A heroína anda pela pista** com os comandos normais e a câmera da estrada a segue; a estrada não a empurra nem a arrasta, então ela nunca fica presa no começo da tela. Para manter a pressão de corrida, uma maré lenta avança por trás a uma velocidade mínima por trecho; encostar nela é um acerto e a empurra para a frente. (3) **Projéteis desenhados enquanto ela anda**: os lançadores disparam conforme ela avança (pela posição dela na pista e pelo tempo, no tempo da música), sempre à frente dela, com as regras da D-110 (um tipo por vez, limite no ar, intervalo mínimo, nunca no mesmo lugar e momento de um obstáculo). (4) **Desafio desde o começo**: o 1º trecho já tem barreiras e buracos, o 2º traz o primeiro tipo de projétil e o 3º mistura terreno e projétil; nada de trechos vazios no início. (5) **Área sempre larga**: os 22,5 m da D-112 valem em toda a pista; nenhum trecho reduz a área andável a menos de 2 faixas livres fora dos trechos de habilidade. (6) Teste automatizado reproduz o travamento no começo e a área reduzida na 3ª fase antes da correção, e garante que um robô consegue andar do início ao fim dos 3 primeiros trechos.
- Porquê: pedido do usuário ("as 3 primeiras fases não tem quase nenhum desafio... na terceira fase a área que o personagem pode andar é muito reduzida... monte já a pista toda com os obstáculos... a parte que tem as habilidades que eu preciso desviar vai ser já meio que desenhada no momento que eu estiver andando... estou ficando travado no começo da tela e não consigo andar... crie um teste"). A maré que avança por trás é proposta do gerente.

### D-114 · Modo Reflexo removido do jogo
- Status: Aceita
- Data: 2026-12-15
- Área: modos-futuros
- Decisão: O jogo passa a ter só o modo Kiting (com os submodos Misto, Range, Melee e Survivor). O modo Reflexo sai do menu, do código, dos dados e dos testes, junto com o que só ele usava (estrada, pista, levas, lançadores, argolas, câmera da estrada, investida/gancho/pulo do Reflexo). O que o Kiting usa continua. O trabalho pendente do Reflexo (D-085 a D-113, plano de progressão e troca de Q e W) fica cancelado. O histórico fica no git.
- Porquê: pedido do usuário ("Remova o modo de reflexo").

### D-115 · Kiting em mundo aberto
- Status: Aceita
- Data: 2026-12-15
- Área: arte
- Decisão: Substitui a arena fechada do Kiting (D-070/D-074) e amplia a D-107. O mapa do Kiting vira um mundo aberto contínuo gerado a cada partida pelo gerador semântico da D-107 (com semente), agora também para a geometria de jogo: tipos de terreno em regiões orgânicas (laje de ruína, grama, trilha, rio, rocha, clareira, floresta), com rios que só se cruzam por vaus e pontes, afloramentos de rocha, ruínas e bosques como obstáculos, clareiras e trilhas. Regras garantem que toda a área andável é conectada, sem becos estreitos nem bolsões sem saída, e que sempre há espaço para desviar. O mundo é grande (≈250 × 250 m) e tem bordas naturais (penhascos, água funda ou mata fechada), sem muros quadrados. Os inimigos surgem ao redor da heroína, fora da visão (névoa), e vêm até ela; as fases, os submodos, o Survivor e os coletáveis continuam, espalhados pelo mundo perto dela. A câmera segue no estilo LoL. Montagem por blocos (chunks) com ativação por distância e instâncias em lote, dentro do orçamento de performance (D-002). O balanceamento por bots é refeito.
- Porquê: pedido do usuário ("Preciso que o mapa seja de mundo aberto no modo kiting"). Tamanho, bordas e surgimento dos inimigos são proposta do gerente.

### D-116 · Kit do Kiting = armadura + armas liberadas por missões
- Status: Aceita (aprovada pelo usuário em 2026-12-15)
- Data: 2026-12-15
- Área: kit
- Decisão: O kit da heroína passa a ser 1 armadura + até 2 armas liberadas, escolhidas numa tela de montagem antes da partida (troca de arma com 1 e 2). Armas e armaduras são conquistadas por missões salvas entre partidas (referência de mecânica: Megabonk e Mega Man; nomes, arte e efeitos originais). Plano com a lista de armas, armaduras (o que cada uma muda em Q, W, E, R e passiva) e missões no documento "Plano do Kiting: missões, armas e armaduras". Toda armadura mantém pelo menos duas ferramentas de desvio. As armas deixam de ser coletáveis no mapa; os aprimoramentos temporários continuam. Implementação depois do mundo aberto (D-115) e da aprovação.
- Porquê: pedido do usuário ("devem existir armas que são conquistadas com base em missões alcançadas, como no megabonk... sistema de melhorias baseando-se nos jogos antigos do mega-man, onde vc conquista armadura que alteram suas habilidades. O kit vai ser armadura + armas liberadas").

### D-117 · Relevo e realismo do mundo do Kiting
- Status: Aceita
- Data: 2026-12-15
- Área: arte
- Decisão: Refina a D-115 e a D-107 e substitui a leitura "mundo plano" do contrato da D-115 (as plataformas e rampas de blocos da D-074 continuam fora). O mundo aberto do Kiting deixa de ser plano e passa a ter relevo natural, mantendo o estilo B (D-104). (1) **Relevo contínuo**: um campo de altura liso sobre o mundo todo (ruído em várias escalas, com formas e não células), com colinas, cristas, platôs baixos, depressões e vales; desnível de ≈8–12 m no mundo, chão sempre liso (sem degraus). (2) **Declive decide onde se anda**: até ≈28° é andável (encostas e rampas naturais); acima disso é encosta íngreme ou penhasco (rocha exposta, não andável). Onde dois níveis se encontram por penhasco, o gerador abre rampas naturais largas para manter a área andável conectada; todas as garantias de navegação da D-115 (um componente, largura mínima, sem bolsões, rota de fuga, caminho) continuam valendo com o relevo. (3) **Rios encaixados**: o rio corre pelo fundo dos vales, com o leito abaixo das margens e descendo sempre ao longo do curso; as margens descem suaves até a água; vaus ficam nos trechos rasos e pontes onde o vale é mais fundo. (4) **Vegetação e rochas por regras de terreno**: além do tipo de terreno (D-107), as regras de colocação passam a usar altura, declive e distância da água: árvores e bosques em vales e encostas suaves, juncos e pedras nas margens, pedregulhos e rochas nas encostas íngremes e topos, flores e grama alta em áreas planas e clareiras, cristais e ruínas na laje. A distribuição é aleatória com espaçamento mínimo e aglomerados por ruído de densidade, sem grade; escala, rotação e leve inclinação variam, e tudo assenta no chão. (5) **Cor e detalhes naturais**: a cor do chão varia com altura, declive (rocha exposta nas encostas), umidade (mais escuro e esverdeado perto da água) e ruído em duas escalas; trilhas gastas, pedrinhas e musgo como detalhe. (6) **Jogo sobre o relevo**: heroína, inimigos, coletáveis e marcadores ficam no chão em qualquer altura; projéteis seguem o chão; a câmera acompanha a altura; o relevo tapa a visão (névoa): topos de colina, cristas e penhascos entre a heroína e um ponto escondem o que está atrás (linha de visão em 3D sobre o chão), além de rochas, ruínas e mata. A clareira de início continua livre e suave, mas pode ter declive leve como o resto do mundo; nenhum teste nem regra de jogo assume chão em altura 0: todas as medições (piso, alcance, linha de visão, câmera, separação, coletáveis, cenários antigos) consideram superfícies com declive. Montagem por blocos, dentro do orçamento de performance (D-002).
- Porquê: pedido do usuário (acha o mapa do Kiting "muito artificial e com terreno plano"; quer relevo com elevações, colinas, vales e rampas, rios que encaixam no relevo, vegetação e rochas distribuídas por regras com aleatoriedade e sem grade de quadrados, variação de cor e detalhes naturais, no estilo B). Números (desnível, declive, regras) são proposta do gerente, e o tamanho do relevo foi aprovado. Visão tapada pelo relevo e testes com declive em todo lugar, inclusive no início: pedido do usuário ("preciso que os testes considerem superfícies com declive"; topos altos escondendo o que está atrás: "faça isso").
- Ajuste (2026-12-17): à noite, fora da luz da heroína, o mapa ficava quase preto e o relevo sumia. O luar da noite (ciclo de dia e noite, D-125) fica um pouco mais claro para o chão e as encostas aparecerem em silhueta na hora mais escura, mantendo o clima noturno e o contraste dos inimigos e marcadores. Pedido do usuário ("Sim" para clarear o luar).
- Ajuste (2026-12-18): o chão ainda usava a paleta escura do estilo B, e na hora mais escura do ciclo (fim do crepúsculo) ficava quase preto. O chão passa para as cores do estilo A (D-125), com grama verde, trilhas de terra e pedra clara nas encostas, um pouco mais claro, para valer em qualquer hora sem mudar o clima da noite. O limite de chamadas de desenho da Arena3D na tela sobe de 48 para 64, por medição, porque com todos os blocos montados (D-129) os obstáculos chegam a 60; a D-121 trocará esses modelos. Porquê: pedido do usuário ("Siga o recomendado"); limite decidido pela gerência.
- Ajuste (2026-12-18, balanceamento): o relevo deixa as partidas um pouco mais difíceis. Os números da D-136 mudam pouco: Misto Expert com velocidade do inimigo 3,75; Range com recarga do atirador 1,47 no Fácil e 1,5675 no Médio; Melee Fácil com velocidade 1,7803 e preparo 1,2748; Melee Difícil com velocidade 1,575 e preparo 1,4379. O Melee Expert sobe a velocidade para 1,4764, só o bastante para manter a ordem da D-136 (o Expert não é mais lento que o Difícil); o test_balanceamento_melee::1, com o robô perfeito perdendo no Melee Expert, fica vermelho e conhecido até o ajuste da D-147. Porquê: decisão da gerência, por ser ajuste pequeno e reversível.
- Impacto: `src/core/` (campo de altura, `TerrainMap` com declive, gerador do mundo, chão misturado com relevo, névoa sobre o relevo), `data/terreno/` (parâmetros do relevo e regras de colocação por altura/declive/água), Kiting (unidades, projéteis e câmera sobre o chão), testes do mundo aberto. Implementado depois da D-115 entrar no `main`.

### D-118 · Projéteis com som de fogo e passos reais no Kiting
- Status: Aceita (download do pacote de fogo aprovado pelo usuário em 2026-12-15)
- Data: 2026-12-15
- Área: som
- Decisão: Refina a D-081/D-087. O projétil da heroína soa como uma chama sendo lançada (suave, afinada à trilha) e os projéteis dos inimigos (atirador, gosma, atordoador) também soam como fogo, mais ásperos e distintos do dela; os disparos continuam no tempo da música (D-080) e discretos. Os passos da heroína viram passos reais (gravações Kenney Impact Sounds já no repositório, CC0), com variações sem repetir e conforme o tipo de chão (pedra/laje ou grama/terra). Sons de fogo de um pacote CC0 (proposto: "Fire Staff Sound Effects", LEGIT Audio, OpenGameArt), com origem e licença em `game/assets/sons/CREDITOS.md`; sem o download, o fogo é gerado por síntese em `art/sons/gerar_efeitos.py`.
- Porquê: pedido do usuário ("o som dos projéteis do personagem tenha barulho de chama saindo, de fogo... os passos dele tenham um som de passos mesmo... os projéteis dos inimigos devem ser um barulho de fogo... pesquise variações de sons de assets com barulho de fogo").

### D-119 · Obstáculos e estruturas do mundo aberto com os modelos baixados
- Status: Aceita
- Data: 2026-12-15
- Área: arte
- Decisão: Refina a D-104/D-115. No mundo aberto do Kiting, nada de bloco procedural (caixas de pedra com quadrado ciano): todo obstáculo e estrutura usa os modelos 3D baixados (CC0), recoloridos para o luar do estilo B. Afloramentos de rocha: rochas grandes e altas do Kenney Nature Kit (rock_large*, rock_tall*, stone_*) e Rock/Rock_Moss do Quaternius Ultimate Nature, em grupos com tamanhos e giros variados. Ruínas: colunas, colunas quebradas, obeliscos e blocos de estátua do Kenney Nature Kit (statue_*), com runas/cristais só como detalhe pequeno. Bosques: árvores do Quaternius e do Kenney (pinheiros, carvalhos), arbustos e tocos. Borda: penhascos do Kenney (cliff_*), mata fechada e água funda. Pontes: bridge_stone/bridge_wood do Kenney; vaus: pedras de passagem (path_stone, stone_smallFlat). A colisão e a área andável continuam vindo do gerador (D-115); o visual cobre a área bloqueada sem invadir chão andável nem tapar a heroína, dentro do orçamento de performance (MultiMesh por modelo, D-002).
- Porquê: pedido do usuário (comentário na captura do mundo aberto: "isso aqui não está conversando com os assets do jogo que foram baixados").
- Complemento (2026-12-18): vale no estilo A (D-125), não no estilo B: os modelos não são recoloridos ao luar, e sim nas cores do estilo A (verdes naturais, pedra cinza clara, madeira e terra marrons, foscos, sem brilho), tanto os do Kenney quanto os da Quaternius usados no mundo. Saem do mundo aberto, sem exceção como "detalhe pequeno": os blocos quadrados azul-ardósia, os blocos com quadrado ciano no topo, as runas ciano, os cristais roxos/violeta, os pontinhos ciano, os juncos e postes de runa procedurais e qualquer outro bloco/caixa abstrato (inclusive em peças de relevo, rampas, bordas, pontes e vaus). Todo obstáculo, estrutura e decoração do mundo aberto vem só dos pacotes já baixados (Quaternius Ultimate Nature e Kenney Nature Kit, em `art/vendor`), sem download novo; nada no cenário brilha. O chão do relevo continua com o material de terreno do estilo A. Colisão, área andável, alturas do relevo, cobertura da área bloqueada, variedade de modelos, MultiMesh por modelo e o orçamento de performance seguem como acima. Porquê: pedido do usuário (captura do mundo aberto de dia, com os aglomerados de blocos com cristais roxos e o afloramento de blocos com quadrado ciano circulados; pediu remover os retângulos abstratos do mundo e usar só os assets dos pacotes já baixados). Prioritária.

### D-120 · Heroína segura a arma equipada e itens com modelos que representam o que são
- Status: Aceita (download dos dois pacotes aprovado pelo usuário em 2026-12-15)
- Data: 2026-12-15
- Área: arte
- Decisão: A heroína segura na mão o modelo 3D da arma equipada (troca junto com a arma, inclusive pelas teclas 1 e 2 da D-116), e a tela de montagem mostra o mesmo modelo de cada arma. As melhorias temporárias no mapa deixam de ser losangos brilhantes e viram objetos que representam o efeito (velocidade, recarga, fúria), mantendo o brilho e o anel para serem vistas. Modelos CC0: Quaternius "Medieval Weapons" e "Fantasy Props MegaKit" (Standard, gratuito), mais os modelos do Kenney já baixados. Proposta de mapeamento: Jato d'Água = cajado, Arco Longo = arco, Besta Rápida = arco curto, Canhão da Maré = canhão pequeno (Kenney), Disco Bumerangue = escudo redondo, Orbe Ricochete = esfera/gema, Lança de Geada = lança; velocidade = poção azul, recarga = ampulheta ou pergaminho, fúria = poção vermelha. Sem custo de performance perceptível (um modelo por arma, reaproveitado).
- Porquê: pedido do usuário ("as armas e melhorias deveriam ter assets que representassem a arma melhor"; "o personagem deveria segurar a arma que ele pegou, pesquise assets para as armas").

### D-121 · Ícones das habilidades na barra
- Status: Aceita
- Data: 2026-12-15
- Área: ui
- Decisão: Cada espaço da barra de habilidades (Q, W, E, R, D, F) ganha um ícone que representa a habilidade, além da tecla e do nome: Deslize (rastro d'água em arco), Correnteza (onda com setas de velocidade), Escudo da Maré (bolha/escudo d'água), Hora da Cheia (lua cheia sobre ondas), Flash (raio/salto curto), Curar (gota com cruz). Ícones originais, desenhados por código ou em SVG próprio do projeto (sem baixar nada), na paleta do estilo B, legíveis em 64 px, com o escurecimento da recarga por cima do ícone. As armaduras da D-116 trazem seus próprios ícones pelo mesmo sistema (ícone por id de habilidade, em dados).
- Porquê: pedido do usuário (comentário na barra de habilidades: "adicione representação das habilidades").

### D-122 · Tela de carregamento, menu inicial com cena ao fundo e botão de sair
- Status: Aceita
- Data: 2026-12-15
- Área: ui
- Decisão: (1) Tela de carregamento entre o menu e a partida (e ao jogar de novo), no estilo B, com barra de progresso real da geração do mundo e dos recursos (sem travar a janela: a geração roda em etapas ou em thread) e uma dica curta do jogo. (2) O menu inicial ganha fundo vivo: uma cena 3D do mundo aberto ao luar (ruínas, natureza, vaga-lumes, a heroína parada ou caminhando devagar, câmera lenta em órbita), leve e dentro do orçamento de performance, com o título e os botões por cima. (3) Botão "Sair" no menu que fecha o jogo (com confirmação curta), e o mesmo "Sair do jogo" na pausa (D-102).
- Porquê: pedido do usuário ("adicione uma tela de carregamento e melhore a interface inicial do jogo, trazendo algum fundo que remeta ao jogo ou alguma gravação... um botão para fechar o jogo").

### D-123 · Travamentos e artefatos no mundo aberto
- Status: Aceita
- Data: 2026-12-15
- Área: render
- Decisão: Investigar e corrigir os travamentos momentâneos e os artefatos de imagem relatados no mundo aberto (provável origem na geração/ativação de blocos, na janela da névoa que acompanha a heroína ou no chão misturado). Reproduzir com medição quadro a quadro no jogo real (incluindo a primeira vez em cada bloco e a troca da janela da névoa), escrever testes que falhem e corrigir: nenhum quadro acima do orçamento ao andar pelo mundo e sem artefatos visíveis (emendas, piscadas, faixas).
- Porquê: relato do usuário ("o jogo está travando em alguns momentos, a imagem apresenta alguns artefatos, creio que possa ser alguma coisa relacionada à geração do mapa").
- Causas medidas (2026-12-15, sondas `game/harness/tools/walk_probe.tscn` e `spawn_bench.tscn`): (1) **travada**: a busca de pontos de surgimento dos inimigos rodava um A* no mundo todo por candidato; perto de rios e bordas levava até ~500 ms no início de fase e ~130 ms por surgimento do Survivor (andar, combate, troca de blocos e névoa ficaram com p99 < 9 ms). (2) **modelos "voando"**: os MultiMesh dos blocos tinham interpolação de física ligada; a reordenação do buffer a cada troca de blocos (só andando) desenhava rochas e ruínas por um passo de física em lugares errados. (3) **chão em degraus**: máscaras one-hot de 1 amostra/m ampliadas e afiadas no shader.
- Correções: (1) `SpawnReach` (`game/src/core/spawn_reach.gd`): campo de alcance limitado calculado uma vez por busca (Dijkstra nos nós do TerrainMap, conservador, passagem por `can_step` para o relevo da D-117); busca de fase ≤ ~5 ms, Survivor ≤ ~2 ms; KitingMode expõe `find_spawn_points` e `find_survivor_spawn`. (2) Interpolação física desligada nas MultiMeshInstance3D estáticas de Arena3D e Decoracao3D. (3) Suavização das máscaras do chão fica com a D-117 (thread do relevo). Testes: `tests/kiting/test_travadas_d123.gd` e `test_artefato_blocos_d123.gd`.

### D-124 · Playlist de músicas eletrônica com erudito
- Status: Aceita (downloads das músicas aprovados antecipadamente pelo usuário em 2026-12-15)
- Data: 2026-12-15
- Área: som
- Decisão: Refina a D-080. Durante o jogo toca uma playlist de faixas no estilo eletrônica misturada com música erudita (ex.: releituras eletrônicas de peças clássicas em domínio público), em sequência embaralhada sem repetir a anterior, com transição suave entre faixas e volume nas Opções. Só faixas com licença livre (preferência CC0; CC-BY aceito com atribuição; sem NC/ND; CC-BY-SA só se não impuser nada ao jogo além da atribuição), com origem, autor, link e licença em `game/assets/musica/CREDITOS.md`. Cada faixa tem BPM e início do compasso em dados; o grid de ataques dos inimigos (D-080) passa a seguir a batida da faixa que está tocando, mantendo os tiros no tempo. Se faltar faixa livre que sirva, completa-se com faixas geradas pelo nosso sintetizador no mesmo estilo (cordas/piano sobre batida eletrônica). Tamanho total contido (OGG), dentro do orçamento do jogo.
- Porquê: pedido do usuário ("criar um conjunto de músicas, uma playlist para ficar tocando durante o jogo... estilo eletrônica misturada com o estilo erudito"; "já pode deixar aprovadas as músicas que vão ser baixadas").

### D-125 · Estilo A (clareira low-poly) e ciclo de dia e noite só na iluminação
- Status: Aceita (ritmo do ciclo proposto pelo gerente, aguardando confirmação do usuário)
- Data: 2026-12-15
- Área: arte
- Decisão: Substitui a D-104 como estilo do jogo. O visual passa a ser o estilo A "Clareira low-poly" o tempo todo (referência docs/img/estilo/estilo_A_clareira.png): personagens Quaternius mantidos; chão de grama com trilhas de terra; obstáculos de pedras grandes, troncos e tocos com musgo do Ultimate Nature/Kenney, com a mesma colisão; paleta de verdes, terra e cinza claro; azul e vermelho só para os times. O estilo B (ruínas bioluminescentes) sai: nada de laje escura, runas ciano ou recolorir modelos para o luar. O mapa tem um ciclo de dia e noite que muda apenas a iluminação, conforme o tempo de partida: cor, energia e ângulo do sol, luar à noite, céu, luz ambiente, cor/densidade da névoa e uma luz quente acompanhando a heroína à noite (é iluminação); nada de recolorir a natureza, flores ou runas brilhantes, vaga-lumes ou qualquer elemento do estilo B. Mesmos assets e materiais o tempo todo, com transições graduais sem estalos. Ritmo proposto: a partida começa de manhã, passa por um entardecer dourado no meio e chega à noite; ciclo de 4 min que repete em partidas mais longas (dia ≈2 min, entardecer ≈30 s, noite ≈1 min, amanhecer ≈30 s); ritmo e horário inicial em dados. As cores de times, alcance e dano e o raio de visão não mudam em nenhum horário, com teste nos dois extremos. Dentro do orçamento de performance.
- Porquê: pedido do usuário ("o estilo A é o melhor"; "o mapa deve ter dia e noite que vai sendo alterado dependendo do tempo do jogo"; "só a iluminação muda, não o estilo").

### D-126 · Projétil sai da ponta da arma e é diferente para cada arma
- Status: Aceita
- Data: 2026-12-15
- Área: kit
- Decisão: Refina a D-093/D-116/D-118/D-120. O ataque básico da heroína sai da ponta da arma que ela segura (ponto "boca" definido por arma em dados, seguindo a mão e a animação de ataque), não do centro do corpo; o alvo e o tempo de ataque não mudam. Cada arma tem projétil, rastro, impacto e som próprios: Jato d'Água = jato/gota d'água; Arco Longo = flecha; Besta Rápida = virote curto e rápido; Canhão da Maré = bola pesada com respingo em área; Disco Bumerangue = disco girando; Orbe Ricochete = esfera violeta que salta; Lança de Geada = lasca de gelo com rastro frio. Os sons partem da chama suave da D-118 como base, com uma camada própria por arma, continuam no tempo da música e abaixo dos sons dos inimigos (regra dos 3 dB). Legibilidade: os projéteis da heroína continuam com a cor do time dela e distintos dos inimigos. Pool por tipo, sem custo por quadro (D-002). As armas novas da D-116 entram já nesse sistema.
- Porquê: pedido do usuário ("os projéteis não saem da arma e são o mesmo para todos os tipos de arma").

### D-127 · Menos itens no mapa e arma no chão com o mesmo modelo da mão
- Status: Aceita
- Data: 2026-12-15
- Área: kiting
- Decisão: Refina a D-093/D-116/D-120. (1) Menos itens: no mapa ficam no máximo metade dos itens de antes ao mesmo tempo, e o reaparecimento passa de 30 s para 60 s (valores em dados). (2) A arma no chão usa exatamente o mesmo modelo 3D que a heroína segura na mão (D-120), em vez de uma forma genérica, para ela reconhecer o que vai pegar. (3) Leitura do gerente que concilia com a D-116: as armas continuam podendo cair no mapa, mas só as já liberadas pelas missões; a tela de montagem escolhe as 2 armas iniciais e pegar uma arma no mapa troca a arma da mão. Corrigível pelo usuário.
- Porquê: pedido do usuário ("diminua a frequência dos drops de armas e melhorias. O asset utilizado como arma deve ser a arma que o personagem usa").

### D-128 · Teste visual no jogo ao fim de cada funcionalidade
- Status: Aceita
- Data: 2026-12-15
- Área: processo
- Decisão: Além dos testes automáticos, toda funcionalidade só é dada como pronta depois de abrir o jogo e testá-la visualmente, jogando de verdade (no desktop oculto, com capturas de tela): conferir artefatos, legibilidade, posição de itens e armas, iluminação e o comportamento pedido. As capturas acompanham o aviso de entrega.
- Porquê: pedido do usuário ("depois de finalizar cada funcionalidade, abra o jogo e teste visualmente").

### D-129 · Pedaços do mapa sem travada ao andar
- Status: Aceita
- Data: 2026-12-15
- Área: render
- Decisão: Refina a D-115/D-122/D-123. A travada relatada vem da ativação de blocos novos do mapa enquanto a heroína anda. Os blocos (chão, obstáculos, decoração, instâncias) passam a ser montados por inteiro na tela de carregamento; ao andar, ativar ou desativar um bloco só troca visibilidade/lista ativa, sem criar nós, sem enviar buffers grandes e sem compilar materiais (pré-aquecidos no carregamento). Nenhum quadro acima do orçamento ao cruzar blocos em qualquer direção, medido no jogo real, e no máximo uma pequena fração de trabalho por quadro se algo precisar ser espalhado.
- Porquê: relato do usuário ("o problema do travamento é o carregamento de novas partes do mapa").

### D-130 · Cajado na mão e animação de esticar o cajado ao disparar
- Status: Aceita
- Data: 2026-12-16
- Área: arte
- Decisão: Corrige a D-120/D-126. A arma fica visivelmente na mão da heroína em todas as poses (parada, andando, correndo, atacando), sem parecer presa às costas: empunhadura ajustada por arma em dados (posição/rotação na mão) e conferida em capturas de várias poses. O ataque básico com o cajado (e com as armas de arremesso/mão) ganha uma animação de esticar o braço e apontar o cajado para o alvo; o projétil sai da ponta do cajado no quadro em que ele está esticado (marcador "hit" do clipe), com uma pequena recuperação depois. Usar clipe da biblioteca de animações já baixada (Quaternius) se houver um adequado; senão, sobreposição procedural no braço. Sem atraso no comando além do já previsto no ataque (D-031/D-072).
- Porquê: pedido do usuário ("o cajado do personagem está ficando nas costas, mas deveria ficar na mão e ao disparar deveria haver a animação de esticar o cajado e lançar o projétil").

### D-131 · Sem linha de trajeto dos projéteis inimigos; alcance da heroína só com A
- Status: Aceita
- Data: 2026-12-16
- Área: ui
- Decisão: (1) Os projéteis dos inimigos deixam de mostrar a linha/faixa de trajeto (aviso do caminho) no chão; o projétil em si, o rastro dele e o aviso de disparo no atirador continuam. Leitura do gerente: a marca de onde a gosma vai cair (área, não trajeto) continua, por ser área de impacto. (2) O círculo de alcance máximo da heroína fica escondido o tempo todo e só aparece enquanto o jogador segura A (attack-move armado), sumindo ao soltar ou ao confirmar o clique.
- Porquê: pedido do usuário ("não precisa mostrar o trajeto dos projéteis dos inimigos. Para o personagem não mostrar o range máximo, somente quando ele pressionar o A").

### D-132 · Rastro da corrida com partículas discretas que se esvanecem
- Status: Aceita
- Data: 2026-12-16
- Área: arte
- Decisão: O rastro de "nuvens" da corrida da heroína sai. No lugar, poucas partículas pequenas e discretas (poeira/faíscas finas no tom do chão) que nascem nos passos e se esvanecem em fração de segundo (fade de opacidade e tamanho), sem formas de nuvem arredondadas. Performático: um único sistema de partículas por heroína (GPU ou CPU com pool), quantidade e tempo de vida limitados em dados, sem criar nós por passo e sem custo por quadro além do sistema.
- Porquê: pedido do usuário ("a animação da corrida está deixando um rastro de nuvens, creio que é muito infantilizado, preciso que sejam partículas que se esvanecem, mas que seja de forma performática").

### D-133 · Itens e aprimoramentos caem dos inimigos destruídos
- Status: Aceita
- Data: 2026-12-16
- Área: kiting
- Decisão: Substitui o surgimento espalhado pelo mapa (D-093/D-115) e o reaparecimento por tempo (D-127). Armas e aprimoramentos passam a cair no lugar onde um inimigo é destruído, com chance por inimigo em dados (baixa, mantendo a frequência reduzida pedida na D-127), no máximo N itens no chão ao mesmo tempo (D-127, ≤ 6) e sumindo sozinhos depois de um tempo (ex.: 20 s, piscando antes). Armas só caem se já estiverem liberadas (D-127/D-116) e usam o mesmo modelo da mão (D-127). Nada surge sozinho pelo mapa. Um pequeno impulso visual ao cair (sem atrapalhar a leitura) e o item sempre fica num ponto andável e alcançável.
- Porquê: pedido do usuário ("os itens e aprimoramentos devem ser dropados ao destruir os inimigos").

### D-134 · Chefe no final de cada fase
- Status: Aceita
- Data: 2026-12-16
- Área: kiting
- Decisão: Em Misto, Range e Melee, depois que a fase é limpa, entra um chefe; a fase só termina quando ele é derrotado. O chefe é uma versão maior do tipo principal da fase (escala maior, marca visual própria e barra de vida grande no topo da tela com o nome), com mais vida (≈5× a do tipo base) e mais velocidade (≈1,25× de movimento e ataque um pouco mais rápido), números por elo em dados. Ele surge fora da visão como os outros inimigos e vem até a heroína, com aviso na tela ("Chefe!"). Leitura do gerente para o Survivor (sem fases): um chefe a cada 2 minutos. Levar acerto do chefe segue as regras da fase (reinicia a fase, D-105). Os testes de balanceamento por robôs continuam valendo, com reajuste dos dados se preciso, e sempre há rota de fuga (D-055).
- Porquê: pedido do usuário ("no final de cada fase, deve existir um chefe com mais vida e mais velocidade").

### D-135 · Segundo herói com habilidades que se fundem ao colidir
- Status: Aceita (núcleo confirmado pelo usuário; detalhes são proposta e entram na fila depois da D-134 e do relevo)
- Data: 2026-12-17
- Área: kit
- Decisão: Entra um segundo herói, de elemento diferente da heroína de água (proposta: planta), com habilidades que complementam as dela. Quando um projétil ou área de um herói colide no mapa com um projétil ou área do outro, os dois se fundem ali numa habilidade nova e mais forte, que nasce no ponto do cruzamento (ex.: jato d'água + semente = trepadeira que prende inimigos em linha; Correnteza + raízes = enxurrada que empurra; canhão de maré + espinhos = tempestade de espinhos em área). Vira desafio de mira e tempo: cruzar os tiros no ponto certo, ou deixar uma área no chão para o outro cruzar depois. Os dois heróis precisam sobreviver às fases. Propostas ainda a confirmar com o usuário: papéis complementares (um controla, outro causa dano); reanimar o parceiro caído ficando perto dele alguns segundos; com um jogador só, o segundo herói é controlado pelo jogo ou alternado por tecla; arte/nome originais.
- Porquê: pedido do usuário ("ter outro herói que combina as habilidades entre si para gerar uma nova mais forte... as habilidades devem se complementar e os dois devem sobreviver as fases"; "seria quando as duas colidem"; "sim").

### D-136 · Dificuldade por nível (Fácil, Médio, Difícil, Expert) no lugar dos elos
- Status: Aceita
- Data: 2026-12-17
- Área: kiting
- Decisão: Substitui o sistema de elos (D-036 e seguintes) em todo o jogo. O jogador escolhe a dificuldade entre 4 níveis: Fácil, Médio, Difícil e Expert. Somem os nomes de elo (ferro a desafiante), a pontuação/ranking de elo e a progressão por elo no menu, no resultado e no histórico. Leitura do gerente para os números: cada nível usa os parâmetros de um elo atual (Fácil = bronze, Médio = ouro, Difícil = diamante, Expert = desafiante), já balanceados, e os testes de balanceamento por robôs passam a checar os 4 níveis (robô típico vence o próprio nível na faixa, nível acima mais difícil, robô perfeito vence o Expert). Saves antigos continuam abrindo (histórico antigo mostrado com o nível equivalente). Implementado depois do chefe (D-134), que ainda usa os dados por elo.
- Porquê: pedido do usuário ("remova essa questão dos elos, não deve ser por elo, deve ser por dificuldade: Fácil, Médio, Difícil e Expert").

### D-137 · HUD mais moderno e limpo, na estética do estilo A
- Status: Aceita
- Data: 2026-12-17
- Área: ui
- Decisão: Redesenho do HUD da partida: menos texto e menos caixas, informação agrupada nos cantos, barra de habilidades mais compacta com os ícones (D-121) em destaque e recarga em anel/varredura, vida e status da heroína junto da barra, topo só com o essencial (fase/tempo/dificuldade) e a barra do chefe (D-134) integrada. Visual da clareira low-poly do estilo A: cantos arredondados suaves, painéis translúcidos em tons de verde/terra/creme da paleta, tipografia limpa e legível, sem bordas neon; dicas de controles fora da tela principal (somem depois do início ou ficam no menu de pausa). Legível de dia e de noite (D-125) e em 1280×720 e 1920×1080. Implementado depois do chefe (D-134) e da troca de elos por dificuldade (D-136), que mexem no HUD.
- Porquê: pedido do usuário ("o HUD deve ser mais moderno e mais limpo... deve ter a ver com a estética do jogo").
- Complemento (2026-12-18): os ícones das habilidades no HUD ficam em tons de verde, combinando com a heroína (pedido do usuário sobre a prévia).
- Aprovação (2026-12-18): o usuário aprovou a prévia com os ícones verdes (branch `d137/hud-previa`, commit `fbe5776`); a decisão segue Aceita e vai para testes e implementação. Paleta aprovada (em dados, `game/data/hud_tema.tres`): musgo #1b2419 a 70%, slot #243020, creme #f2ead3, creme suave #c9bf9f, terra #a8875c, folha #9fd36b, sombra #11141c, rampa dos ícones #4f7f2e/#7aad42/#b4dc74/#eef8d8, anel de "pronto" creme. Contrato: `game/tests/CONTRATO_hud_d137.md`.

### D-138 · Formações de inimigos por leva
- Status: Aceita
- Data: 2026-12-17
- Área: kiting
- Decisão: Cada leva de inimigos entra com uma formação, escolhida por regras de disposição em dados (`game/data/formacoes.tres`), em vez de surgir espalhada. Formações iniciais (leitura do gerente): **cerco** (anel que se fecha em volta da heroína, deixando uma brecha para fugir), **barreira** (melee em linha na frente, ranged atrás protegidos por eles), **cunha** (ponta melee avançando, flancos ranged), **pinça** (dois grupos vindo por lados opostos) e **escolta** (inimigos em volta do chefe da D-134). Os melee mantêm a posição na formação até a heroína entrar no alcance de engajamento e então avançam; os ranged ficam atrás da linha melee e reposicionam quando ela se desfaz. A formação de cada leva vem do submodo e da fase (Range e Melee só usam formações compatíveis), progredindo das simples para as combinadas ao longo das fases; Survivor sorteia entre as formações. Nada de formação sem saída: sempre há uma brecha alcançável e o balanceamento por robôs (D-136) continua passando. Implementado depois da D-136, que mexe no mesmo balanceamento.
- Porquê: pedido do usuário ("os inimigos devem possuir estratégias de agrupamento, por exemplo formar um círculo para fechar o personagem; os melee fazem uma barreira e os ranged ficam atrás; cada leva de inimigos tenha uma formação").
- Complemento (2026-12-17): cada formação tem animação e movimentação próprias, com aviso visual antes de cada ação forte (leitura do gerente): **cerco** anda em passo lento sincronizado e fecha o anel aos poucos; **barreira** os melee erguem a guarda e avançam juntos em passos curtos, os ranged carregam e disparam em salva; **cunha** a ponta fica carregando (pose agachada com brilho crescente) e depois dispara numa investida muito rápida em linha reta; **pinça** os dois grupos correm em arco pelos flancos e se encontram; **escolta** os ranged em volta do chefe canalizam um poder de área grande (círculo marcado no chão que cresce e explode). As velocidades e tempos de carga ficam em dados por formação e por nível de dificuldade. Pedido do usuário: "as animações e movimentação devem ser diferentes em cada formação... os inimigos ficam carregando e depois de um tempo correm muito rápido, outros geram um poder com uma área maior".

### D-139 · VSync mailbox e limite de quadros por padrão
- Status: Aceita
- Data: 2026-12-17
- Área: render
- Decisão: Refina a D-002/D-063 e a D-123. O jogo passa a abrir com a sincronia vertical ligada no modo mailbox (sem rasgos na imagem, latência quase igual à de sem VSync) e com limite de quadros (o dobro da taxa do monitor, mínimo 120), para a placa de vídeo não ficar em 100% desenhando quadros que não aparecem. Nova opção nas Opções gráficas, ligada por padrão, para voltar ao modo antigo (sem VSync e sem limite). O harness continua medindo sem VSync quando recebe --disable-vsync (perf.ps1).
- Porquê: medição da D-123: sem VSync e sem limite, o jogo deixava a GPU em 99% (166 W) num monitor de 60 Hz, com rasgos ao mover a câmera e engasgos quando qualquer outra coisa usava a GPU. Usuário aprovou ("A resposta é sim") a proposta de VSync mailbox como padrão, com limite de quadros e opção no menu.

### D-140 · Um agente por funcionalidade, cada um no seu branch; o gerente decide o merge
- Status: Aceita
- Data: 2026-12-18
- Área: processo
- Decisão: Cada funcionalidade tem o seu próprio agente (testes e implementação continuam separados pela D-018), trabalhando num branch próprio da funcionalidade. Ao terminar, o agente entrega o branch ao gerente, que decide o que juntar no `main` e quando. Substitui o "uma frente por vez" combinado em 2026-12-18 para a implementação; continuam valendo: pular a verificação independente (rl-verificador) em mudanças pequenas e fechar o jogo depois do teste visual. Testes pesados de GPU, capturas e medições de perf/balanceamento rodam em série para não disputar a placa de vídeo.
- Porquê: pedido do usuário ("separe um agente para cada funcionalidade, cada agente cria uma branch para a funcionalidade e repassa para o gerente quando finalizar; o gerente vai decidir o que mergiar ou não").

### D-141 · Inimigos afetados pela luz: ocultação total ou parcial fora da área iluminada
- Status: Aceita
- Data: 2026-12-18
- Área: visual / kiting
- Decisão: A visibilidade dos inimigos depende da luz onde eles estão. Dentro da área iluminada (luz da heroína, luzes dos efeitos da D-144, sol de dia) aparecem normalmente; na penumbra ficam parcialmente ocultos (silhueta escurecida, detalhes e barra de vida esmaecidos); fora da luz ficam totalmente ocultos ou só com um contorno mínimo. A transição é suave conforme a distância/intensidade da luz e calculada sem custo por pixel extra relevante (amostragem por inimigo, sem alocação por quadro). Projéteis e avisos de ataque forte (telegraphs) continuam legíveis para não punir de forma injusta (leitura do gerente). Integra-se com o fog of war e o ciclo de dia e noite (D-125): de noite a ocultação pesa mais.
- Porquê: pedido do usuário ("um inimigo que está fora da área iluminada não deveria ser visto claramente, deveria existir uma ocultação total ou parcial, dependendo da posição").

### D-142 · Partículas na GPU nos efeitos
- Status: Aceita
- Data: 2026-12-18
- Área: visual
- Decisão: Efeitos com GPUParticles3D no estilo A: respingos, gotas e névoa nas habilidades de água da heroína; poeira nos passos e nos impactos. Pré-aquecidos e reaproveitados (sem instanciar na partida), dentro do orçamento de perf (D-002), com fallback simples quando os gráficos estiverem no mínimo.
- Porquê: pedido do usuário (aprovou o item 1 da lista de técnicas visuais).

### D-143 · Feedback de impacto: flash, tremor e hit-stop
- Status: Aceita
- Data: 2026-12-18
- Área: visual / sensação
- Decisão: Ao acertar um inimigo: flash branco curto no inimigo atingido, tremor de câmera curto e leve e uma pausa de 2 a 3 quadros (hit-stop). O hit-stop é só visual/de apresentação e não altera a simulação nem o balanceamento por robôs (leitura do gerente); o tremor respeita uma opção para desligar. Valores em dados.
- Porquê: pedido do usuário (aprovou o item 6).
- Emenda (2026-12-18, D-148): o tremor de câmera não acontece mais ao acertar; passa a acontecer só quando a heroína recebe dano, junto com uma vinheta vermelha nas bordas. Flash e hit-stop ao acertar seguem como acima.

### D-144 · Luz dinâmica nos efeitos
- Status: Aceita
- Data: 2026-12-18
- Área: visual
- Decisão: Pontos de luz que acendem e apagam junto com as habilidades e projéteis (cor do efeito, curta duração, pool fixo com limite de luzes simultâneas), e que entram no cálculo de visibilidade da D-141 (um projétil ou habilidade revela inimigos próximos).
- Porquê: pedido do usuário (aprovou o item 7, ligado ao pedido de sombras).

### D-145 · Menu principal mais moderno, na estética do jogo
- Status: Aceita (prévia aprovada pelo usuário em 2026-12-18)
- Data: 2026-12-18
- Área: ui
- Decisão: Redesenho do menu principal na mesma linguagem visual do HUD da D-137 (painéis translúcidos verde-musgo, texto creme, contorno terra, cantos suaves, ícones verdes da heroína, sem neon nem ciano/roxo saturado), sobre o fundo vivo da clareira (D-122) com a heroína em destaque. Hierarquia mais limpa: título com identidade do jogo, escolhas de submodo, duração e dificuldade (D-136) como seletores compactos, "Jogar" em destaque e os botões secundários (Histórico, Controles, Opções, Sair) discretos. Legível em 1280×720 e 1920×1080 e navegável por teclado como hoje. Prévia visual para o usuário aprovar antes de implementar.
- Porquê: pedido do usuário ("o menu do jogo seja mais moderno e combine com o conteúdo do jogo").
- Complemento (2026-12-18): o usuário aprovou a prévia (branch `d145/menu-previa`, commit 033d8ec, cena `game/harness/scenes/d145_menu_previa.tscn`): coluna à esquerda de ~640 px sobre a clareira, título "REFLEX LANE" creme, painel de escolhas musgo a 70% com seletores segmentados (submodo, duração, dificuldade), "Jogar" verde-folha em destaque, Histórico/Controles/Opções/Sair discretos numa linha abaixo e a heroína livre no lado direito. Paleta: musgo #1b2419 (70%), slot #243020, creme #f2ead3, creme suave #c9bf9f, terra #a8875c, folha #9fd36b, sombra #11141c (a mesma do HUD da D-137). Sem seletor de modo (só o Kiting, D-114). Leitura do gerente: os tamanhos mínimos de legibilidade já travados (botão ≥ 36 px e fonte ≥ 12 px na tela em 1280×720) valem para o menu novo. Contrato: `game/tests/CONTRATO_menu_d145.md`.

### D-146 · Detalhes de comportamento das formações (D-138) decididos na implementação
- Status: Proposta
- Data: 2026-12-18
- Área: kiting
- Decisão: Leituras do implementador da D-138, em dados (`game/data/formacoes.tres`): (1) a formação se arma em volta de um centro que segue a heroína no passo da formação (ela foge dele; andar para ele a aproxima dos inimigos); (2) quem segura a formação engaja ao entrar no `engage_range` ou depois de `hold_max_seconds` (3 s); atirador fora da salva engaja ao entrar no próprio alcance; (3) os atiradores de uma formação abrem fogo um de cada vez (`ranged_stagger_s` = 3 s); (4) a fila de trás da barreira só dispara em salvas enquanto a linha melee existir; (5) atirador que sai de barreira ou cunha primeiro se abre para o flanco dela (`ranged_spread_deg` 70°, até 2 s); (6) atirador segurando a formação não chega mais perto que o próprio alcance; (7) a cunha espera parada enquanto a ponta carrega e investe; (8) a escolta do chefe tem 1 guarda, entra no passo seguinte ao chefe e só canaliza a primeira área depois de `aoe_warmup_s` (1 s); guarda melee volta ao lugar se ela se afastar 2× o `engage_range`.
- Porquê: fazer as formações jogáveis pelo robô de balanceamento e cumprir os testes travados (D-123 conta inimigos comuns no quadro da morte do último comum; D-134 espera o acerto do chefe antes do da escolta).
- Complemento (2026-12-18, decisão do gerente, caminho b): a formação engaja como um bloco. Quando o primeiro membro engaja (ou a ponta da cunha começa a carga), todos os membros ainda em formação engajam juntos, em cerco, pinça, cunha, barreira e escolta, respeitando o aviso de cada formação: a ponta da cunha agacha e brilha antes da investida, a fila de trás da barreira continua disparando em salvas enquanto a linha melee existir e os guardas atiradores da escolta canalizam a área no ritmo deles. O cerco não gira atrás do próprio centro (o anel mantém a direção).

### D-147 · Fácil reajustável por submodo e orçamento de tempo do balanceamento com formações
- Status: Proposta
- Data: 2026-12-18
- Área: balanceamento / testes
- Decisão: (1) Os números do nível Fácil da D-136 (nível e multiplicadores de Range/Melee) podem ser reajustados por submodo (Misto, Range, Melee) para recolocar o Fácil na faixa de 40–80% de vitórias do robô típico com as formações da D-138. Saem da fixture dourada; os testes passam a exigir a ordem dos níveis (o Fácil nunca mais difícil que o Médio em vida e dano da heroína, alcance dela, vida, dano e intervalo de ataque do inimigo e números do chefe; estritamente mais fácil em vida da heroína e dano do inimigo), inimigo mais lento que a heroína e cada número entre 0,5× e 2× o do Médio no mesmo submodo. O Médio, o Difícil e o Expert continuam travados como estão (o Melee Difícil/Expert segue com a emenda da D-136). (2) O orçamento de tempo das suítes de balanceamento sobe de 2,5 s para 3,0 s por partida em média, e o teto de partida única de 2,0 s para 2,4 s; os tetos por arquivo/suíte não mudam.
- Porquê: com as formações (D-138) Médio, Difícil e Expert fecharam a faixa, mas o Fácil não fecha só com dados de formação (Misto 30%, Range 100%, Melee 88%) e os testes da D-136 travavam os números dele; as partidas com formações ficaram em média 2,55–2,68 s, acima do orçamento de 2,5 s. Decisão do gerente.
- Ampliação (gerente, 2026-12-18): os números da D-136 podem ser reajustados em **todos** os níveis (Fácil, Médio, Difícil, Expert) e submodos (Misto, Range, Melee), desde que a ordem se mantenha: Fácil < Médio < Difícil < Expert em dificuldade. Porquê: com as formações, o Melee ficou fácil demais em todos os níveis (robô vence 88–100%), o Misto Médio difícil (30%) e o Range Difícil difícil (13%). Os testes deixam de travar valores exatos (a fixture `niveis_d136.gd` vira referência) e exigem, entre níveis consecutivos e por submodo: vida e dano da heroína (e alcance dela) não sobem; vida, dano e velocidade dos inimigos não descem; recargas e preparos dos inimigos não sobem; chefe idem (vida e velocidade não descem, preparo não sobe); estritamente mais difícil em pelo menos um número central; inimigo mais lento que a heroína; marcadores visíveis fora do Expert; cada número > 0 e entre 0,5× e 2× o valor de hoje do mesmo nível e submodo. Ficam as travas estruturais (ids, `source_elo`, campos, Misto = nível puro) e as faixas de 40–80% e monotonia das suítes de balanceamento. Quatro pontos dos dados de hoje já saem da ordem e ficam como exceções conhecidas até o reajuste (Range: recarga do atirador Médio > Fácil, recargas da gosma e do atordoador Expert > Difícil; Melee: preparo Difícil > Médio). Contrato: `game/tests/CONTRATO_dificuldade_d136.md`, "Emenda D-147, todos os níveis".
- Nota (testador, 2026-12-18): isolamento entre partidas. `tests/balanceamento/test_isolamento_partidas_d147.gd` (contrato `game/tests/CONTRATO_isolamento_partidas_d147.md`) joga Misto Difícil, Melee Médio e Range Expert primeiro no processo, depois 5 partidas diferentes (outros níveis, submodos, sementes, robô perfeito com chefes, Survivor) e de novo, e exige resumo idêntico (vitória, fase, reinícios, golpes, segundos, passos, abates, mundo, vida e posição finais); também com outra semente do RNG global e em outra função de teste, e confere que MusicDirector, LightField e o cache do WorldGenerator começam limpos. Hoje fica verde (sem vazamento, também numa sondagem de 56 partidas): a mudança vista no Misto Difícil e no Range Expert veio dos dados desses níveis mexidos no mesmo commit (`ranged_stagger_s` em `submode_tuning`), não da ordem das partidas. Fica como guarda.


### D-148 · Tremor e vinheta vermelha ao receber dano (emenda a D-143)
- Status: Aceita
- Data: 2026-12-18
- Área: feedback
- Decisão: Emenda a D-143. O tremor de câmera deixa de acontecer quando a heroína ataca ou acerta um inimigo (nem ataque básico, nem habilidade, nem projétil dela) e passa a acontecer só quando ela **recebe dano** (golpe de inimigo corpo a corpo, projétil, chefe, gosma), curto; a intensidade cresce com o dano recebido (fração da vida máxima) até um teto, e golpes seguidos não somam além do teto. Junto com o tremor, uma vinheta vermelha nas bordas da tela aparece e some rápido (fração de segundo), mais forte com dano maior (também com teto); o centro da tela fica transparente e ela fica por baixo do HUD (não tapa barra de habilidades, vida nem barra do chefe) e não bloqueia cliques. Golpe bloqueado (escudo, invulnerabilidade) ou de dano zero não dispara nada. O flash branco no inimigo atingido e o hit-stop de 2 a 3 quadros da D-143 continuam como estão, ao acertar (o hit-stop continua acontecendo quando a heroína acerta). A opção "Tremor de câmera" desliga só o tremor; a vinheta continua, por ser informação de dano. Tudo só de apresentação (não muda a simulação nem o balanceamento por robôs), sem alocação por golpe nem por quadro (D-002), valores em dados (`data/impacto.tres`).
- Porquê: pedido do usuário em 2026-12-18 ("Quando ataco minha tela treme, mas deveria acontecer isso (tremer e ficar vermelho ao redor da tela, quando recebo dano)").

### D-149 · Chão realista com a textura Coast Sand Rocks 02 e claridade de dia corrigida
- Status: Aceita
- Data: 2026-12-18
- Área: arte
- Decisão: Refina a D-117 (cor do chão) e a D-125 (estilo A, dia e noite). O chão andável do mundo aberto do Kiting (plano, rampas e encostas do relevo) passa a usar a textura fotográfica **Coast Sand Rocks 02** do Poly Haven (CC0, Rob Tuytel; grama com rocha e musgo vista de cima, cobre 15 m × 15 m), com mapas de cor, normal (OpenGL) e rugosidade (AO opcional) copiados de `art/vendor/polyhaven/coast_sand_rocks_02/` para `game/assets/texturas/chao/`, importados com mipmaps e compressão de GPU, com crédito e licença junto. A textura fica na escala do mundo (≈15 m por repetição), com a repetição quebrada (rotação/variação por célula ou mistura em escala maior) e o albedo escurecido e levemente dessaturado para combinar com o estilo A sem estourar; normal e rugosidade aplicadas; as faces laterais do relevo (penhascos) continuam com a cor de rocha exposta, sem regressão. A claridade geral de dia volta a uma faixa normal (a cena de dia estava lavada), a noite continua escura mas legível, e a performance fica no orçamento (D-002). Parâmetros em dados (`game/data/chao_textura.tres`). Obstáculos ficam com a D-119.
- Porquê: pedido do usuário ("agora está muito claro e o chão ficou com uma textura estranha. Pesquise assets para o chão realista e que combine com a estética do jogo e que seja de graça"); a textura Coast Sand Rocks 02 foi escolhida por ele entre as opções pesquisadas, e o download foi aprovado.
- Diagnóstico (testador, main `60abef3`, tour da D-125, semente 1001, 1280×720, luma Rec. 709 sobre sRGB na área de jogo sem o HUD): manhã 0,471 de média; meio-dia 0,623, com o centro em 0,760 e 40% da área com luma ≥ 0,70; entardecer 0,288; noite 0,231 (disco da heroína 0,484); entrada da noite (hora mais escura) 0,105 (disco 0,320). Albedo do chão andável (`ground_color`): luma média 0,508 (p99 0,652), saturação 0,394, cerca do dobro de grama real; a textura crua tem luma 0,265. O "estranho" vem do ruído de detalhe do shader (`relief_noise_scale` 0,31 e 0,035 por metro sobre a mesma imagem de ruído repetida), que vira manchas suaves que se repetem a cada ≈3,2 m e ≈28,6 m sobre uma cor lisa, sem nenhum detalhe real (desvio local da captura ≈0,007). A claridade soma o albedo claro, o sombreado do relevo embutido no chão (até ×1,3), sol 1,3 e luz ambiente 1,0 ao meio-dia e a exposição 1,25 do ACES (`graficos.tres`).
- Impacto: `game/assets/texturas/chao/`, `game/data/chao_textura.tres`, `src/core/` (material do chão do mundo, `BlendedGround.ground_color`), iluminação de dia (`data/dia_noite.tres`, `data/graficos.tres`). Contrato: `game/tests/CONTRATO_chao_d149.md`.

### D-150 · Métricas de desempenho gravadas pelo jogo no PC do jogador
- Status: Aceita
- Data: 2026-12-18
- Área: performance
- Decisão: Refina a D-002, a D-021 e a D-123. O jogo real (também o `.exe` exportado) grava, no PC de quem joga, um arquivo de métricas por sessão em `user://logs/metricas/AAAA-MM-DD_HH-MM-SS.jsonl` (JSON Lines, como o log da D-021: linhas de tipos diferentes, leitura direta pelo PowerShell). Um coletor (autoload `Metricas`) amostra todo quadro sem alocar nem escrever em disco e, a cada intervalo (1 s), grava uma linha agregada: FPS, tempo de quadro médio/p50/p95/p99/máximo, quadros acima de 33 ms e de 50 ms, divisão do quadro (process, física, render na CPU, GPU), draw calls, primitivas, compilações de pipeline/shader, nós, objetos, órfãos, memória estática e de vídeo, contadores do jogo (blocos do mundo ativados/montados, inimigos surgidos, projéteis disparados, efeitos), os eventos do jogo no intervalo (início/reinício de fase, chefe, formação, habilidade usada, troca da hora do dia, pausa, carregamento, troca de cena) e o contexto (cena, submodo, nível, fase, inimigos, projéteis, partículas, luzes dinâmicas, blocos ativos, hora do dia). Cada engasgo (quadro acima de 2,5× a mediana do último intervalo e acima de 33 ms) ganha uma linha própria com a divisão daquele quadro, os contadores e eventos do quadro e o contexto. A sessão começa com um cabeçalho da máquina (CPU, núcleos, memória, GPU, fabricante, driver, API, renderizador, resolução, modo de janela, taxa do monitor, VSync, limite de FPS, opções gráficas, versão e commit do jogo) e termina com uma linha de fim ao sair. Escrita em lote (a cada 5 s e ao sair), rotação (no máximo 30 arquivos e 100 MB; cada sessão até 8 MB), parâmetros em `game/data/metricas.tres`. Ligado por padrão no jogo com janela; desligado em testes headless e nas medições do harness (`--metricas=off`); opção "Registrar métricas de desempenho" nas Opções para desligar. O custo do coletor é medido por teste (orçamento por quadro, sem alocação por quadro). `scripts/metricas.ps1` acha os arquivos do jogador e resume a última sessão: FPS médio, p99, engasgos por minuto e os piores momentos com o que mais pesou neles (componente do quadro, compilação de shader, blocos do mundo, eventos, draw calls) e o contexto.
- Porquê: pedido do usuário em 2026-12-18 ("o jogo está com aspecto de travamento. Preciso que o jogo salve logs de métrica de fps, cpu, gpu do jogo que está rodando no meu PC"); complemento: os logs servem para achar como melhorar a performance, então cada linha traz o que ajuda a achar a causa. Formato, intervalos, limites e o critério de engasgo são escolha do gerente/testador, ajustáveis em dados.
- Impacto: `game/src/core/metrics_recorder.gd` (autoload `Metricas`), `metrics_params.gd`, `metrics_settings.gd`, `game/data/metricas.tres`, `src/ui/opcoes.gd`, `src/modes/kiting/kiting_mode.gd` (contexto e eventos), `src/core/world_chunks.gd` (contadores), `scripts/metricas.ps1`, `scripts/export.ps1` (commit no build), `perf.ps1`/`shot.ps1`/`scenario.ps1` (`--metricas=off`). Contrato: `game/tests/CONTRATO_metricas_d150.md`.

### D-151 · Terrenos e rochas mesclando texturas fotográficas do Poly Haven (emenda a D-149)
- Status: Aceita
- Data: 2026-12-18
- Área: arte
- Decisão: Emenda a D-149 (e refina a D-117, D-119 e D-129). Duas partes, no mesmo shader/arrays de textura, todas as texturas CC0 do Poly Haven já baixadas em `art/vendor/polyhaven/`, copiadas para `game/assets/` com mipmaps, compressão de GPU, normal como normal map e crédito. **(1) Rochas**: as pedras, penhascos e ruínas do mundo aberto (modelos da D-119: Kenney `rock_*`/`stone_*`/`cliff_*`/`statue_*`/pontes de pedra e Quaternius `Rock_*`/`Rock_Moss_*`) e as faces de rocha do relevo (penhascos do `Chao3D`) deixam o cinza liso e passam a usar **Rock Wall 17** e **Marble Rock 02** nas laterais (Marble Rock como variação de rocha mais clara), **Aerial Rocks 01** e **02** nos topos das pedras e penhascos e **Defense Wall 02** (pedra lavrada) só nas ruínas/estátuas; projeção triplanar em espaço de mundo (sem esticar), com normal e rugosidade, foscas, sem emissão, escurecidas e dessaturadas para casar com o chão. A escolha varia pelo mundo (ruído de grande escala e variação por instância, mistura suave numa mesma pedra), sem uma textura dominar. O musgo dos modelos com musgo continua com o material do estilo A. **(2) Tipos de terreno do chão andável**: o chão mescla a base **Coast Sand Rocks 02** (D-149, continua a maior parte da grama e da clareira) com **Brown Mud 03** (lama: partes baixas, margens, vaus e trilhas úmidas), **Forest Leaves 02** (folhas: perto e dentro de bosques e bordas de floresta), **Rocky Terrain 02** (trilhas e chão gasto) e **Rocky Terrain 03** (perto de afloramentos e penhascos, áreas altas) e **Burned Ground 01** (manchas raras perto das ruínas e na laje), por regras do gerador (tipo, água, altura, distância de bosques, rochas e ruínas) e ruído de grande escala, com transição suave, cada tipo numa fração mínima da área e nenhum dominando. `ground_color` da CPU espelha o shader com todas as camadas, inclusive a rocha dos penhascos (contrato da D-117); a claridade continua na faixa da D-149 (checagem renderizada); repetição quebrada; camadas em `Texture2DArray` (poucos samplers), um material para o chão e um shader para as rochas, sem draw a mais (MultiMesh por modelo da D-119), dentro do orçamento de performance (D-002). Parâmetros em dados (`game/data/terrenos_chao.tres`, `game/data/rochas_textura.tres`).
- Porquê: pedido do usuário em 2026-12-18 ("Utilize essas texturas no mapa para terrenos, o mundo deve mesclar essas texturas"), com a correção "Essas texturas que passei são das rochas" (as cinco primeiras vão nas rochas, não no chão) e o segundo pedido "Os tipos de terrenos são esses" (as cinco texturas de chão). O mapeamento de cada textura e a mistura são proposta do testador, refinável pelo usuário. Os modelos low-poly fora das rochas ficam para outra tarefa.
- Impacto: `game/assets/texturas/chao/` e `game/assets/texturas/rochas/`, `game/data/terrenos_chao.tres`, `game/data/rochas_textura.tres`, `src/core/` (shader do chão `chao_misturado.gdshader` e `BlendedGround.ground_color`/`ground_layer_weights`, shader das rochas `rocha_textura.gdshader` e espelho `RockTexture`, materiais das pedras na montagem dos blocos e no pré-aquecimento). Contrato: `game/tests/CONTRATO_terrenos_d151.md`. Ajuste no teste travado da D-149 (`test_chao_textura_d149::test_chao_do_mundo_usa_a_textura_com_normal_e_rugosidade`): a Coast Sand Rocks 02 pode chegar ao material como camada de um `Texture2DArray`.

### D-154 · Rochas e penhascos realistas com modelos escaneados do Poly Haven
- Status: Aceita
- Data: 2026-12-18
- Área: arte
- Decisão: Refina a D-119 e a D-151 (e a D-117 nas regras de colocação). No mundo aberto do Kiting, os afloramentos (`rocha`), os penhascos da borda (`borda_rocha`), as pedras do canteiro e as pedras decorativas (margens, laje, encostas) deixam de usar os modelos low-poly (Kenney `rock_*`/`stone_*`/`cliff_*` e Quaternius `Rock_*`/`Rock_Moss_*`) e passam a usar só rochas escaneadas do Poly Haven (CC0, já baixadas em `art/vendor/polyhaven/models`: rock_07, rock_09, rock_face_01/02, boulder_01, namaqualand_boulders_01/rocks_01/stones_01, stone_01, rock_moss_set_01/02). Um pipeline em `art/blender/rochas_realistas.py` (assets são código) importa cada modelo (separa as peças dos conjuntos), reduz ao orçamento (pedra 150–500, rocha 400–2.500, penhasco 800–3.000 triângulos), assa o normal map do original no reduzido, centra a base e exporta `game/assets/rochas_realistas/rr_<nome>.glb` + `manifest.json` (origem, autor, licença, triângulos, superfícies, altura e pegada). Material: o shader das rochas da D-151 (`rocha_textura.gdshader`, mesma cor triplanar que os penhascos do relevo e as outras pedras) misturado com o albedo escaneado de cada modelo (peso em dados, maior nas rochas com musgo para o musgo continuar verde), com o normal assado e a oclusão do modelo; fosco, sem emissão, uma superfície por modelo, MultiMesh por modelo e bloco. Variedade, escala e giro pelo mundo; cor e claridade nas faixas da D-151; rochas assentadas no relevo. Continuam as regras da D-119 (pegada fora do andável, cobertura ≥ 85%, chão do relevo, nada tapa a heroína) e os orçamentos (Arena3D ≤ 120.000 triângulos e ≤ 64 draws na tela; rochas escaneadas ≤ 60.000 no Arena3D e ≤ 20.000 na Decoração3D). Ruínas, pontes e vaus ficam com a D-153; vegetação com a D-152.
- Porquê: pedido do usuário em 2026-12-18 ("as pedras do pacote sejam mais realistas, as pontes também, as gramas, todos os assets devem ser mais realistas... Você pode decidir qual asset deve usar, mas analise qual combina com o estilo do jogo atualmente"). A escolha dos modelos, a mistura com o shader da D-151 e os números são do testador, refináveis pelo usuário.
- Impacto: `art/blender/rochas_realistas.py`, `game/assets/rochas_realistas/` (modelos, texturas assadas, manifesto, crédito), `game/data/rochas_realistas.tres` (`src/core/realistic_rocks_params.gd`), `game/data/terreno/semantico/kiting.tres` (`blocker_models` e regras de decoração com pedras, `AssetModule` com a etiqueta `pedra`), `src/core/decoration_builder.gd` (`MODEL_DIRS`), shader das rochas e `RockTexture.scanned_albedo` (D-151). Contrato: `game/tests/CONTRATO_rochas_d154.md`. Testes travados ajustados: `tests/_support/obstaculos.gd` (tipos `rocha`, `borda_rocha` e `canteiro` só com `rr_*`; origem Poly Haven aceita), `tests/visual/test_estilo_a_obstaculos.gd` (`_used_ids` com o pacote `polyhaven`) e `tests/arte/test_rochas_textura_d151.gd` (`STONE_MODEL_RE` com `rr_`).

### D-152 · Vegetação realista no mundo aberto com modelos e texturas do Poly Haven
- Status: Aceita
- Data: 2026-12-18
- Área: arte
- Decisão: Refina a D-084, D-101, D-119 (complemento de 2026-12-18) e D-125, no mesmo rumo fotográfico da D-149/D-151. A vegetação do mundo aberto do Kiting (bosques, borda de floresta, canteiros, árvores, arbustos, grama, plantas, flores de clareira, juncos e tocos) deixa os modelos low-poly lisos da Quaternius e do Kenney e passa a usar vegetação realista gerada a partir dos modelos e texturas CC0 do Poly Haven já baixados em `art/vendor/polyhaven/` (fern_02, shrub_03, shrub_04, shrub_sorrel_01, weed_plant_02, nettle_plant, grass_medium_02, pine_sapling_small, fir_sapling, tree_stump_01/02, dead_tree_trunk_02, pine_roots; cascas bark_brown_02, knotted_pine_bark, moss_wood). O pipeline é código (`art/blender/vegetacao_realista.py`): importa os glTF, reduz para o orçamento do jogo com cartas (quads com alfa recortado e textura assada do original) ou malha reduzida com normal assada, e exporta `game/assets/vegetacao_realista/<id>.glb` com `manifest.json` (origem, autores, licença, técnica, triângulos de origem e finais, superfícies, altura) e créditos. Grama e juncos viram cartas de um atlas assado do grass_medium_02; árvores têm tronco com casca fotográfica e copa de cartas assadas do pine_sapling_small/fir_sapling; arbustos, samambaias e ervas viram aglomerados de cartas; tocos e troncos caídos, malha reduzida com normal assada. Cores naturais que casam com o chão fotográfico (sem verde saturado de desenho), foscas, sem emissão, alfa por recorte (scissor/hash, nunca mistura), cartas com as duas faces e sombra só nas árvores (e tocos, se compensar). O orçamento não sobe: MultiMesh por modelo e os limites travados de draws e triângulos do `Arena3D`/`Decoracao3D` (D-119, `test_mundo_aberto_jogo`) e do perf-budget continuam, e a vegetação nova gasta menos triângulos que a antiga (sobra para as rochas da D-154). Valem as regras da D-119 (pegadas fora do chão andável, cobertura da área bloqueada, nada tapa a heroína, leitura de gameplay). Os modelos low-poly continuam no repositório (menu e outras telas), mas nenhum modelo de vegetação low-poly aparece no mundo aberto. Pedras, penhascos e ruínas ficam com a D-154; pontes, vaus e ruínas de travessia com a D-153.
- Porquê: pedido do usuário em 2026-12-18 ("as pedras do pacote sejam mais realistas, as pontes também, as gramas, todos os assets devem ser mais realistas... pesquise texturas ou procure assets gratuitos mais realistas. Você pode decidir qual asset deve usar, mas analise qual combina com o estilo do jogo atualmente"). O trabalho foi dividido em três frentes (D-152 vegetação, D-153 pontes/vaus/ruínas, D-154 rochas/penhascos); a escolha dos modelos, a técnica de cartas e os números do orçamento são do testador, refináveis pelo usuário.
- Impacto: `art/blender/vegetacao_realista.py` (+ `scripts/vegetacao.ps1`), `game/assets/vegetacao_realista/` (glb, texturas, `manifest.json`, `CREDITOS.md`), `game/assets/CREDITOS.md`, `game/data/terreno/semantico/kiting.tres` (assets, `rules`, `world_rules`, `blocker_models`), `src/core/decoration_builder.gd` (pasta nova em `MODEL_DIRS`), montagem do `Arena3D`/`Decoracao3D` e pré-aquecimento (D-129). Contrato: `game/tests/CONTRATO_vegetacao_d152.md`.

### D-153 · Pontes, vaus e ruínas realistas com texturas e pedras escaneadas do Poly Haven
- Status: Aceita
- Data: 2026-12-18
- Área: arte
- Decisão: Refina a D-119 (modelos de pontes, vaus e ruínas do mundo aberto) e alinha com a D-151 (texturas de rocha) e a D-149 (chão fotográfico). As pontes, os vaus e as ruínas do Kiting deixam os modelos low-poly lisos do Kenney (`bridge_*`, `path_stone*`, `stone_smallFlat*`, `statue_*`) e passam a um pacote novo, gerado por script (`art/blender/estruturas.py` → `game/assets/estruturas/<id>.glb` + `manifest.json`; assets são código), só com material já baixado do Poly Haven (CC0) em `art/vendor/polyhaven/`. **(1) Pontes de madeira**: tábuas separadas (atravessadas, com vão entre elas), vigas por baixo e guarda-corpo de madeira nas duas bordas, com as texturas **Old Planks 02** e **Brown Planks 05** (uma família de ponte para cada; **Moss Wood** pode entrar nas vigas e postes), com normal e rugosidade, UV ou triplanar sem esticar. **(2) Pontes de pedra**: tabuleiro e mureta de pedra com **Mossy Stone Wall**. As peças mantêm o encaixe do gerador (peça de 2 m ao longo da travessia × 6 m de largura, tabuleiro a 0,4 m, famílias `ponte_center_<família>`/`ponte_side_<família>`), e o tabuleiro fica livre: nada acima dele na faixa de passagem e guarda-corpo abaixo da altura de visão da heroína. **(3) Vaus**: pedras de passagem tiradas das pedras escaneadas **Stone 01**, **Namaqualand Stones 01**, **Rock 07** e **Rock 09** (≥ 3 delas), reduzidas ao orçamento, baixas e largas o bastante para o passo, com a textura da própria varredura (cor, normal, rugosidade), no lugar das lajes lisas. **(4) Ruínas**: colunas lavradas, coluna quebrada, obelisco, trecho de muro de blocos e bloco caído, modelados com mais detalhe (base, fuste, fratura, juntas), em pedra lavrada pelo shader das rochas da D-151 (**Defense Wall 02**) ou pelas mesmas texturas; materiais com "stone" no nome, para a D-151 os reconhecer como pedra. Cores de foto escurecidas e dessaturadas para casar com o chão fotográfico e a luz de dia e de noite (D-125), foscas, sem emissão. Colisão e área andável continuam do gerador (D-115/D-117); a ponte cobre a travessia de margem a margem e de lado a lado; nada tapa a heroína (D-103); uma MultiMesh por modelo em cada bloco (D-129), dentro dos limites travados da D-119 (Arena3D ≤ 64 draws na tela e ≤ 120.000 triângulos; Decoração ≤ 48 draws e ≤ 150.000) e do `perf-budget`. Vegetação (D-152) e rochas naturais/penhascos (D-154) ficam fora.
- Porquê: pedido do usuário em 2026-12-18 ("as pedras do pacote sejam mais realistas, as pontes também, as gramas, todos os assets devem ser mais realistas... Você pode decidir qual asset deve usar, mas analise qual combina com o estilo do jogo atualmente"); o chão já é fotográfico (D-149/D-151). A divisão em três frentes (D-152 vegetação, D-153 pontes/vaus/ruínas, D-154 rochas e penhascos) e a escolha de cada textura e pedra escaneada são da gerência/testador, refináveis pelo usuário.
- Impacto: `art/blender/estruturas.py`, `game/assets/estruturas/`, `game/assets/texturas/estruturas/` (texturas copiadas com mipmaps e compressão de GPU, crédito), `game/data/terreno/semantico/kiting.tres` (`bridge_models`, `ford_models`, `blocker_models["ruina"]`, regra `ruinas`, `AssetModule` com etiqueta `ponte`/`ruina`), `src/core/decoration_builder.gd` (`MODEL_DIRS` com o pacote novo), materiais na montagem dos blocos e no pré-aquecimento. Contrato: `game/tests/CONTRATO_pontes_d153.md`. Testes travados ajustados: `tests/_support/obstaculos.gd` (ids permitidos de ponte, vau e ruína; pacote `estruturas` como origem válida) e `tests/visual/test_estilo_a_obstaculos.gd` (contagem de modelos usados).

### D-155 · Cursor próprio do jogo e marcador do clique no chão
- Status: Aceita
- Data: 2026-12-18
- Área: controles / ui
- Decisão: Refina a D-004/D-039/D-053 com feedback de comando no estilo dos MOBAs (só a mecânica é inspirada no LoL; a arte é própria, D-013). (1) **Cursor do jogo**: o ponteiro do sistema dá lugar a um cursor próprio (`Input.set_custom_mouse_cursor`), desenhado por código a partir de dados (`game/data/cursor_clique.tres`) na paleta da D-137 (contorno creme #f2ead3 com sombra escura), em dois estados: **padrão** (seta com miolo verde-folha #9fd36b, ponto ativo na ponta) e **alvo** (mira em tom quente/vermelho, ponto ativo no centro), quando o mouse está sobre um inimigo vivo que o clique direito atacaria (mesmo critério de escolha do clique) e enquanto o attack-move (A) está armado. Fora da partida (menu, telas) e na pausa o cursor fica no padrão; o tamanho acompanha a altura da janela (legível em 1280×720 e 1920×1080) e a textura é feita uma vez por tamanho e estado (cache), nunca por quadro. (2) **Marcador do clique no chão**: ao dar uma ordem aceita com o mouse aparece um marcador no ponto exato do clique, assentado no relevo (`get_ground_height`, D-117), que encolhe e esvanece num tempo curto em dados (≈0,4 s), translúcido, sem sombra e pequeno para não tapar a visão. Ordem de **mover** (clique direito no chão, também o clique direito que cancela o A) = marcador verde-folha; ordem de **ataque** = marcador quente/vermelho de outra forma: no clique direito sobre um inimigo e no A + clique que escolheu um inimigo (D-053) o marcador fica no inimigo e o acompanha até sumir; no A + clique sem inimigo vivo fica no ponto clicado. Um marcador por vez (clique novo substitui e reinicia o tempo). Formas originais (folha/anel para mover, losango/mira para atacar), nada de copiar os ícones do LoL. (3) **Custo e isolamento**: marcadores em pool criado de antemão (nenhum nó por clique), animação sem alocar por quadro, nenhum colisor nem Control que pegue clique; o marcador vem só da ordem dada pelo mouse (o Player avisa a ordem aceita), então robôs e simulações que chamam `command_move` direto não mostram nada e o balanceamento não muda; os comandos e o remapeamento de teclas (D-044/M6) funcionam igual. (4) **Opção**: "Marcador de clique no chão" nas Opções, ligada por padrão, salva à parte das opções gráficas (como a D-150), para quem achar o marcador poluído; o cursor próprio não tem opção (sem ele o estado de alvo some). Contrato: `game/tests/CONTRATO_cursor_d155.md`.
- Porquê: pedido do usuário em 2026-12-18 ("Preciso que mostre um cursor e sinalize onde estou clicando no mapa, estilo league of legends"). Cores, formas, tempos, o estado de alvo com o A armado, o marcador que segue o inimigo e a opção de desligar são leitura do testador/gerente, ajustáveis pelo usuário.
- Impacto: `game/src/core/game_cursor.gd` (cursor), `game/src/core/click_feedback.gd` e `click_feedback_params.gd` (marcadores, dados), `game/src/core/cursor_settings.gd` (opção), `game/data/cursor_clique.tres`, `src/core/player.gd` (sinal `order_marked` da ordem aceita), `src/modes/kiting/kiting_mode.gd` (`get_click_feedback`, pausa), `src/ui/opcoes.gd`, menu.

### D-156 · Água realista nos rios e poços (normal animado, profundidade, reflexo e espuma)
- Status: Aceita
- Data: 2026-12-18
- Área: arte
- Decisão: Refina a D-117 (rios encaixados, vaus, água funda da borda), no mesmo rumo fotográfico da D-149/D-151/D-153/D-154. Hoje não existe superfície de água: o rio é o próprio chão do relevo (`Chao3D`) no fundo do leito, pintado com a cor azul do tipo `agua` e a tinta de umidade, sem movimento, sem profundidade e sem reflexo. Passa a existir uma **superfície de água** (`Agua3D`) na altura da água do gerador (`TerrainMap.get_water_level`) sobre rios, vaus e água parada (água funda da borda e qualquer água fora do curso de um rio, os "poços"), com **um material** (`res://src/core/agua.gdshader`, no máximo 4 samplers, sem leitura da tela): (1) **normal animado em duas camadas** que rolam em direções diferentes: nos rios a camada A segue a direção do fluxo vinda do gerador (curso de `rivers`, da nascente para a foz) e a B corre de lado (20°–75° do fluxo) em outra escala; na água parada as duas quase param (≤ 0,06 m/s) em direções diferentes; (2) **cor por profundidade** (profundidade = nível da água − leito): rasa translúcida mostrando o leito, funda escura azul-esverdeada; (3) **fresnel e reflexo do céu** pela luz do jogo (céu e luzes do ciclo de dia e noite da D-125), sem céu fixo pintado; (4) **brilho especular do sol e da lua contido**, sem estourar a claridade da D-149; (5) **espuma suave** (linha clara) na margem e em volta das pedras dos vaus; (6) **leito visível** na parte rasa com as texturas já baixadas do chão (Brown Mud 03, Rocky Terrain 02/03 da D-151), em vez da cor azul pintada no fundo. Os mapas de normal são **gerados por código** (ruído `NoiseTexture2D` sem emenda, como normal map; ou imagem assada por script versionado), não baixados. Parâmetros em `res://data/agua.tres` (`WaterParams`), espelho na CPU em `WaterSurface` (amostra de tipo/nível/profundidade/fluxo, deslocamento das camadas, normal, cor por profundidade, espuma) para os testes. Nada muda na jogabilidade: a água continua não andável e os vaus andáveis exatamente como hoje (colisão e regras do gerador), sem corpo de colisão na superfície; a tinta de umidade perto da água e os testes da D-117, D-149, D-151 e D-153 seguem verdes; transparência, se houver, sem quebrar a ordem de desenho com a heroína, os inimigos e os efeitos (água desenhada antes de qualquer outro material transparente, sem sombra, sem escrever profundidade); dentro do orçamento de performance (D-002, `scripts/perf-budget.json`), sem script por quadro (animação no shader). Contrato: `game/tests/CONTRATO_agua_d156.md`.
- Porquê: pedido do usuário em 2026-12-18 ("adicione texturas para os rios e poços com água"), para casar com o chão e as rochas fotográficos (D-149/D-151/D-154) e as pontes e vaus realistas (D-153). Fonte dos mapas de normal (gerados por ruído: o Poly Haven, fonte das outras texturas, não tem água; o ruído não tem emenda, não pesa no download e se ajusta em dados), números e a leitura de "poço" = água parada (a borda funda e água fora de rio) são do testador, refináveis pelo usuário.
- Impacto: `src/core/agua.gdshader`, `src/core/water_surface.gd` (`WaterSurface`), `src/core/water_params.gd` (`WaterParams`), `data/agua.tres`, montagem do mundo no Kiting (nó `Agua3D`, pré-aquecimento da D-129), shader do chão (`chao_misturado.gdshader`/`BlendedGround`: leito com as camadas de lama/pedregoso debaixo da água), `docs/design.md`. Testes: `tests/arte/test_agua_d156.gd` (GUT) e `tests/visual/agua_d156.tscn` (renderizado, `shot.ps1`).

- Complemento (gerente, 2026-12-18): no A + clique, o marcador de ataque só fica sobre o inimigo escolhido se ele estiver visível; na névoa de guerra (D-075) o marcador fica no ponto clicado, sem alvo, para não revelar inimigos escondidos. A ordem em si não muda.

- Complemento (gerente, 2026-12-18): no A + clique, o marcador de ataque só fica sobre o inimigo escolhido se ele estiver visível; na névoa de guerra (D-075) o marcador fica no ponto clicado, sem alvo, para não revelar inimigos escondidos. A ordem em si não muda.
### D-157 · Melhorias permanentes na partida, caindo de monstros e chefes (emenda a D-133)
- Status: Aceita
- Data: 2026-12-18
- Área: progressão
- Decisão: Emenda a D-133 (e a D-093 nos aprimoramentos). As três melhorias — **velocidade de ataque** (`ataque`), **velocidade de movimento** (`velocidade`) e **redução da recarga das habilidades** (`recarga`) — deixam de ser aprimoramentos temporários de 20 s e passam a ser **pilhas permanentes na partida**: cada uma coletada soma uma pilha que não expira e acumula até o fim da partida. (1) **Queda**: caem dos monstros comuns destruídos pela heroína com a chance da D-133 (em dados), e de cada **chefe** (D-134, também o do Survivor) com queda **garantida** de `boss_drop_count` melhorias (dados, 1 ou 2; proposta 1), sem sorteio de chance; com o chão cheio, a queda do chefe toma a vaga do item mais perto de sumir. (2) **Retorno decrescente e teto por atributo**: o bônus de n pilhas é `min(teto, b·(1−dⁿ)/(1−d))` (cada pilha vale `d` vezes a anterior), com `b`, `d` e o teto em dados por melhoria. Proposta: velocidade de movimento b = 5%, d = 0,8, teto +18%; velocidade de ataque b = 7%, d = 0,8, teto +25%; recarga b = 6%, d = 0,8, teto −22% (ex.: velocidade 5% → 9% → 12,2% → 14,8% → 16,8% → 18%). Limites de sanidade que nunca se passam: velocidade de movimento < 1,5× a base, velocidade de ataque ≤ 1,5× e recarga ≥ 0,6× a base. (3) **Curva de progressão**: com o robô típico do Médio (Misto, Range e Melee) coletando todas as melhorias que caem (pior caso), o bônus esperado de cada atributo ao fim de 5 minutos fica entre 35% e 80% do teto (perceptível, sem chegar ao máximo numa partida média) e, no primeiro minuto, em no máximo 35% do teto; pelas medições de hoje (≈8 abates/min, 1 chefe por fase) isso dá ≈ 0,8–2,4 melhorias por minuto, ou seja, a chance de queda dos monstros fica perto de 8–15%. Os robôs de balanceamento continuam nas faixas da D-136/D-147 (robô típico vence o próprio nível em 40–80% e o perfeito vence o Expert) também com as quedas ligadas e coletadas. (4) **Reinício**: reiniciar a fase (levar acerto, D-023/D-037) **mantém** as pilhas — é o sentido de "permanente", o reinício já é a punição e o teto com retorno decrescente segura o ganho de quem repete fases; uma partida nova começa sem pilhas, e nada é salvo entre partidas (a progressão entre partidas continua sendo a das missões da D-116). (5) **HUD**: um grupo de pilhas no HUD, na linguagem da D-137 (ícone do atributo, número de pilhas e bônus atual em %, texto creme, marca de máximo no teto), sem contagem regressiva. Continuam da D-133/D-127: armas caem só se liberadas, com o modelo da mão, teto de itens no chão, sumiço com piscar, pool e coleta por proximidade.
- Porquê: pedido do usuário em 2026-12-18 ("Eu preciso que as melhorias de velocidade de ataque, velocidade de movimento, tempo de recarga, sejam dropados ao matar os monstros e fiquem permanentemente no usuário. Daí você precisa balancear para que não fique muito rápido a progressão. Os itens também devem cair dos monstros chefões no decorrer da partida."). Leitura do gerente: "permanente" = não expira e acumula até o fim da partida, sem persistir entre partidas; os números, a fórmula, a faixa da curva e a regra do reinício são proposta do testador, corrigíveis pelo usuário.
- Impacto: `game/data/coletaveis_kiting.tres` (`stack_bonus`, `stack_decay`, `stack_cap` nas três melhorias; `boss_drop_count`; sai `buff_seconds`), `src/core/pickup_item.gd`, `src/core/pickup_set.gd`, `src/core/player.gd` (pilhas no lugar de `start_buff`), `src/modes/kiting/kiting_pickups.gd` (queda do chefe, HUD das pilhas, `pickup_auto_collect`), `src/modes/kiting/kiting_mode.gd`, `src/sim/balance_runner.gd` (`drops`). Contrato: `game/tests/CONTRATO_melhorias_d157.md`.
- Complemento (gerente, 2026-12-18): (a) As melhorias permanentes existem para deixar a heroína mais forte ao longo da partida; por isso, com as quedas ligadas, a faixa de vitórias do robô típico no próprio nível passa a **35–90%** (antes 40–80%), mantendo a ordem entre níveis (o robô de um nível não vence o nível acima mais do que o próprio) e o perfeito vencendo o Expert. As suítes sem itens não mudam (40–80%). Medição do implementador: Misto 75/63/63/63%, Range 88/88/63/100%, Melee 100/63/50/100%; o Expert com 100% no Range e no Melee continua fora do teto de 90% e o implementador ajusta os dados. (b) Os testes `tests/kiting/test_itens_modelos_d120.gd` e `test_relevo_jogo.gd` (coletáveis no chão do relevo) esperavam itens espalhados no início, o que contradiz a D-133 (itens só caem de inimigos); passam a gerar os itens por queda (`drop_item`) antes de conferir modelo, anel, brilho e altura.

### D-159 · A heroína veste a armadura equipada
- Status: Aceita
- Data: 2026-12-19
- Área: arte / kit
- Decisão: Refina a D-116 (armaduras) e a D-120 (modelo na mão), no rumo realista das D-149 a D-154. Cada armadura (Traje da Maré, Armadura do Vento, Armadura de Pedra, Armadura do Relâmpago) passa a ter um **conjunto vestido** pela heroína, em vez de só mudar habilidades e um anel pequeno na cintura: peças presas aos ossos do esqueleto dela (BoneAttachment3D, ou malha skinned no mesmo esqueleto), que acompanham todas as animações — peitoral, ombreiras, braçadeiras, caneleiras, cinto e, conforme o tema, capuz/elmo ou capa. Proposta de tema (refinável pelo usuário): **Traje da Maré** couro escamado azul-petróleo com capa curta e capuz (silhueta de caçadora); **Vento** couro claro e tecido leve, ombreira só de um lado e faixas (silhueta esguia e assimétrica); **Pedra** placas de pedra/couro grosso, ombreiras largas e elmo (silhueta mais larga); **Relâmpago** placas de metal escuro com acabamento de cobre, ombreiras pontudas e elmo com crista (silhueta mais alta). As peças não atravessam o corpo de forma grosseira, não cobrem a arma na mão nem a boca dela (D-120/D-126) e ficam abaixo da barra de vida. Silhueta e cor distinguíveis entre as 4 armaduras vistas de cima (câmera do jogo) e na tela de montagem; materiais realistas (textura fotográfica ou assada com normal, foscos, sem emissão, sem neon), parâmetros em dados (`game/data/armaduras_vestidas.tres`). Os assets são código: gerados por script em `art/blender/` ou montados a partir de pacotes CC0 já baixados em `art/vendor`; baixar um pacote CC0 gratuito novo para melhorar o realismo está pré-aprovado pelo usuário, com fonte e licença registradas. As 4 roupas são montadas uma vez (pool, como a arma da D-120) e trocar a armadura (montagem, `set_armor`) só troca a visibilidade; o anel antigo da cintura sai e o `ArmorDetail` vira o emblema/fivela do cinto do conjunto, na cor da armadura (D-116). Orçamento (D-002): um conjunto ≤ 3.000 triângulos, ≤ 10 superfícies visíveis e ≤ 3 materiais; heroína vestida (modelo + arma + armadura) ≤ 20.000 triângulos visíveis; nada criado por quadro nem na troca; contorno/flash (D-104/D-143) e invisibilidade (D-038, materiais pré-aquecidos) valem também nas peças; a vinheta de dano (D-148) não muda.
- Porquê: pedido do usuário em 2026-12-19 ("A armadura deve ser vestida pelo personagem."). Temas, peças por armadura, números do orçamento e a leitura de "o detalhe antigo vira o emblema do cinto" são do testador/gerente, refináveis pelo usuário; o download de pacote CC0 novo foi pré-aprovado pelo usuário.
- Impacto: `art/blender/armaduras.py` (ou conversão de pacote CC0), `game/assets/armaduras/` (glb, texturas, `manifest.json`), `game/assets/CREDITOS.md`, `game/data/armaduras_vestidas.tres` (`src/core/armor_outfits.gd`, `src/core/armor_piece.gd`), `src/core/hero_outfit.gd` (pool das peças nos ossos), `src/core/player.gd` (`get_outfit`, `set_armor`, sem o anel), `src/ui/montagem.gd` (heroína do fundo vestida, `get_outfit`), `docs/arte.md`. Contrato: `game/tests/CONTRATO_armadura_vestida_d159.md`. Testes: `tests/arte/test_armaduras_assets_d159.gd`, `tests/arsenal/test_armadura_vestida_d159.gd`.

### D-158 · Progressão no estilo do Megabonk, em 4 fases (moeda, loja, níveis, itens e sorteio)
- Status: Aceita (aprovada pelo usuário em 2026-12-19)
- Data: 2026-12-19
- Área: progressão
- Decisão: Reorganiza a progressão do Kiting tomando o Megabonk só como referência de mecânica (nomes, arte e números próprios, D-013). Emenda a D-116 (missões passam a **liberar** a peça na loja em vez de entregá-la; a montagem começa com 1 espaço de arma) e prepara a troca das melhorias da D-157 por tomos. Quatro fases, implementadas em série, cada uma com contrato próprio:
  1. **Meta-progressão (fase 1).** Moeda permanente **Pérolas**, ganha no fim de cada partida por desempenho (fases vencidas, abates, chefes, tempo no Survivor, vitória) com multiplicador por nível de dificuldade, fórmula em dados (`res://data/progressao.tres`); salva no `ProgressStore` (formato 3, saves da D-116 continuam abrindo). Catálogo de **30 missões** em dados (as 10 da D-116 mais 20 novas: abates, chefes, sem dano, vencer com cada armadura e cada arma, dificuldade, submodos). Concluir a missão **libera** a peça na **loja**; comprar com Pérolas **desbloqueia** de vez; missões sem peça dão Pérolas. Tela **Loja** nova, acessível do menu, na linguagem da D-137/D-145 (`HudTheme`), com cada peça (armas, armaduras, espaços de arma) em estado travada / liberada (preço) / comprada e a missão que a libera; a compra gasta Pérolas, persiste e nunca acontece sem saldo. **Espaços de arma**: a montagem começa com 1; o 2º é liberado com 5 missões concluídas e o 3º com 15, e cada um é comprado na loja. O fim da partida mostra as Pérolas ganhas e as missões concluídas. Balanceamento: uma partida média (Médio, Misto, 5 min, 3 fases e 3 chefes, ≈30 abates) dá ≈60 Pérolas, a primeira peça custa 2–3 partidas médias e o resto sobe em curva (todas as peças ≈ 70 partidas médias, menos as Pérolas das missões). Saves antigos: o que as missões da D-116 já tinham liberado continua desbloqueado e quem já jogava fica com o 2º espaço. Contrato: `game/tests/CONTRATO_progressao_d158_f1.md`.
  2. **Experiência e nível na partida (fase 2).** Inimigos dão experiência; a cada nível a partida pausa e oferece 1 de 3: arma nova, melhoria de uma arma equipada ou **tomo** de atributo. As melhorias permanentes da D-157 (velocidade de ataque, velocidade de movimento, recarga) viram tomos. Contrato próprio.
  3. **Itens passivos com raridade (fase 3).** Baús no mapa pagos com o ouro da partida (moeda só da partida, diferente das Pérolas) dão itens passivos com raridade; chefes e elites soltam baú grátis. Contrato próprio.
  4. **Seletor do sorteio (fase 4).** Tela para tirar armas, tomos e itens já desbloqueados do sorteio das fases 2 e 3. Contrato próprio.
- Porquê: pedido do usuário em 2026-12-18/19 (reorganizar a progressão no estilo do Megabonk, opção completa em 4 fases). Nome da moeda, fórmula, preços, número de missões e os limiares dos espaços (5 e 15 missões) são do testador da fase 1, refináveis pelo usuário.
- Impacto (fase 1): `src/core/progress_store.gd` (Pérolas, compras, espaços, formato 3 e migração), `src/core/progression.gd` + `src/core/shop_item_def.gd` + `res://data/progressao.tres` (fórmula, loja, espaços), `src/core/arsenal.gd`/`mission_def.gd` + `res://data/arsenal.tres` (30 missões, contadores novos, `max_weapons` 3), `src/ui/loja.tscn`/`loja.gd` (nova), `src/ui/menu.gd` (botão Loja), `src/ui/montagem.gd` (espaços e peças compradas), `src/ui/resultado.gd` (Pérolas e missões), `src/modes/kiting/` (contadores novos, Pérolas no fim, tecla 3), `src/core/player.gd` (3ª arma), `project.godot` (`weapon_3`).
- Complemento fase 3 (testador, 2026-12-19): ouro da partida cai dos monstros (separado das Pérolas); 20 itens passivos em 4 raridades (Comum, Incomum, Raro, Lendário; cores creme, folha, água fosca, âmbar), com efeitos em dados (`data/itens_partida.tres`), soma linear com teto por atributo e 5 únicos por partida. Correção do usuário ("os itens são dropados ao matar os monstros"): comum solta item com chance pequena, elite (nova, só com itens) solta baú grátis com chance alta, chefe solta baú grátis garantido (incomum ou melhor); baús no mapa pagos com ouro, preço `20 × 1,35ⁿ`, abertos com G ou clique de perto. Sorte (itens) melhora a raridade (`w × (1+sorte)^i`). 10 itens liberados no começo, 10 na loja (missão de Pérolas libera, Pérolas compram). Pressão dos inimigos conta as pilhas de item por raridade. Robôs com itens: 35–90%. Contrato: `game/tests/CONTRATO_progressao_d158_f3.md`.
- Complemento fase 4 (testador, 2026-12-19): o **Seletor** é um recurso da Loja (liberado com 20 missões concluídas, 200 Pérolas, sem migração gratuita). Tela própria na linguagem da D-137/D-145, aberta pela Montagem, com liga/desliga por categoria (armas compradas, tomos e, na fase 3, itens), salvo no `ProgressStore` (`selector_off`). As cartas de subida de nível (fase 2) nunca oferecem o desligado; mínimo de 3 tomos ligados, faltando opção válida entra a cura; sem o seletor comprado tudo fica ligado. Não afeta as quedas dos monstros. Contrato: `game/tests/CONTRATO_progressao_d158_f4.md`. Impacto (fase 4): `src/core/selector_params.gd` + `res://data/seletor.tres` (novos), `src/core/progression.gd` (`extras`) + `src/core/shop_item_def.gd` (`recurso`) + `res://data/progressao.tres`, `src/core/progress_store.gd` (`selector_off`, `_sort_owned` com os `extras`), `src/ui/seletor.tscn`/`seletor.gd` (nova), `src/ui/loja.gd` (secção RECURSOS), `src/ui/montagem.gd` (botão Seletor), `src/modes/kiting/kiting_leveling.gd` (`is_card_allowed`, `get_selector_off`) e `kiting_mode.gd` (`selector_off`), `src/sim/balance_runner.gd` (robôs sem seletor).

### D-162 · Imagens das peças na Loja e na Montagem
- Status: Aceita (pedido do usuário em 2026-12-19)
- Data: 2026-12-19
- Área: ui / arte
- Decisão: Toda peça da **Loja** (armas, armaduras, espaços de arma, o recurso Seletor e, quando a fase 3 da D-158 existir, os itens passivos vendidos) e da **Montagem** (4 armaduras e 7 armas) mostra uma **imagem quadrada** no seu cartão. (1) **Fonte**: miniatura renderizada do próprio modelo 3D — a arma da D-120 (a mesma cena de `modelos_itens.tres`), a armadura **vestida na heroína** (D-159, enquadrada do quadril para cima em 3/4, porque capuz, elmo, ombreiras e capa são o que distingue as 4), e o modelo do item da fase 3 (prop CC0 já baixado ou script do Blender, registrado no manifesto) —; espaços de arma e Seletor usam um **ícone simples** desenhado pelo mesmo gerador. (2) **Como**: **pré-renderizadas por script** e salvas em `game/assets/miniaturas/<id>.png` (256×256, fundo transparente, com `.import` e `manifest.json` dizendo de que modelo veio cada uma), geradas por `game/harness/miniaturas/gerar_miniaturas.gd` rodado por `scripts/miniaturas.ps1` com o renderizador de verdade numa área de trabalho invisível (D-022). Por quê: o headless dos testes usa o renderizador nulo e um SubViewport renderizado no carregamento sairia vazio nos testes; pré-renderizar não custa nada ao abrir a tela (D-002, sem compilar shader nem renderizar 20+ modelos no carregamento), é determinístico e revisável, e segue "assets são código" (o script é a fonte da verdade, regerado quando o modelo muda). A classe `Miniaturas` (`src/ui/miniaturas.gd`) carrega a textura por id (cache do `ResourceLoader`, nada criado por quadro). (3) **Visual**: imagem ≥ 64 px lógicos (≈ 43 px de tela em 1280×720, 64 em 1920×1080), sobre o cartão na paleta da D-137 (moldura/fundo musgo, slot, creme, terra), sem neon; **travada** (ou, na Montagem, liberada e não comprada) fica em **tons apagados** (tinta escura, ainda visível), nunca some nem vira cadeado. (4) **Layout**: a **Montagem** continua na regra de 45% da largura da D-145 (a heroína vestida no lado direito é o motivo da tela); hoje ela vai até 896 px de 1920 (46,7%) e passa a caber (ex.: cartões em 3 colunas, missão na dica). A **Loja** deixa a regra de 45%: com os 10 itens da fase 3 são 22 peças, todas visíveis ao mesmo tempo (teste travado da fase 1) e com imagem legível, o que não cabe numa coluna de 768 px (≈ 8 linhas de cartões + 5 títulos + cabeçalho ≈ 1.180 px de altura); ela ocupa até 96% da largura (ex.: duas colunas de painéis musgo translúcidos sobre a clareira), tudo dentro da tela, sem rolagem e sem sobreposição em 1280×720 e 1920×1080.
- Porquê: pedido do usuário em 2026-12-19 ("Os itens e armaduras devem ter imagens na loja."). A leitura de estender à Montagem, os tamanhos, o pré-render, o enquadramento da armadura e a mudança de layout da Loja são do testador, refináveis pelo usuário.
- Impacto: `game/assets/miniaturas/` (PNGs, `.import`, `manifest.json`), `game/harness/miniaturas/gerar_miniaturas.gd`, `scripts/miniaturas.ps1`, `src/ui/miniaturas.gd` (nova), `src/ui/loja.gd` (imagem por cartão, `get_item_image`, layout novo), `src/ui/montagem.gd` (imagem por cartão, `get_item_image`, 45%), modelos dos itens da fase 3. Contrato: `game/tests/CONTRATO_imagens_loja_d162.md`. Testes: `tests/arte/test_miniaturas_d162.gd`, `tests/ui/test_loja_imagens_d162.gd`, `tests/arsenal/test_montagem_imagens_d162.gd`.

### D-161 · Eventos na partida no estilo do Megabonk (8 eventos escolhidos pelo usuário)
- Status: Aceita (aprovada pelo usuário em 2026-12-19)
- Data: 2026-12-19
- Área: progressão/eventos
- Decisão: O Kiting ganha eventos na partida, tomando o Megabonk só como referência de mecânica (nomes, arte e números próprios, D-013), ligados à progressão da D-158 (fases 2 e 3). Cada partida sorteia **4 a 6 eventos de mapa** pela semente do mapa (determinístico), postos em chão andável longe do início (≥ 40 m) e entre si (≥ 35 m), alcançáveis a pé; ativação por proximidade e, quando aplicável, a tecla interagir (**G**, da fase 3). Os 8 eventos escolhidos pelo usuário: (1) **Círculo da Maré**: anel de água no chão; ficar **6 s** dentro (sair zera o progresso), com 3 inimigos chamados ao começar a carregar, dá uma escolha de carta (fase 2); a versão **dourada** (rara, 15%) dá um item raro ou melhor (fase 3) no lugar da carta; até 2 por partida. (2) **Altar da Cobiça** (ruína): ao ativar, **+25 de ouro** da partida e os inimigos ficam **+5% mais fortes** até o fim da partida (+0,05 somado na pressão de vida e de dano da D-158, para quem entra depois). (3) **Poço Calmo**: puxa todos os orbes de experiência do mapa para a heroína (≤ 1 s). (4) **Estátua Antiga**: uma escolha de carta grátis + um item, sem custo. (5) **Selo do Chefe**: o próximo chefe vem mais forte (vida ×1,5, dano ×1,2) e com escolta maior (+2 guardas), mas solta 2 baús grátis. (6) **Desafio da Formação**: surge uma formação de elite (D-138, 5 elites da fase 3); vencer em **40 s** sem levar dano dá um item raro ou melhor; falhar não pune além do combate. (7) **Mercador da Névoa**: aparece só à noite (D-125) e vende 3 itens por ouro (fase 3; 15/25/45/80 de ouro por raridade). (8) **Noite de Lua Cheia** (sorteada à parte, 35% das partidas): a primeira noite da partida em que os inimigos ficam mais escondidos na sombra (D-141, visibilidade fora da luz × 0,5 acima do mínimo) mas dão experiência em dobro. Alerta no HUD na linguagem da D-137 (quantos eventos no começo, evento perto com o nome e "[G]", mercador e lua cheia ao aparecer) e marcador no mundo sobre cada evento disponível. Modelos com os assets realistas já baixados ou gerados por script, sem neon. Números em dados (`res://data/eventos.tres`). Chave de cenário `events` desligada por padrão (as suítes antigas não mudam); `Flow.play_extra` liga no jogo real. Os robôs de balanceamento usam os eventos por regra fixa (ativação automática por horário, sem andar) e continuam nas faixas da progressão (35–90%, ordem dos níveis, perfeito vence o Expert); sem eventos nada muda.
- Porquê: pedido do usuário em 2026-12-19 ("eventos na partida como os do Megabonk, mas no contexto do Reflex Lane"); ele escolheu os 8 eventos. Números, a lua cheia fora dos 4–6, o dourado trocando a carta pelo item, os 3 inimigos do círculo e a regra fixa do robô são leitura do testador, refináveis pelo usuário.
- Dependência: a fase 3 da D-158 (ouro, itens, baús, elites, tecla G) ainda não está no `main`; os testes da D-161 usam a API do `CONTRATO_progressao_d158_f3.md` e só ficam verdes depois dela.
- Impacto: `src/core/map_events_params.gd` + `src/core/map_event_def.gd` + `res://data/eventos.tres`, `src/modes/kiting/kiting_events.gd` (nó `MapEvents`, alerta `EventAlert`, `MerchantPanel`), `src/modes/kiting/kiting_mode.gd` (`get_map_events`, pressão, inimigos de evento fora da contagem da fase, chefe do selo), `kiting_leveling.gd` (escolha grátis, orbes puxados, experiência × lua cheia), `kiting_concealment.gd` (lua cheia), `src/ui/flow.gd`, `src/sim/balance_runner.gd` (`events`), modelos em `art/blender/` → `game/assets/eventos/`. Contrato: `game/tests/CONTRATO_eventos_d161.md`.
- Complemento (balanceamento, 2026-12-19, decidido pelo gerente dentro da intenção): o robô ativa o primeiro evento aos **90 s** e depois a cada **90 s** (era 40/40); o Círculo da Maré chama **1** inimigo (era 3); o Desafio da Formação usa **3** elites (era 5); preços do mercador **30/50/80/150** (era 15/25/45/80); pesos do sorteio círculo 0,8, altar 1,4, estátua 0,6, selo 1,6, desafio 1,4. O robô espera a noite para o mercador e segura a fila até lá. Motivo: com eventos fortes ou cedo, a pressão da D-158 deixava o Range Fácil em 0–13% e o Misto Difícil/Expert em 100%. Medição em 8 sementes: Misto 5/6/7/7, Melee 6/7/6/7, Range 3/5/5/5 de 8 (Fácil/Médio/Difícil/Expert).

### D-160 · Sem engasgo no primeiro uso de habilidades e efeitos nem na entrada da partida
- Status: Aceita (correção de bug relatado pelo usuário: "aspecto de travamento")
- Data: 2026-12-19
- Área: performance
- Decisão: Refina a D-002, a D-122 e a D-129 com o diagnóstico dos logs de métricas do PC do usuário (D-150). Fora da carga inicial, os engasgos jogando se repetem no **primeiro uso** da habilidade Q (Deslize) e de outros efeitos: quadros de 45 a 130 ms com 4 a 7 compilações de pipeline no mesmo quadro (monitores `PIPELINE_COMPILATIONS_*`). Na entrada da partida, logo depois de `carregamento: fim`, aparece um quadro de ~135–140 ms com ~30 compilações e ~340 blocos montados: a partida é mostrada antes de terminar de compilar (o `Prewarm.attach` roda no `_ready` do modo, com a partida já valendo). É a mesma causa do cartão de bug antigo (pico de 136 ms no `perf_kiting_r`). Regras: (1) **nenhuma compilação de pipeline com a partida jogável** — primeiro uso de Q, W, E, R, D e F de cada armadura (D-116/D-159), de cada arma e projétil, impacto/flash/hit-stop, tremor e vinheta (D-143/D-148), partículas (D-142), luz dinâmica (D-144), marcador do clique (D-155), orbes de XP e cartas (D-158 f2), chefe (D-134) e formações (D-138); (2) a partida **só fica visível e controlável quando o pré-aquecimento terminou** (`is_prewarm_done()`): a carga não deixa compilação nem cópia de pré-aquecimento para o primeiro quadro; (3) **nenhum quadro acima de 33 ms** numa partida de referência renderizada de 60 s que usa todas as habilidades em sequência (mais uma partida curta por armadura). Medição de verdade renderizada (`tests/perf/engasgo_d160.tscn` pelo `perf.ps1`, em tempo real; JSON em `out/d160/engasgo.json`); no headless, cobertura do pré-aquecimento por efeito (variante de shader de cada material visível coberta pela lista de pré-aquecimento).
- Porquê: relato do usuário de "aspecto de travamento" (D-150) confirmado pelos logs: compilação de pipeline no primeiro uso e na entrada da partida. Critério de medida, forma da checagem e a leitura de "jogável" (modo na árvore e tela de carregamento fora) são do testador, ajustáveis pelo usuário.
- Impacto: `src/core/prewarm.gd`, `src/modes/kiting/kiting_mode.gd` (`get_prewarm_list`, `is_prewarm_done`), `src/ui/carregamento.gd` (entrega só depois do aquecimento), `src/core/hero_fx.gd`, `src/core/click_feedback.gd`, `src/core/damage_vignette.gd` e demais efeitos. Contrato: `game/tests/CONTRATO_engasgo_d160.md`. Testes: `tests/perf/test_engasgo_d160.gd` (headless), `tests/perf/engasgo_d160.tscn` (renderizada); emenda em `tests/ui/test_carregamento.gd` (o modo pode entrar na árvore atrás da tela depois de gerado).

### D-164 · Armaduras conquistadas pelas missões (emenda a D-158 fase 1)
- Status: Aceita (pedido do usuário)
- Data: 2026-12-19
- Área: progressão / kit
- Decisão: Emenda a D-158 (fase 1) e a D-116. As **armaduras** deixam de ser compradas com Pérolas: concluir a missão da armadura (Armadura do Vento = `quase_40`, Armadura de Pedra = `survivor_3min`, Armadura do Relâmpago = `abates_300`) **a conquista na hora**, sem passar pela loja (o Traje da Maré já vem com a heroína). O estado da armadura é só **"travada"** ou **"conquistada"** (`shop_state` e `item_state`; não existe "liberada" nem "comprada" para armadura), `is_unlocked`/`unlocked_armors` já contam a armadura conquistada e `buy` de armadura **nunca** compra (devolve false e não gasta Pérolas). As armaduras saem da lista de venda (`shop` em `progressao.tres` fica com 8 peças: 6 armas e os 2 espaços; `get_item` de armadura = null; os 3 preços de armadura deixam de existir). **Armas, espaços de arma, Seletor e itens continuam no esquema "missão libera, Pérolas compram"**. Na Loja as armaduras aparecem numa secção própria, sem preço e sem botão de compra: "Conquistada" ou "Missão: <nome da missão>". A Montagem só oferece (habilita) armaduras conquistadas; as travadas continuam mostrando a missão. O aviso da missão concluída (toast) de uma armadura diz "Armadura conquistada" e traz o nome da missão e o da armadura. **Saves antigos**: armadura cuja missão já estava feita, ou que já constava comprada (`owned` do formato 3), fica conquistada; as Pérolas já gastas nela **não voltam** e o saldo não muda. Missões, contadores, Pérolas das partidas, formato 3 do save e tudo que não é armadura ficam como na D-158.
- Porquê: pedido do usuário em 2026-12-19: "As armaduras devem ser conquistadas ao cumprir as missões." Leitura do gerente: armadura é conquista, não mercadoria; só as armaduras mudam, armas, espaços, seletor e itens seguem comprados com Pérolas. A secção da Loja, o texto "Missão: <nome>" e "não devolver Pérolas" são do testador, refináveis pelo usuário.
- Impacto: `src/core/progress_store.gd` (`shop_state`/`buy`/`is_unlocked` de armadura, migração do `owned`), `res://data/progressao.tres` (tira as 3 armaduras de `shop`), `src/ui/loja.gd` (secção ARMADURAS), `src/ui/montagem.gd`, `src/modes/kiting/kiting_arsenal.gd` (texto do aviso). Contrato: `game/tests/CONTRATO_armaduras_missao_d164.md`. Testes novos: `tests/progressao/test_armaduras_missao_d164.gd`, `tests/arsenal/test_armaduras_missao_d164.gd`, `tests/ui/test_loja_armaduras_d164.gd`.

### D-163 · Quedas que parecem o que são: armas, melhorias, tomos, itens, orbes e moedas legíveis de cima
- Status: Aceita (pedido do usuário)
- Data: 2026-12-19
- Área: arte
- Decisão: Refina a D-120 (itens com modelos que representam o que são), a D-127 (arma no chão com o modelo da mão), a D-133/D-157 (quedas dos monstros) e as fases 2 e 3 da D-158, no rumo realista das D-149 a D-154. Tudo o que cai dos monstros passa a ser reconhecível pela câmera do jogo e de perto: **(1) Armas**: o mesmo modelo da mão (D-127), maior no chão — o maior lado ocupa **≥ 48 px na câmera do Kiting em 1080p** (ortográfica, 45 px/m) em todo o giro —, deitado ou girando sobre um **suporte/pedestal** baixo (nó `Suporte`), com silhuetas distintas entre as armas vistas de cima (canhão, disco e orbe hoje viram o mesmo disco); onde a silhueta não diferencia, o modelo muda (ex.: canhão com cano visível de cima). **(2) Melhorias** (`velocidade`, `ataque`, `recarga`): deixam as poções e o pergaminho e viram o objeto do efeito — **bota ou pena** para velocidade, **lâmina ou pedra de amolar** para ataque, **ampulheta** para recarga —, sobre o pedestal, maior lado ≥ 36 px, e com um **símbolo no topo** (`Simbolo`, textura em `assets/simbolos/`, ≥ 20 px de lado, de frente para a câmera de cima) na cor da melhoria (paleta, sem neon, cores distintas). **(3) Tomos** (cartas da fase 2): **livros** com capa de cor própria e o símbolo do atributo; os de velocidade, ataque e recarga usam o símbolo da melhoria (mesma pilha). **(4) Itens passivos da fase 3**: cada um dos 20 com **modelo e símbolo próprios**, maior lado ≥ 32 px no chão, pedestal ou anel na **cor da raridade**. **(5) Orbes de experiência e moedas**: pequenos (orbe 8–22 px, moeda 10–24 px, bem menores que um item), sem pedestal nem símbolo; a moeda é dourada e o orbe tem outra cor, ambas sem neon. **(6) Brilho e anel** continuam (D-104/D-120), mas não engolem o modelo: anel no chão com raio ≤ 0,75 m e energia ≤ 1; o brilho fica no chão ou bem fraco sobre o modelo. **(7) Materiais realistas** casando com os assets novos (textura de cor, foscos, sem emissão no modelo nem no pedestal, sem neon); assets são código ou CC0 com crédito. **(8) Orçamento** (D-002): modelo de arma/melhoria ≤ 2.500 triângulos e ≤ 4 superfícies, item ≤ 1.500/3, tomo ≤ 1.200, pedestal ≤ 600/2; visual inteiro ≤ 3.500 triângulos e ≤ 7 draws; orbe/moeda ≤ 400/2; chão cheio ≤ 42 draws; pool e nada criado por quadro. Uma checagem renderizada (`tests/visual/drops_d163.tscn` pelo `shot.ps1` em 1920×1080) mede o tamanho, o símbolo, o brilho sobre o modelo e as silhuetas na tela.
- Porquê: pedido do usuário em 2026-12-19 ("No jogo os assets de drop não estão refletindo muito bem as armas nem as melhorias."). Os números (px mínimos, raios, orçamentos), os objetos de cada melhoria e a leitura dos tomos como livros são do testador, refináveis pelo usuário.
- Impacto: `game/data/modelos_itens.tres` (`src/core/item_models.gd`: `items[id].symbol/color`, `tomes`, `passives`, `pedestal`), `game/assets/itens/` (objetos das melhorias, livros, pedestal), `game/assets/itens_partida/` (20 itens), `game/assets/simbolos/`, `game/assets/armas/` (materiais/silhuetas), `game/assets/CREDITOS.md`, `src/modes/kiting/kiting_pickups.gd` (visual das quedas: metas `drop_kind`/`drop_id`, `Suporte`, `Simbolo`, anel e brilho), `kiting_leveling.gd` (`get_orb_visual`), `kiting_loot.gd` (`get_coin_visual`, `get_item_drop_visual`), `docs/arte.md`. Contrato: `game/tests/CONTRATO_visual_drops_d163.md`. Teste travado ajustado: `tests/arsenal/test_arma_na_mao_d120.gd` (palavras dos modelos das 3 melhorias).

### D-165 · Baú sem ouro avisa na tela (correção de bug)
- Status: Aceita (bug relatado pelo usuário em 2026-12-20: "os baús não abrem com a tecla G"; o usuário escolheu manter os preços)
- Data: 2026-12-20
- Área: progressão/interface
- Decisão: Os preços dos baús da D-158 fase 3 não mudam. Quando a abertura (G ou clique) é recusada por falta de ouro, o baú treme, toca um som de recusa e mostra "Faltam N de ouro" sobre ele por cerca de 1,5 s. Baú grátis ou aberto nunca mostra o aviso.
- Porquê: o registro da partida mostrou 15 recusas silenciosas (preço 25, ouro de 0 a 3); o G funcionava, mas nada aparecia na tela.
- Impacto: `src/modes/kiting/kiting_loot.gd`, `res://data/itens_partida.tres`. Contrato: `game/tests/CONTRATO_bau_recusa_d165.md`.

### D-166 · Minimapa no canto da tela
- Status: Aceita (pedido do usuário em 2026-12-20: "Preciso que crie um minimapa"; detalhes são leitura do gerente, refináveis pelo usuário)
- Data: 2026-12-20
- Área: interface
- Decisão: O Kiting ganha um minimapa quadrado no canto superior direito, no estilo do HUD verde da D-137. Mostra o mundo aberto inteiro com o relevo simplificado (chão andável, água e bloqueios em tons distintos) e respeita a névoa da D-075: área nunca vista fica escura, e inimigos só aparecem quando visíveis. Marca a heroína (seta na direção dela), os inimigos visíveis, o chefe, os eventos disponíveis (D-161) e os baús fechados conhecidos (D-158 fase 3), além do retângulo da câmera. Desenho barato: a imagem do terreno é gerada uma vez por partida e os marcadores são atualizados a no máximo 10 Hz, sem alocação por quadro.
- Porquê: pedido do usuário; o mapa aberto (D-115) é grande e o jogador precisa se localizar e achar eventos e baús.
- Impacto: novo `src/ui/minimapa.gd` (ou `src/modes/kiting/kiting_minimap.gd`), `kiting_mode.gd`, dados em `res://data/minimapa.tres`. Contrato: `game/tests/CONTRATO_minimapa_d166.md`.

### D-167 · Ácido do Gosmento: água tóxica realista, tamanhos variados e conjuração 2× mais rápida
- Status: Aceita (pedido do usuário em 2026-12-20; leitura do gerente: "ácido dos monstros" é a gosma e a poça do Gosmento da D-105, e a "conjuração" é o tempo de preparo do lançamento)
- Data: 2026-12-20
- Área: arte/monstros
- Decisão: (1) A gosma em voo e a poça do Gosmento deixam o visual cartunizado e passam a parecer água tóxica realista, em tom verde escuro com reflexo, ondulação lenta e borda irregular, usando a linguagem da água realista da D-156, sem neon e sem contorno de desenho. (2) Cada poça tem um tamanho sorteado entre ×0,7 e ×1,4 do raio do elo, determinístico pela semente; a área de dano é exatamente a área desenhada, e o aviso de queda mostra o tamanho certo antes. (3) O tempo de preparo do lançamento (`goo_windup`) cai pela metade em todos os elos. O tempo de voo continua o mesmo, então a queda segue escapável andando (D-055). O balanceamento por bots é refeito se sair das faixas.
- Porquê: o usuário pediu "o ácido dos monstros deveria ter uma textura de água tóxica com tom esverdeado, sem parecer cartunizado, e deveria existir uma variação de tamanho. A velocidade de conjuração deveria ser 2X mais rápido".
- Impacto: `src/modes/kiting/kiting_goo.gd`, `src/core/projectile_vfx.gd` (gosma), `src/core/elo_params.gd` e `res://data/elos.tres` (`goo_windup`, faixa de tamanho), shader da poça. Contrato: `game/tests/CONTRATO_acido_d167.md`.
- Complemento (balanceamento, 2026-12-20, decidido pelo gerente dentro da intenção): para o Misto Fácil voltar à faixa depois da conjuração mais rápida, a carga da formação cunha no Misto Fácil ficou ×1,2 (1,44 s; o Médio segue 1,10 s). Os robôs dos eventos (D-161) passam a ativar um evento a cada 80 s (era 90 s), mantendo o primeiro aos 90 s. Gosmento nos elos baixos: ferro e bronze recarga 5,5 → 7,0 s e poça 1,2 → 1,0 m; diamante recarga 3,88 → 3,4 s e poça 1,2225 → 1,2 m; mestre recarga 3,44 → 3,4 s; grão-mestre no Range com poça ×1,5 (era ×1,6) para manter a fuga da D-055.

### D-168 · A Loja mostra o que cada peça faz
- Status: Aceita (pedido do usuário em 2026-12-20: "Deveria mostrar o que cada item faz"; a forma é leitura do gerente)
- Data: 2026-12-20
- Área: interface/progressão
- Decisão: Na Loja e na Montagem, cada arma, armadura, item da partida, espaço de arma e recurso tem uma descrição curta do efeito em linguagem de jogador, com números (por exemplo "Arco Longo: +40% de alcance, -15% de velocidade de ataque"). A descrição aparece num painel de detalhes fixo na Loja, que mostra a peça sob o mouse (ou a última focada pelo teclado ou controle), com nome, raridade, efeito e como conseguir; os cartões continuam do mesmo tamanho e o layout não estoura. Os textos vêm dos dados das peças (um campo de descrição por peça ou gerado a partir dos números), nunca escritos à mão na interface, para não ficarem diferentes do jogo. Também aparecem como dica (tooltip) no cartão. Estilo do HUD verde (D-137).
- Porquê: o usuário não sabia o que cada peça faz olhando a Loja.
- Impacto: `src/ui/loja.gd`, `src/ui/montagem.gd` (se houver), dados das armas, armaduras e itens (`res://data/*.tres`). Contrato: `game/tests/CONTRATO_descricoes_d168.md`.

### D-169 · Cada armadura troca o kit inteiro de habilidades
- Status: Aceita (pedido do usuário em 2026-12-21: "O kit de habilidades está muito parecido. Cada armadura deve mudar totalmente as habilidades do personagem."; os kits abaixo foram propostos pelo gerente e aprovados pelo usuário em 2026-12-21: "Aprovar"; números são do gerente, refináveis)
- Data: 2026-12-21
- Área: kit/armaduras
- Decisão: Refina a D-116/D-159. Cada armadura define as quatro habilidades (Q, W, E, R) e a passiva, com nomes, ícones, efeitos visuais e sons próprios; D e F (Flash e Curar, D-032) continuam iguais em todas. O Traje da Maré mantém o kit atual (D-031/D-105). Proposta: **Armadura do Vento** (mobilidade e controle de distância): Q Rajada (avanço curto que empurra quem estiver perto), W Redemoinho (área que puxa e deixa 40% mais lento por 2 s), E Passo do Vento (2 s atravessando unidades, +30% de velocidade), R Tornado (tornado que avança na direção do cursor por 4 s e arremessa os inimigos no caminho), passiva Corrente de Ar (andar sem atacar acumula velocidade). **Armadura de Pedra** (resistência e bloqueio): Q Muralha (parede de pedra de 4 m por 3 s que bloqueia inimigos e projéteis), W Pele de Pedra (−50% de dano recebido por 3 s, −20% de velocidade), E Tremor (golpe no chão que atordoa quem estiver a até 3 m por 1 s), R Avalanche (pedras caem numa área grande depois de 1 s de aviso, dano alto e lentidão), passiva Firmeza (não é empurrada e leva menos dano parada). **Armadura do Relâmpago** (dano rápido em vários alvos): Q Salto Relâmpago (teleporte curto até o cursor deixando um rastro que causa dano), W Corrente (raio que salta entre até 4 inimigos), E Sobrecarga (os próximos 3 ataques atordoam por 0,5 s), R Tempestade (6 s de raios caindo em inimigos visíveis a cada 0,5 s), passiva Carga (a cada 3 acertos, uma descarga em área). Números em dados, balanceamento por robôs refeito por armadura.
- Porquê: hoje as armaduras só mudam números do mesmo kit.

### D-170 · Só o modo Sobrevivência
- Status: Aceita (decisão do usuário em 2026-12-21: "O único modo que deve existir é o sobrevivencia. Os outros não fazem sentido")
- Data: 2026-12-22
- Área: modos
- Decisão: Substitui a D-096 e restringe a D-114. O jogo passa a ter um único modo, o Sobrevivência (o Survivor da D-096): inimigos surgem sem parar no mundo aberto, a dificuldade sobe com o tempo e a partida acaba quando a heroína morre. Os submodos Misto, Range e Melee saem do menu, do código, dos dados e dos testes, junto com o que só eles usavam (fases com duração, tela de escolha de submodo, testes de balanceamento por submodo). O que hoje só existe nas fases é levado para o Sobrevivência conforme o complemento abaixo, para não se perder: chefes (D-134), formações (D-138/D-147), níveis de dificuldade (D-136), missões que citam fases (D-116/D-158) e o cálculo de Pérolas por fases vencidas (D-158).
- Complemento (Proposta do gerente, espera o usuário): no Sobrevivência, (1) o seletor Fácil/Médio/Difícil/Expert continua e escala a curva de dificuldade; (2) um chefe aparece a cada 3 minutos; (3) os inimigos chegam em levas conforme o tempo (definido pelo usuário em 2026-12-22: "Os inimigos vem em levas conforme o tempo."): uma leva a cada intervalo fixo, cada uma maior e mais variada que a anterior, podendo usar as formações da D-138 como desenho da leva; (4) missões de "vencer a fase N" viram "sobreviver N minutos" e as Pérolas passam a vir de tempo, abates e chefes.
- Porquê: o usuário acha que os outros modos não fazem sentido.

### D-171 · Novas melhorias: mais projéteis, projéteis maiores e mais rápidos, roubo de vida e resistência
- Status: Proposta (pedido do usuário em 2026-12-22; a forma de obter é proposta do gerente)
- Data: 2026-12-22
- Área: progressão
- Decisão: Entram cinco tomos novos no sorteio da subida de nível (D-158 fase 2), ao lado dos atuais: **Multiplicação** (+1 projétil por ataque, em leque; até +3), **Volume** (+15% no tamanho do projétil e da área de acerto; até +60%), **Ímpeto** (+15% na velocidade do projétil; até +60%), **Sanguessuga** (cura 3% do dano causado; até 12%) e **Couraça** (−6% de dano recebido; até −30%). Cada um pode ser escolhido várias vezes até o teto, aparece nos baús e nas quedas de chefe como os outros tomos, ganha ícone e símbolo próprios e pode ser tirado do sorteio pelo seletor (D-158 fase 4). Números em dados; o balanceamento por robôs é refeito no Sobrevivência.
- Porquê: pedido do usuário ("deveriam existir melhorias para mais projéteis, projéteis maiores, projéteis mais rápidos, roubo de vida e resistência ao dano").
- Complemento (gerente, 2026-12-25): os cinco tomos vêm das cartas de subida de nível e da escolha extra do chefe, como os tomos atuais (não caem no chão nem saem de baú). Cada projétil extra da Multiplicação causa 60% do dano normal. O Volume aumenta de verdade o raio de colisão do projétil no caminho.
