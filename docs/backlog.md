# Backlog por marcos

Cada item tem critério de pronto verificável. Marque `[x]` só depois de passar no `scripts/check.ps1` e, se for visual, depois de ver o screenshot. Itens novos entram no marco certo; mudanças de escopo viram decisão em `decisoes.md`.

## Fila do loop multi-agente (D-045)

Ordem de execução do gerente. `[aguardando usuário]` = tarefa parada até a decisão; o loop segue com as outras.

| # | Tarefa | Estado |
| --- | --- | --- |
| 1 | Modelos Quaternius: heroína, Imp, Puglin com animações (D-040..D-042) | implementando |
| 2 | HUD: barra de habilidades com teclas e recarga + guia de controles (D-044) | testes travados; implementa após 1 |
| 3 | 2º tipo de inimigo com projétil desviável (D-025, D-030) | testes |
| 4 | Barras de vida para a câmera + indicador de A armado | testes |
| 5 | Menu de modo/elo + tela de resultado (D-009, D-036) | testes |
| 6 | Som v1 (D-034) | testes |
| 7 | Balanceamento por elo por simulação (D-029) | depois de 3 |
| 8 | Nomes e valores iniciais do kit (D-038) | aguardando usuário |
| 9 | Torres com o Steampunk Turret Pack (D-043) | aguardando usuário (onde entram as torres) |
| 10 | Modo Combos (D-012) | aguardando usuário (regras) |
| 11 | Modo Controle de Wave (D-012) | aguardando usuário (regras) |
| 12 | Modo Reflexo puro (tempo de reação) | aguardando usuário (regras) |
| 13 | Histórico de evolução do elo entre sessões | depois de 5 |
| 14 | Tela para trocar as teclas (M6) | depois de 2 |
| 15 | Exportar .exe do Windows (M6) | aguardando usuário (baixar templates de export, ~1 GB) |

## M0 · Harness (este marco)
- [x] Estrutura do repositório, CLAUDE.md, docs, playbooks e skills
- [x] Registro compartilhado de decisões (`docs/decisoes.md`)
- [x] Pipeline Blender → glTF com asset de calibração
- [x] Godot 4.7.2 e GUT 9.7.0 instalados (`scripts/setup.ps1`)
- [x] `scripts/check.ps1` passa: guard, lint, testes, regressão visual e perf da cena smoke
- [x] Asset de calibração visto dentro do Godot (`scripts/shot.ps1 -Asset calibracao`)
- [x] Logs estruturados, cenários de teste, agentes testador/implementador/verificador com trava dos testes
- [x] Execução sem janela na tela do usuário (D-022)
- [ ] Usuário aprova a paleta (D-019) e responde as Questões abertas do `design.md`
- [ ] (Opcional) Instalar um MCP do Godot para monitoramento ao vivo (D-021), com o ok do usuário

## M1 · Fundação jogável
- [ ] Respostas das Questões abertas 1–6 do `design.md` registradas
- [ ] Arena isométrica: câmera fixa, chão, limites
- [ ] Input Map com controles do LoL (D-004) e teste de bindings
- [ ] Personagem: clique direito move (navegação), parar, rotação
- [ ] Auto-ataque com alcance, wind-up, projétil; attack-move (A)
- [ ] Marcador de alcance ligável por elo (D-011)
- [ ] S para parar e espaço centraliza a câmera (D-033)
- [ ] Kit do jogável com mecânicas da Vayne (D-031): Q rolamento + ataque fortalecido, W 3 acertos = dano verdadeiro, E empurrão que atordoa na parede, R bônus de dano + invisibilidade no Q
- [ ] Feitiços D/F: Flash + segundo feitiço (D-032, proposta: Curar)
- [ ] Instrumentação de latência (`PerfProbe.mark_input/mark_response`) no comando de movimento
- Pronto quando: teste de integração move o personagem por comando simulado e perf passa com 25 agentes.

## M2 · Modo Kiting
- [ ] Inimigo perseguidor com ataque telegrafado
- [ ] Detecção de acerto e regra de falha (D-006)
- [ ] Fases 1–5 inimigos (D-024); acerto reinicia a fase (D-023)
- [ ] 2 tipos de inimigo (D-030), um com projétil; qualquer dano conta como acerto (D-025)
- [ ] Bot de replay: sequência de comandos que kita perfeitamente em Bronze (teste automatizado)
- [ ] Tela de resultado com elo (D-009)

## M3 · Modo Farm
- [ ] Waves de minions na lane
- [ ] Dano progressivo nos minions (D-007)
- [ ] Last hit e contador de CS, CS/min
- [ ] Timer de 5 minutos (D-008)

## M4 · Dificuldade e pontuação
- [ ] Recurso de dados por elo (D-010) e seleção de elo no menu
- [ ] Fórmula de elo como função pura com testes de tabela (D-036)
- [ ] Balanceamento por simulação (D-029): bot com tempo de reação por elo ajusta os valores de `elos.tres`

## M5 · Arte
- [ ] Personagem jogável (modelo + 5 animações mínimas)
- [ ] 2 inimigos e 1 minion com animações
- [ ] Efeitos de ataque discretos e legíveis
- [ ] Som da v1 (D-034): ataques, acertos, last hit, início/fim de fase
- [ ] Barras de vida viradas para a câmera (hoje aparecem como risco inclinado)
- [ ] Revisão visual no Godot e perf ainda dentro do orçamento

## M6 · Polimento v1
- [ ] Menu, configurações (vsync, resolução), remapear teclas
- [ ] Export Windows (`scripts/export.ps1`)

## Depois da v1 (D-012)
- Modo Combos: insec, skill + flash, passiva + skills
- Modo Controle de Wave: freeze, lutar/proteger/negar farm/recall

## Reflexo: novos perigos (D-064), um por vez

- [ ] Bolha de Lentidão: bolha que desce devagar e deixa o herói lento se tocar (inspiração: bolhas/orbes lentos)
- [ ] Leque de Disparos: 3 a 5 tiros rápidos em leque, com brecha entre eles
- [ ] Orbe Pesado: orbe largo e lento em linha reta, fácil de ver e difícil de contornar
- [ ] Anel em Expansão: anel que cresce a partir de um ponto e só acerta na borda; dá para ficar dentro ou fora
- [ ] Varredura em Cone: aviso em cone e golpe depois de um atraso
- [ ] Bumerangue: projétil que vai e volta pelo mesmo caminho
- [ ] Disparo Ricochete: tiro que quica entre pontos da arena
- [ ] Míssil Teleguiado Lento: persegue o herói devagar e some depois de um tempo; dá para despistar
- [ ] Raio de Longo Alcance: linha que cruza a arena inteira com aviso longo
- [ ] Linha de Arremesso: linha que, se acertar, arremessa e atordoa por pouco tempo
- [ ] Poça Persistente: área no chão que causa dano enquanto o herói está dentro
- [ ] Feixe Giratório: feixe que gira a partir de um ponto; é preciso acompanhar a rotação
- [ ] Investida de Ida e Volta: inimigo invisível avança em linha e volta
- [ ] Chuva de Fragmentos: vários círculos pequenos caindo em sequência
- [ ] Muralha Temporária: parede que surge e bloqueia o caminho por alguns segundos
- [ ] Gancho: linha estreita que puxa o herói se acertar
