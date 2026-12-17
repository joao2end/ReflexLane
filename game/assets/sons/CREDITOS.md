# Créditos dos sons

Os sons de fogo (`hero_flame`, `enemy_shot`, `goo_throw`, `stun_shot`, D-118) vêm do pacote
**LEGIT Audio — Fire Staff Sound Effects (OpenGameArt)**, licença **CC0**, guardado em
`art/vendor/legit_audio_fire_staff/` (trechos em Ogg Vorbis mono; nota de licença e sha256 lá).
Todos os outros sons desta pasta vêm de gravações dos pacotes de áudio da **Kenney** (www.kenney.nl),
licença **CC0 1.0** (domínio público, sem atribuição obrigatória). Os pacotes originais, com o
`License.txt` de cada um, ficam em `art/vendor/kenney/` (D-058).

Desde a D-087, cada arquivo é montado pelo script versionado `art/sons/gerar_efeitos.py` a partir
das gravações citadas na sua linha, tratadas com o FFmpeg: camadas (transiente real + corpo
real), EQ suave, compressão leve, cauda curta de sala (convolução), nível casado por categoria
e pico entre -6 e -1 dBFS. Os `hero_*.wav` continuam elementos suaves de bateria eletrônica
afinados em Dó (D-080/D-081). Rode `python art/sons/gerar_efeitos.py` para refazê-los.

| Arquivo | Evento | Origem (script + pacote Kenney / gravações) | Licença |
| --- | --- | --- | --- |
| `player_hit.wav` | jogador leva acerto | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `impactPunch_heavy_002.ogg`, `impactPunch_medium_000.ogg` | CC0 |
| `phase_start.wav` | início de fase do Kiting | `art/sons/gerar_efeitos.py` + Kenney Interface Sounds / `maximize_006.ogg`, `click_002.ogg` | CC0 |
| `phase_cleared.wav` | fase do Kiting limpa | `art/sons/gerar_efeitos.py` + Kenney Interface Sounds / `confirmation_002.ogg`, `glass_002.ogg` | CC0 |
| `match_end.wav` | fim da partida | `art/sons/gerar_efeitos.py` + Kenney Interface Sounds / `confirmation_004.ogg`, `bong_001.ogg` | CC0 |
| `enemy_shot.wav` | atirador do Kiting dispara (fogo áspero, D-118) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_06.ogg`, `fire_staff_20.ogg` | CC0 |
| `ui_click.wav` | clique em botão de tela | `art/sons/gerar_efeitos.py` + Kenney Interface Sounds / `click_001.ogg`, `tick_001.ogg` | CC0 |
| `hero_rim.wav` | ataque básico (rimshot suave) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `impactGeneric_light_000.ogg`, `impactPlate_light_000.ogg` | CC0 |
| `hero_flame.wav` | projétil do herói sai (chama lançada, suave, D-118) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_11.ogg`, `fire_staff_03.ogg` | CC0 |
| `hero_shot_jato_agua.wav` | disparo da heroína com a arma Jato d'Água: chama + gota d'água (D-126) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_11.ogg`, `fire_staff_03.ogg` (a chama base de `hero_flame`) + camada da arma: Kenney Interface Sounds / `drop_002.ogg` | CC0 |
| `hero_shot_arco_longo.wav` | disparo da heroína com a arma Arco Longo: chama + corda e assobio (D-126) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_11.ogg`, `fire_staff_03.ogg` (a chama base de `hero_flame`) + camada da arma: Kenney RPG Audio / `knifeSlice.ogg` + Kenney Impact Sounds / `impactWood_light_002.ogg` | CC0 |
| `hero_shot_besta_rapida.wav` | disparo da heroína com a arma Besta Rápida: chama curta + trava metálica (D-126) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_11.ogg`, `fire_staff_03.ogg` (a chama base de `hero_flame`) + camada da arma: Kenney RPG Audio / `metalClick.ogg`, `drawKnife3.ogg` | CC0 |
| `hero_shot_canhao_mare.wav` | disparo da heroína com a arma Canhão da Maré: chama grave + baque (D-126) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_11.ogg`, `fire_staff_03.ogg` (a chama base de `hero_flame`) + camada da arma: Kenney Impact Sounds / `impactPunch_heavy_001.ogg`, `impactSoft_heavy_000.ogg` | CC0 |
| `hero_shot_disco_bumerangue.wav` | disparo da heroína com a arma Disco Bumerangue: chama + giro cortante (D-126) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_11.ogg`, `fire_staff_03.ogg` (a chama base de `hero_flame`) + camada da arma: Kenney RPG Audio / `knifeSlice2.ogg` + Kenney Sci-fi Sounds / `engineCircular_001.ogg` | CC0 |
| `hero_shot_orbe_ricochete.wav` | disparo da heroína com a arma Orbe Ricochete: chama + cristal vibrando (D-126) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_11.ogg`, `fire_staff_03.ogg` (a chama base de `hero_flame`) + camada da arma: Kenney Interface Sounds / `glass_004.ogg` + Kenney Sci-fi Sounds / `forceField_001.ogg` | CC0 |
| `hero_shot_lanca_geada.wav` | disparo da heroína com a arma Lança de Geada: chama + gelo estalando (D-126) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_11.ogg`, `fire_staff_03.ogg` (a chama base de `hero_flame`) + camada da arma: Kenney Impact Sounds / `impactGlass_light_002.ogg`, `footstep_snow_001.ogg` | CC0 |
| `hero_clap.wav` | Q (palma suave) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `footstep_concrete_000.ogg`, `footstep_concrete_001.ogg` + Kenney RPG Audio / `bookClose.ogg` | CC0 |
| `hero_brush.wav` | avanço do Q (vassourinha) | `art/sons/gerar_efeitos.py` + Kenney RPG Audio / `cloth4.ogg`, `cloth2.ogg` | CC0 |
| `hero_shaker.wav` | W (shaker que cresce) | `art/sons/gerar_efeitos.py` + Kenney RPG Audio / `handleCoins.ogg`, `handleCoins2.ogg` | CC0 |
| `hero_tom.wav` | E (tom eletrônico) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `impactGeneric_light_001.ogg`, `impactPlank_medium_000.ogg`, `impactPunch_medium_000.ogg` | CC0 |
| `hero_crash.wav` | R (prato invertido suave) | `art/sons/gerar_efeitos.py` + Kenney Sci-fi Sounds / `impactMetal_000.ogg` + Kenney Impact Sounds / `impactGlass_heavy_000.ogg`, `impactMetal_light_001.ogg` | CC0 |
| `hero_zap.wav` | Flash (D) (tom curto com zap) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `impactGeneric_light_000.ogg` + Kenney Sci-fi Sounds / `forceField_000.ogg`, `laserSmall_000.ogg` | CC0 |
| `hero_bell.wav` | Curar (F) (sino suave) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `impactBell_heavy_000.ogg` + Kenney Interface Sounds / `glass_001.ogg` | CC0 |
| `pickup_weapon.wav` | Kiting: pega uma arma do mapa (D-093) | `art/sons/gerar_efeitos.py` + Kenney RPG Audio / `metalLatch.ogg`, `drawKnife1.ogg` | CC0 |
| `pickup_buff.wav` | Kiting: pega um aprimoramento do mapa (D-093) | `art/sons/gerar_efeitos.py` + Kenney Interface Sounds / `pluck_002.ogg`, `glass_003.ogg` | CC0 |
| `goo_throw.wav` | Kiting: Gosmento lança a gosma (fogo grave e áspero, D-118) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_09.ogg`, `fire_staff_07.ogg` | CC0 |
| `goo_splat.wav` | Kiting: a gosma cai e vira poça (D-105) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `impactSoft_medium_001.ogg` + Kenney Sci-fi Sounds / `slime_000.ogg` | CC0 |
| `stun_shot.wav` | Kiting: Atordoador dispara o projétil atordoante (fogo agudo e áspero, D-118) | `art/sons/gerar_efeitos.py` + LEGIT Audio — Fire Staff Sound Effects (OpenGameArt) / `fire_staff_08.ogg`, `fire_staff_13.ogg` | CC0 |
| `player_stunned.wav` | Kiting: a heroína fica atordoada (D-105) | `art/sons/gerar_efeitos.py` + Kenney Interface Sounds / `glitch_002.ogg` + Kenney Impact Sounds / `impactBell_heavy_002.ogg` | CC0 |
| `e_shield_block.wav` | Kiting: o Escudo da Maré (E) bloqueia um projétil (D-105) | `art/sons/gerar_efeitos.py` + Kenney Interface Sounds / `drop_003.ogg` + Kenney Impact Sounds / `impactGlass_medium_001.ogg` | CC0 |
| `step_stone_1.wav` | passo da heroína no Kiting, chão de pedra/laje (D-118) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `footstep_concrete_000.ogg` | CC0 |
| `step_stone_2.wav` | passo da heroína no Kiting, chão de pedra/laje (D-118) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `footstep_concrete_001.ogg` | CC0 |
| `step_stone_3.wav` | passo da heroína no Kiting, chão de pedra/laje (D-118) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `footstep_concrete_002.ogg` | CC0 |
| `step_stone_4.wav` | passo da heroína no Kiting, chão de pedra/laje (D-118) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `footstep_concrete_003.ogg` | CC0 |
| `step_grass_1.wav` | passo da heroína no Kiting, chão de grama/terra (D-118) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `footstep_grass_000.ogg` | CC0 |
| `step_grass_2.wav` | passo da heroína no Kiting, chão de grama/terra (D-118) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `footstep_grass_001.ogg` | CC0 |
| `step_grass_3.wav` | passo da heroína no Kiting, chão de grama/terra (D-118) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `footstep_grass_002.ogg` | CC0 |
| `step_grass_4.wav` | passo da heroína no Kiting, chão de grama/terra (D-118) | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `footstep_grass_003.ogg` | CC0 |
| `boss_arrive.wav` | Kiting: um chefe entra em campo (D-134), mais baixo que o tiro inimigo | `art/sons/gerar_efeitos.py` + Kenney Impact Sounds / `impactPunch_heavy_000.ogg`, `impactBell_heavy_001.ogg` + Kenney Sci-fi Sounds / `lowFrequency_explosion_000.ogg` | CC0 |
