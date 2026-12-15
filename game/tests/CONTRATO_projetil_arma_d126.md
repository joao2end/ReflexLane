# Contrato: projetil sai da ponta da arma e e diferente por arma (D-126)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-126**, D-093/D-116 (armas, ids, `equip_weapon`, `select_weapon`), D-118 (chama base `hero_flame`, regra dos 3 dB), D-120 (modelo na mao, osso `hand_r`, `data/modelos_itens.tres`), D-080 (sons da heroina afinados, na hora do comando), D-073 (visual dos projeteis), D-002 (pool, sem alocacao por quadro).

Rodar: `.\scripts\test.ps1 -Filter d126` (os tres arquivos abaixo).

| Arquivo | O que prova |
| --- | --- |
| `tests/arsenal/test_boca_arma_d126.gd` | secao 1: ponto "boca" |
| `tests/arsenal/test_projetil_por_arma_d126.gd` | secao 2: visual, rastro, impacto, pool, pre-aquecimento |
| `tests/som/test_som_por_arma_d126.gd` | secao 3: um evento de som por arma |
| `tests/_support/arma_d126.gd` | apoio (nao e teste) |

## 0. Armas da D-116 (Disco, Orbe, Lanca)

Os ids `disco_bumerangue`, `orbe_ricochete` e `lanca_geada` ja existem em `modelos_itens.tres` (D-120), entao os **testes de dados** deles (muzzle, estilo, evento de som, arquivos e creditos) valem ja. Os **testes de comportamento** deles (disparar, ver o visual, ouvir o evento) precisam equipar a arma, e so a D-116 cria os itens: ate la falham com a mensagem "D-116 ainda nao entrou ... (vermelho esperado)". Isso e aceito: a D-126 sozinha deixa verdes os testes de `jato_agua`, `arco_longo`, `besta_rapida`, `canhao_mare` (e os agregados `_nas_armas_de_hoje`); os `_nas_7_armas` e os 3 individuais ficam vermelhos ate a D-116. `padrao` (id da arma padrao antes da D-116) e alias de `jato_agua` em tudo.

## 1. Ponto "boca" (muzzle)

Dados, em cada entrada de `weapons` de `res://data/modelos_itens.tres` (inclusive `padrao`, igual a `jato_agua`): **`muzzle: Vector3`**, no espaco local do modelo da arma (o do `.glb`, antes de `scale/offset/rotation_deg` da entrada), dentro da caixa do modelo com folga de 0,15 m (a ponta da arma, nao um ponto qualquer).

Cena: cada modelo do pool do `ArmaNaMao` (D-120) ganha um `Node3D` filho chamado **`Boca`** com `position = muzzle`, criado junto do pool (nada novo na troca de arma). Como o `ArmaNaMao` fica no `BoneAttachment3D` do `hand_r`, a boca segue a mao e a animacao.

Disparo: o projetil do ataque basico nasce na posicao global da `Boca` do modelo equipado, a no maximo **0,15 m** dela (3D, altura inclusive; o voo ate o alvo continua indo ao corpo do alvo, 1 m acima do chao). Nao nasce mais no centro do corpo (`MUZZLE_OFFSET`/`FLIGHT_HEIGHT` do ponto de saida saem de `HeroFx._launch`). Medida: no 1o quadro em que o tiro e visivel (o `physics_frame` acorda antes do processamento dos nos, entao o tiro esta no ponto de saida).

**Alvo, velocidade e tempo de ataque nao mudam**: o 1o tiro sai ate 3 quadros apos `command_attack`; intervalo entre ataques = `get_attack_interval()` (+-1 quadro); voo na velocidade `get_attack_projectile_speed()`, acerto no quadro da conta a partir da posicao de saida observada (+-1 quadro). Nota: como o ponto de saida muda, a duracao do voo muda junto com a distancia (a velocidade e que nao muda); a guarda `tests/guardrails/test_projeteis_tempo.gd` ja conta a partir da posicao observada e segue verde sem mudanca.

## 2. Projetil por arma

Dados, em cada entrada de `weapons`: **`projectile: String`** (id do estilo). Tabela fixa:

| Arma | estilo | forma do nucleo | rastro | impacto |
| --- | --- | --- | --- | --- |
| `jato_agua` (e `padrao`) | `jato` | `gota` | `agua` | `respingo` |
| `arco_longo` | `flecha` | `flecha` | `fino` | `cravada` |
| `besta_rapida` | `virote` | `virote` | `curto` | `faisca` |
| `canhao_mare` | `bola` | `bola` | `pesado` | `area` (respingo em area: `SplashFx` visivel) |
| `disco_bumerangue` | `disco` | `disco` | `giro` | `corte` |
| `orbe_ricochete` | `orbe` | `esfera` | `violeta` | `salto` |
| `lanca_geada` | `gelo` | `lasca` | `frio` | `estilhaco` |

API dos nos (metodo **ou** meta de mesmo nome, o teste aceita qualquer um):

- No `projectile_vfx` em voo (grupo existente): `get_style_id()`/meta `estilo`, `get_shape_id()`/`forma`, `get_trail_id()`/`rastro`, `get_spin_rate() -> float` (rad/s)/`giro`, `get_accent_color() -> Color`/`acento`; mais o `get_team()`, `get_core()`, `get_trail()`, `get_trail_points()` de sempre (D-073).
- No `projectile_impact` visivel: `get_style_id()`/`estilo` e `get_impact_id()`/`impacto`.

Regras:

- Todo projetil da heroina continua `get_team() == "hero"`, nucleo emissivo (energia >= 2, saturacao >= 0,3) com **matiz entre 165 e 215 graus** (a familia da agua, #2fd6c8) e a >= 60 graus de todo projetil inimigo (`ProjectileVfx.color_of` dos estilos `STYLE_FLAME/VOID/POKE/STUN/GOO`). Por isso o violeta do Orbe e o frio da Lanca vao no **acento** (`get_accent_color()`): Orbe com matiz 255..310; Lanca 170..250 com valor >= 0,7. O Disco tem `get_spin_rate() > 0,5`.
- Os 7 visuais sao distintos de verdade: assinatura (forma, rastro, parametros dos materiais do nucleo e do rastro, escala, classes) diferente, material do nucleo e do rastro **proprio de cada estilo** (compartilhado entre os disparos do mesmo estilo), impacto diferente.
- Rastro e nucleo valem as regras da D-073 (<= 32 pontos, <= 5 m, particulas em coordenadas de mundo, <= 64).
- Pool (D-002): disparos repetidos de todas as armas, em 3 rodadas, nao criam nos depois do aquecimento (`OBJECT_NODE_COUNT`, nos de `projectile_vfx` e `projectile_impact` iguais nas rodadas 2 e 3; <= 8 impactos); o mesmo material do nucleo em todo disparo do estilo.
- Todo material, e shader de particulas, do voo e do impacto de cada arma esta pre-aquecido (na lista do modo, em `Player.get_prewarmed_materials()` ou visivel no `add_child`), como na D-073.
- D-116 (etapa B): o Orbe, ao saltar, continua mostrando visual do estilo `orbe` em cada salto (teste vermelho ate a D-116). O ataque fortalecido pelo Q segue > 1,2x o normal em cada estilo (guarda existente `test_bug3_ataque_fortalecido_pelo_q_tem_projetil_maior`, arma padrao).

## 3. Som por arma

- Evento **`hero_shot_<id>`** para cada uma das 7 armas (`hero_shot_jato_agua`, `hero_shot_arco_longo`, ...), mapeado em `sons.tres`, arquivo proprio em `assets/sons/` (md5 diferente entre si, de `hero_flame.wav` e dos inimigos). `hero_shot` continua mapeado (a chama base, D-118) mas o disparo da heroina nao o toca mais.
- Construido sobre a base: a linha de `CREDITOS.md` de cada arquivo cita `art/sons/gerar_efeitos.py`, o texto `LEGIT Audio — Fire Staff Sound Effects (OpenGameArt)`, `CC0`, **as mesmas gravacoes-base de `hero_flame.wav`** e pelo menos uma gravacao extra (a camada da arma, de qualquer pacote em `art/vendor/`, que existe la e aparece no script); o conjunto de camadas extras e diferente em cada arma; o gerador monta o arquivo.
- `SfxBank.max_seconds[hero_shot_<id>]` entre 0,12 s e uma batida (`60 / bpm`); o arquivo dura de 0,05 s ate esse valor.
- Pelo menos **3 dB abaixo** de `enemy_shot`, `goo_throw` e `stun_shot`: volume do banco, nivel ativo (arquivo + banco) e pico. Pico do arquivo entre -6 e -1 dBFS; volume efetivo entre -20 e 0 dB; audivel (pico + banco - 1,5 dB >= -25 dBFS, como no teste de audibilidade).
- Afinados na trilha (`Sfx.tuned_events()` inclui os 7; os inimigos continuam fora).
- O evento tocado e o da arma equipada: um `hero_shot_<arma>` por projetil lancado, nenhum outro evento de disparo da heroina, logado ate 3 quadros apos o comando (sem esperar a batida), com `semitones` e `pitch_scale = 2^(s/12)`. Trocar de arma troca o evento no ataque seguinte. Sincronia dos tiros inimigos com a musica: nao muda.
- Os testes gerais de som existentes valem para os arquivos novos (nivel por categoria, residuo espectral, PCM 16 bits, < 15 MB).

## 4. Testes travados que mudaram

- `tests/som/test_sfx_cobertura.gd`: `test_disparo_do_heroi_toca_hero_shot_um_por_projetil` e `test_e_nao_toca_hero_shot` contavam o evento `hero_shot`; passam a contar qualquer `hero_shot*` (`_count_shots()`), porque o disparo agora toca `hero_shot_<arma>` (a padrao, `hero_shot_jato_agua`). Motivo: D-126 (som por arma). A regra "um por projetil lancado" e "o E nao toca" continua igual.
- `tests/som/test_efeitos_naturais.gd::_check_legit_sources`: as gravacoes citadas numa linha com a marca da LEGIT podem existir na pasta da LEGIT **ou** no Kenney (camada propria da arma), com pelo menos uma da LEGIT (a base). Motivo: a D-126 pede a chama base mais uma camada propria, e a camada pode vir de outro pacote CC0 ja no repositorio.
- Nenhum teste travado assume o ponto de saida no centro do corpo (`test_projeteis_tempo` conta a partir da posicao observada) nem um unico estilo para a heroina (`test_projeteis_vfx`, `_impacto`, `_pool` usam a arma padrao, que continua valida).
