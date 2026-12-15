# Contrato: animacoes mais detalhadas sem pesar (D-072)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo testador antes do codigo (D-018, D-045). O implementador nao edita os testes; se um teste parecer contradizer `docs/decisoes.md` ou for impossivel, avisa o gerente/usuario.

Decisoes: D-072 (animacoes mais detalhadas), D-014 (idle, andar, atacar, levar dano, morrer), D-042 (nomes de clipe, marcador `hit` no ataque), D-002 (performance primeiro), D-069 (W Correnteza), D-023/D-037 (acerto reinicia a fase), contrato do pre-aquecimento (`CONTRATO_preaquecimento.md`), regra de alocacao do `CONTRATO_projeteis_vfx.md`.

## Clipes disponiveis (inspecionados nos .glb)

| Modelo | Clipes hoje (duracao) | Fonte na UAL1_Standard |
| --- | --- | --- |
| `heroina` | `idle` 2,53 s, `walk` 0,97 s, `attack` 0,53 s (hit no quadro 8), `hit` 0,37 s, `death` 2,43 s, `cast_q` 1,50 s | Idle_Loop, Jog_Fwd_Loop, Spell_Simple_Shoot, Hit_Chest, Death01, Roll |
| `imp` | `idle`, `walk` 1,37 s, `attack` 1,57 s (hit no quadro 21 = fracao 0,45), `hit`, `death` | Idle_Loop, Walk_Loop, Sword_Attack, Hit_Chest, Death01 |
| `puglin` | (fora do escopo: so era usado por Wave/Farm, removidos na D-077) | - |

A biblioteca `art/vendor/quaternius/animation_library/UAL1_Standard.glb` (43 clipes) ainda tem, entre outros: `Sprint_Loop` (0,67 s), `Idle_Talking_Loop`, `Sword_Idle`, `Spell_Simple_Idle_Loop`, `Crouch_Idle_Loop`, `Hit_Head`, `Spell_Simple_Enter/Exit`. Clipes novos entram pelo pipeline do Blender (`art/blender/assets/<modelo>.py`, `CLIPS`) e saem no manifesto.

- **Obrigatorio novo**: `run` na heroina (sugestao: `Sprint_Loop`), listado em `heroina.manifest.json`.
- **Opcional**: clipes de variacao de parado (ex.: `idle_alt` = `Idle_Talking_Loop`/`Sword_Idle`) em qualquer modelo. Quem nao tiver precisa da respiracao procedural (ver (5)).
- Imp (inimigo e atirador do Kiting) nao precisa de `run` (a velocidade dele nao muda).

## Regra geral

- O `AnimationPlayer` do .glb continua tocando os clipes (`AnimationPlayer.current_animation` = estado), porque os testes antigos (`tests/arte/test_modelos_quaternius.gd`) leem isso. AnimationTree so se mantiver isso verdade (na pratica: nao usar).
- O `UnitModel` decide tudo a partir do tempo que recebe em `tick(delta)` (nada de relogio real), para os testes simularem segundos chamando `tick(DT)`.
- So visual: nada muda tempo de ataque, frame do golpe, velocidade, alcance ou colisao.

## API exigida

`UnitModel` (`res://src/core/unit_model.gd`), alem do que ja existe (`attach`, `tick`, `face`, `play_attack`, `play_hit`, `play_special`, `play_death`, `reset`, `current`, `model`, `player`):

    blend_seconds(from: StringName, to: StringName) -> float
    last_blend_seconds() -> float            # blend usado na ultima troca de clipe
    attack_phase() -> StringName             # &"" | &"windup" | &"recoil"
    attack_strike_seconds() -> float         # do ultimo play_attack ate o golpe/soltura
    hit_reaction_weight() -> float           # 0..1, reacao ao dano em curso
    idle_variants() -> PackedStringArray     # clipes de parado; o primeiro e "idle"
    breathing_amplitude() -> float           # amplitude relativa da respiracao (0 = nenhuma)

`Unit.get_model() -> UnitModel` e `Player.get_model() -> UnitModel`.

Grupos de efeitos: `footstep_dust` e `ability_glow` (Node3D dentro da arvore do modo).

## (1) Transicoes suaves

- `blend_seconds`: parado/andar/correr e parado <-> variacao de parado em **[0,15; 0,35] s**; `idle`/`walk` -> `attack` em **(0; 0,08] s** (o wind-up aparece na hora, D-042: e o que o jogador le para kitar); `attack` -> `idle`/`walk` **>= 0,12 s**; `idle`/`walk`/`attack` -> `death` **>= 0,05 s**.
- Cada troca real usa o valor da tabela: `last_blend_seconds()` logo depois da troca bate com a regra acima (rig do Imp: idle -> walk -> idle -> attack -> idle).
- Heroina: com o W ativo (D-069) andando toca `run`; sem W, `walk`. A troca walk -> run usa >= 0,15 s.

## (2) Preparacao e recuo do ataque basico

- `play_attack(S)`: `attack_phase()` = `windup` ate o golpe, `recoil` depois, `""` quando o ataque acaba (volta ao `idle`). O golpe fica em `S x fracao do marcador hit` (manifesto: `events.attack.hit / fps / duracao do clipe`), `attack_strike_seconds()` igual (+-1 frame). Recuo >= **0,10 s** e nunca passa do fim do ataque (S).
- Andar cancela o ataque visual (fase volta a `""`), como hoje cancela o clipe.
- **Inimigo do Kiting** (jogo): `windup` durante todo o windup de jogo (`KitingEnemy.ATTACK_WINDUP` = 0,25 s = 15 frames) e `recoil` no frame em que ele termina (+-1 frame); a posicao do clipe `attack` nesse frame fica a ate 0,15 s (tempo de clipe) do marcador hit. Hoje ja fica (~0,8 s x marcador 0,705 s); manter.
- **Heroina** (jogo): o tiro continua saindo no frame do ataque (D-031, jogo igual), entao a soltura e nesse frame: `attack_strike_seconds() <= 1 frame`, nenhum `windup` depois do tiro e `recoil` por >= **0,15 s** depois dele. A "preparacao" da heroina fica comprimida em <= 1 frame (padrao aceito pelo gerente).

## (3) Reacao ao levar dano

- `play_hit()` comeca a reacao no proximo `tick`: `hit_reaction_weight() > 0`, **sem trocar o clipe** (andando continua `walk`, atacando continua `attack` com a mesma fase e a mesma hora de golpe).
- Visivel: o no `Model` inclina >= **3 graus** (eixo vertical fora do prumo; a guinada do `face()` nao conta) **ou** a escala do `Model` muda >= **4%** **ou** alguma malha ganha `material_overlay` (flash). Material novo de overlay entra no pre-aquecimento (`get_prewarm_list`/`Player.get_prewarmed_materials`).
- Dura no maximo **0,35 s**: depois o peso e 0, inclinacao < 0,5 grau, sem overlay e escala dentro da faixa da respiracao (<= 3%).
- Jogo igual: inimigo perseguindo e heroina andando levando dano andam >= 95% da distancia de antes nos 10 frames seguintes.

## (4) Morte

- No frame da morte (`take_damage` que mata): a unidade sai da lista de alvos do modo (ja e assim) e **`HealthBar`, `StunMark` e `TeamRing` ficam escondidos** (o corpo nao parece vivo).
- No frame seguinte `current() == "death"`, `hit_reaction_weight() == 0` e `attack_phase() == ""` (mesmo com uma reacao em curso antes).
- `death` nao repete (`LOOP_NONE`), so ele toca no corpo e a posicao do clipe nunca volta.
- O corpo some (liberado ou escondido/devolvido a um pool) ate **duracao do `death` + 0,3 s** (hoje ~2,43 s). Vale para o inimigo corpo a corpo e o atirador do Kiting.

## (5) Variacao de parado

- `idle_variants()` nao vazio, primeiro = `"idle"`, todos existem no `AnimationPlayer`.
- Precisa de **>= 2 clipes de parado** **ou** **respiracao procedural** com `breathing_amplitude()` em **[0,005; 0,03]**, visivel como oscilacao da escala Y do no `Model` (pico a pico >= 0,005 em 12 s de parado). Respiracao so mexe na escala do `Model` (nao inclina, para nao confundir com a reacao ao dano).
- Nos primeiros **3 s** de parado o clipe e `idle` (testes antigos leem `idle`); com clipes extras, em **12 s** de parado pelo menos 2 deles tocam. Vale para heroina e Imp. Parado nunca anda.

## (6) Efeitos em pool

Kiting (heroina), checado nos testes; os outros modos usam o mesmo `HeroFx`/pool.

- **Pools pre-aquecidos**: 2 frames depois do `add_child` do modo ja existem nos nos grupos `footstep_dust` (1 a **12**) e `ability_glow` (1 a **6**), todos escondidos com a heroina parada.
- **Poeira nos passos**: andando 1,2 s, pelo menos **2** aparicoes (no escondido -> visivel), cada uma nascendo a ate **0,8 m** (chao) da heroina e a ate **0,4 m** de altura, visivel por no maximo **0,8 s**. Parada (depois de a poeira assentar), nenhuma aparicao em 1 s e tudo escondido. Duas rodadas iguais de andar nao aumentam a contagem do pool. Poeira nos inimigos e opcional (mesmo pool limitado).
- **Brilho das habilidades**: ao lancar W, F (Curar) e Q, em ate 2 frames um no `ability_glow` visivel a ate **1,2 m** dela, com geometria emissiva (energia >= **1,5**, mesma leitura de material do D-073), escondido de novo em ate **1,0 s**. O anel do W e o buff do R continuam a parte. Duas rodadas iguais nao aumentam o pool.
- **Pre-aquecimento**: todo material visto nesses nos (override, overlay, override de superficie, material da malha/`PrimitiveMesh`, draw pass de particulas) esta em `get_prewarm_list()`, em `Player.get_prewarmed_materials()` ou ja visivel no `add_child`. `process_material` de `GPUParticles3D` precisa estar num `GPUParticles3D` visivel no `add_child`.

## (7) Performance

- **Sem alocacao por frame (estrutural)**: em `unit_model.gd`, `hero_fx.gd`, `anim_fx.gd` (se criar) e nos scripts dos nos de `footstep_dust`/`ability_glow`, funcoes com nome comecando em `_process`, `_physics_process`, `tick`, `_tick`, `update`, `_update`, `follow`, `_follow`, `advance`, `_advance` ou `_play` nao contem `.new(`, `.duplicate(`, `.instantiate(`, `load(` (`preload` pode), `Array(`/`Packed*Array(`, `.append(`, `.push_back(`, `.push_front(`, `.insert(`, `.resize(` nem `= []`/`= {}` (mesma regex de `test_projeteis_sem_alocacao.gd`). Revisao (rl-verificador): conferir helpers com outros nomes chamados delas.
- **Dinamico**: 12 modelos Imp andando, atacando e levando dano, e a heroina andando com poeira, nao mudam `Performance.OBJECT_COUNT` em 30 frames depois de 60 de aquecimento.
- **Orcamento renderizado** (`scripts/perf-budget.json`, nao e teste GUT):

      .\scripts\perf.ps1 -Name animacoes -Scene res://tests/perf/perf_animacoes.tscn -Seconds 12

  Kiting (ouro; D-077 deixou so Kiting e Reflexo) com 25 inimigos animados (Imp, 1 em cada 5 atirador) num anel em volta da heroina, que fica invulneravel (o acerto nao reinicia a fase): perseguem, preparam e golpeiam, levam dano e morrem; a heroina anda em zigue-zague (poeira), ataca o mais perto a cada 3 s e lanca W/Curar em rodizio (brilho). Precisa imprimir `PERF OK`. Conferir tambem `.\scripts\perf.ps1` (smoke, `-Stress 25`) e `perf_efeitos_kiting.tscn`.
  Referencia antes do D-072 (main f148928 + estes testes, area invisivel, 1920x1080, 25 inimigos): `PERF OK` fps_avg=339, p50=3,03 ms, p99=4,55 ms, max=6,45 ms, draws_max=141. Alem do orcamento, uma piora grande em relacao a isso (ex.: p99 dobrando ou draws > 200) vai para o gerente olhar.

## (8) Jogo igual

`tests/guardrails/test_animacoes_jogabilidade.gd` (ja verde, tem que continuar): cadencia dos tiros da heroina = `attack_cooldown` (+-1 frame), golpe do inimigo do Kiting `ATTACK_WINDUP` depois do inicio da preparacao (+-1 frame), velocidade da heroina = `current_move_speed()` (com e sem W, +-2%). Continuam verdes sem mudanca: `tests/arte/test_modelos_quaternius.gd`, `tests/guardrails/test_projeteis_tempo.gd`, `tests/guardrails/test_assets.gd` e todos os testes de kiting, kit, reflexo e perf.

## Testes

| Arquivo | O que trava |
| --- | --- |
| `tests/arte/test_animacoes_blend.gd` | API nova; (1) tabela de blend e trocas reais; `run` com W; (5) variacao de parado |
| `tests/arte/test_animacoes_ataque.gd` | (2) fases do ataque (rig Imp), andar cancela, golpe do inimigo no fim do windup, soltura e recuo da heroina |
| `tests/arte/test_animacoes_reacao_morte.gd` | (3) reacao por cima do andar/ataque e sem frear; (4) morte do inimigo e do atirador do Kiting |
| `tests/visual/test_animacoes_fx.gd` | (6) pools, poeira, brilho, pre-aquecimento |
| `tests/perf/test_animacoes_sem_alocacao.gd` | (7) estrutural e Objects estaveis |
| `tests/guardrails/test_animacoes_jogabilidade.gd` | (8) jogo igual (guarda, ja verde) |
| `tests/perf/perf_animacoes.tscn` | cenario de perf renderizado (25+ unidades) |

Apoio: `tests/_support/animacoes.gd` (rig, limites, `tick_frames` que espera exatamente n frames de fisica).

Rodar: `.\scripts\test.ps1 -Filter animacoes`

## Decisoes do gerente (respostas aceitas como padrao)

1. **Preparacao da heroina**: o tiro dela sai no frame do ataque (D-031). Uma preparacao visivel antes do tiro mudaria o tempo do ataque (como o "windup" do LoL). O contrato mantem o jogo igual: a preparacao dela fica em <= 1 frame e o detalhe vem do recuo. Aceito pelo gerente. Preparacao real na heroina seria decisao nova.
2. **Barra de vida no corpo**: o contrato esconde `HealthBar`/`StunMark` no frame da morte (hoje a barra fica sobre o corpo durante o `death`). Aceito.
3. **Duracao do corpo**: o `death` tem 2,43 s; o contrato aceita ate a duracao do clipe + 0,3 s. Aceito (~clipe + 0,3 s).
4. **Poeira em inimigos**: opcional; com 25 unidades o pool de 12 nos limita. Exigida so na heroina (aceito).
