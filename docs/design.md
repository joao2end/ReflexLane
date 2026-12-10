# Reflex Lane — Documento de design

Resumo legível do jogo. O histórico de cada decisão (com data e motivo) está em [`decisoes.md`](decisoes.md); os números `D-0xx` apontam para lá. Ao aceitar uma decisão nova, atualize a seção correspondente aqui.

## Visão

Reflex Lane é um treinador de mecânicas de MOBA para uso pessoal. Ele isola habilidades do LoL (kiting, last hit, e depois combos e controle de wave) em partidas curtas, com controles idênticos ao LoL, para treinar memória muscular e reflexo. Não é um clone: personagens, arte e mundo são originais.

**Pilares**

1. **Resposta imediata.** Input sem atraso e FPS estável acima de tudo (D-002).
2. **Treino honesto.** Regras claras, resultado mensurável, dificuldade previsível por elo (D-009, D-010).
3. **Partidas curtas.** No máximo 5 minutos (D-008).
4. **Identidade própria.** Criaturas abstratas elementais, legíveis num relance (D-013).

## Plataforma e tecnologia

- Godot 4.7.2, GDScript, Windows (D-001). Renderer Forward+.
- Câmera isométrica fixa sobre a arena (D-003).

## Controles (D-004)

| Tecla | Ação |
| --- | --- |
| Clique direito | Mover até o ponto / atacar o alvo clicado |
| A + clique esquerdo | Attack-move (ataca o inimigo mais próximo do cursor) |
| Q, W, E, R | Habilidades |
| D, F | Feitiços de invocador (Flash e outro a definir) |
| S | Parar (a confirmar) |

Os bindings ficam no Input Map do projeto, nunca hardcoded.

## Modos da v1 (D-005)

### Kiting (D-006)
- O jogador enfrenta inimigos que o perseguem e atacam.
- **Sucesso**: não tomar nenhum acerto enquanto se move e ataca (stutter-step / orb-walk).
- **Fases**: o número de inimigos sobe a cada fase, até 5.
- Fim: tomou acerto (falha da fase), venceu a última fase, ou 5 minutos.

### Farm (D-007)
- Waves de minions chegam pela lane e tomam **dano progressivo** de outros inimigos (como minions e torre adversários).
- O jogador precisa dar o último golpe (last hit) para ganhar CS.
- Fim: 5 minutos.

## Dificuldade por elo (D-010, D-011)

O jogador escolhe o elo antes da partida; a dificuldade é fixa.

| Elo | Jogador | Inimigos | Marcadores de alcance |
| --- | --- | --- | --- |
| Ferro / Bronze | Forte | Fracos, lentos | Visíveis |
| Prata / Ouro | Normal | Normais | Visíveis |
| Platina / Esmeralda / Diamante | Normal | Mais rápidos e agressivos | Só ao mirar habilidade (a confirmar) |
| Mestre / Grão-Mestre / Desafiante | Mais fraco | Fortes | Invisíveis |

Os parâmetros numéricos de cada elo vivem num único recurso de dados (`game/data/elos.tres` quando existir), nunca espalhados no código.

## Pontuação (D-009)

O resultado da partida é um elo calculado a partir de **CS/min**, **HP restante** e **tempo**. A fórmula é uma função pura testada (ver Questões abertas).

## Arte e animação (D-013, D-014, D-015)

Resumo; detalhes em [`arte.md`](arte.md). Criaturas abstratas futuristas de gosma, cristal e planta, um personagem por elemento, baixo detalhe e silhueta única. Personagens e minions em destaque, efeitos discretos mas legíveis. Animações obrigatórias. Modelados do zero no Blender via Python.

## Modos futuros (D-012)

- **Combos**: insec, skill + flash, passiva + skills.
- **Controle de wave**: freeze, waves para lutar, proteger, negar farm, recall.

## Questões abertas

Perguntar ao usuário antes de implementar; ao decidir, registre em `decisoes.md`.

1. Fórmula de elo: pesos de CS/min, HP e tempo, e como o Kiting (sem CS) é pontuado.
2. Valores por elo: velocidade de ataque, alcance, dano e velocidade dos inimigos.
3. O que conta como "acerto" no Kiting: só auto-ataque ou também projéteis/habilidades?
4. Quais elementos e quantos personagens na v1 (sugestão: 1 jogável + 2 tipos de inimigo + minions).
5. Habilidades Q/W/E/R do personagem da v1 e qual é o segundo feitiço (D/F).
6. Tecla S (parar) e atalhos de câmera (espaço para centralizar?) entram?
7. Som: entra na v1?
