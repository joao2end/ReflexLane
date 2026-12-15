# Contrato: nevoa de guerra (Kiting e Reflexo)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-075** (fora da visao da heroina, nevoa; inimigos fora da visao nao sao desenhados; raio de visao em dados), **D-078** (refina a D-075: borda bem mais gradual, area fora da visao vira uma penumbra mais clara que escurece e dessatura, nevoa tambem no Reflexo com os avisos dos perigos por cima), D-077 (so Kiting e Reflexo existem), D-064 (todo perigo do Reflexo escapavel), D-074 (mapa exploravel, `TerrainMap`), D-002 (performance), D-023/D-037 (reinicio de fase), D-030 (atirador e projeteis).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/kiting/test_nevoa_guerra.gd` | Raio em dados (todo elo), nevoa usando o raio do elo da partida, no e textura, um desenho, cobertura do mapa, montada uma vez, claro perto / penumbra completa longe, **borda em rampa larga e gradual (D-078)**, paredes e obstaculos tapando a visao, inimigo e barra de vida escondidos fora da visao, inimigo escondido continua perseguindo e acerta, projetil inimigo na nevoa escondido e voando, taxa de atualizacao limitada, sem alocacao (estrutural + contagem de Objects), custo de uma atualizacao, **aparencia em dados (`res://data/nevoa.tres`) e usada pelo material (D-078)**, **nevoa no Reflexo (D-078)**, **avisos dos perigos do Reflexo desenhados depois da nevoa (D-078)**. |

Rodar: `.\scripts\test.ps1 -Filter test_nevoa_guerra`. Os outros testes continuam verdes. O antigo `test_reflexo_nao_tem_nevoa` foi substituido (D-078 poe a nevoa no Reflexo).

## Dados

- **`EloParams.vision_radius: float`** (m), preenchido para todo elo em `res://data/elos.tres`.
  - Em **[10, 16] m** em todo elo e **>= `player_attack_range` + 3** e **>= `ranged_attack_range` + 3**.
  - O Reflexo usa o **mesmo** `vision_radius` do elo da partida (`Difficulty.params(elo)`).
- **D-078: `res://data/nevoa.tres`**, recurso com o script **`res://src/core/fog_params.gd`** (`class_name FogParams`, `extends Resource`), aparencia da nevoa nos dois modos:

  | Campo | Tipo | Faixa testada | Uniform do shader (mesmo valor) |
  | --- | --- | --- | --- |
  | `edge_width` | float (m) | [6, 8] — largura total da rampa da borda, centrada no raio | (usado na CPU, na densidade) |
  | `blur_texels` | float | [2, 6] — desfoque do shader | `blur_texels` |
  | `max_opacity` | float | [0,45; 0,70] — o quanto a penumbra completa cobre a cena (nunca preto) | `max_alpha` |
  | `desaturation` | float | [0,3; 1,0] — o quanto a penumbra tira a cor da cena | `desaturation` |
  | `tint` | Color | maior canal >= 0,08 e luminancia <= 0,4 (escura, mas nao preta) | `fog_tint` |

  O material da nevoa (o `ShaderMaterial` do unico desenho) tem esses uniforms com os valores de `nevoa.tres` (tolerancia 0,001; cor por `is_equal_approx`), no Kiting e no Reflexo. Sugestao de valores: `edge_width` 7, `blur_texels` 3, `max_opacity` 0,6, `desaturation` 0,7, `tint` azul-acinzentado escuro (~0,10; 0,13; 0,20).

## Nevoa: `res://src/core/fog_of_war.gd` (`class_name FogOfWar`, `extends Node3D`)

- Criada **uma vez** no `_ready` do modo, como **filho direto** do modo chamado **`FogOfWar`**, **fora de `Arena3D`**. No Kiting, o reinicio de fase nao recria o no nem a textura.
- **Kiting e Reflexo** tem **`get_fog() -> FogOfWar`**. Uma unica nevoa por modo.
- API exigida:
  - `const UPDATE_HZ: float` em **[10, 20]**.
  - `vision_radius: float` = `EloParams.vision_radius` do elo da partida.
  - `update_count: int` — soma 1 a cada atualizacao da textura (automatica ou por `refresh()`).
  - `refresh() -> void` — atualiza **agora** (textura e, no Kiting, visibilidade dos inimigos e projeteis inimigos), a partir da posicao atual da heroina.
  - `is_point_visible(x: float, z: float) -> bool` — visao logica (regra abaixo).
  - `get_density(x: float, z: float) -> float` — densidade **normalizada** da nevoa no ponto, **lida da mesma imagem enviada para a textura**: 0 = claro, 1 = penumbra completa. O quanto a penumbra escurece na tela vem de `FogParams.max_opacity` (D-078), nao da densidade.
  - `get_fog_texture() -> Texture2D` — a textura que o desenho usa.
- Atualizacao automatica a no maximo `UPDATE_HZ` por segundo. Andando, **>= 5 e <= UPDATE_HZ + 1** atualizacoes por segundo; depois de um salto da heroina (`reset_to`) a nevoa abre no destino em ate `ceil(60 / UPDATE_HZ) + 2` frames de fisica, sem `refresh()` manual.

### Regra de visao (logica, inalterada)

Um ponto `P` (x, z) e visivel se `distancia_xz(heroina, P) <= vision_radius` **e** o segmento no chao heroina -> `P` nao atravessa nenhuma **celula bloqueada** do `TerrainMap` (no Reflexo: o mapa da arena montada; arena sem obstaculos = so o raio). Plataformas e rampas nao tapam. A regra logica nao muda com a borda gradual: o teste do inimigo usa folga de 1,5 m em volta do raio.

### Densidade (o que se ve) — D-078

- Perto: na clareira central, a **<= raio - 4 m**: densidade **<= 0,15** e visivel.
- Longe: em todo o mapa, a **>= raio + 4 m**: densidade **>= 0,9** (penumbra completa) e nao visivel.
- **Rampa gradual** (teste por raios na clareira do Kiting, amostras a cada 0,5 m saindo da heroina, sem obstaculo no caminho):
  - a densidade **nunca diminui** saindo da heroina (folga 0,02);
  - **sobe no maximo 0,4 por metro** (nenhum degrau);
  - a transicao, da primeira amostra > 0,05 ate a primeira >= 0,95, ocupa **>= 4 m**;
  - **no raio**, a densidade fica em **[0,2; 0,8]** (a rampa e centrada no raio).
  - Com `edge_width` em [6, 8] e uma rampa suave (ex.: `smoothstep(raio - w/2, raio + w/2, d)`) tudo isso fecha; a antiga borda de 2 m (`EDGE` 1,0) falha.
- Atras de um obstaculo (heroina a 4 m do centro de uma celula bloqueada, alvo 4 m depois): `is_point_visible` false e densidade **>= 0,5** (sombra pode ser macia). Onde a heroina esta: <= 0,15.
- **Sem memoria de explorado**: fora da visao e sempre a mesma penumbra.

### Desenho e orcamento (D-002)

- Exatamente **1 `GeometryInstance3D`** sob `FogOfWar`: um `MeshInstance3D`, malha com **1 superficie**, `cast_shadow` desligado, visivel.
- O material usa a textura de `get_fog_texture()` (`ShaderMaterial` com um uniform cujo valor e essa textura) e os uniforms de `FogParams` (tabela acima).
- Textura **<= 128 x 128**, texel **<= 1 m** do mapa.
- O AABB global do desenho cobre o mapa em XZ (+-0,5 m): no Kiting `get_map_bounds()`; no Reflexo a arena `Rect2(-ARENA_SIZE / 2, ARENA_SIZE)` (constante `ARENA_SIZE` do script do modo).
- Nenhuma luz dentro da nevoa.
- **Sem alocacao**: no `fog_of_war.gd`, as funcoes que comecam com `_process`, `_physics_process`, `tick`, `_tick`, `update`, `_update`, `refresh`, `_refresh` nao podem conter `.new(`, `.duplicate`, `.instantiate(`, `load(` (preload ok), construtor de `Array`/`Packed*Array`, `.append(`, `.push_back(`, `.push_front(`, `.insert(`, `.resize(`, literais `[]`/`{}`, `Image.create`, `.get_image(`. 60 chamadas de `refresh()` seguidas nao mudam `Performance.OBJECT_COUNT`.
- **Custo**: `refresh()` em media **<= 3 ms** (20 chamadas em posicoes diferentes, headless), no Kiting e no Reflexo.
- Perf (o gerente roda antes de juntar; limites de `scripts/perf-budget.json`):
  ```powershell
  .\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15
  ```
  e o cenario de perf do Reflexo existente.

## Kiting: unidades e projeteis (inalterado)

- **Inimigos** (filhos de `Enemies`): depois de cada atualizacao, `visible = false` fora da visao e `true` dentro (barra de vida e aviso do atirador somem junto).
- **Jogabilidade nao muda**: inimigo escondido continua andando, perseguindo e atacando.
- **Projeteis inimigos em voo** so aparecem dentro da visao; escondidos, continuam voando e acertando.
- A heroina **sempre** aparece. Projeteis e efeitos da heroina nao sao escondidos.

## Reflexo — D-078

- `FogOfWar` filho direto do modo, script `fog_of_war.gd`, fora de `Arena3D`, `get_fog()` devolve ele; `vision_radius` = `EloParams.vision_radius` do elo.
- **A nevoa nao esconde nada no Reflexo**: os perigos (`get_active_skills()`, filhos de `Skills`) continuam `is_visible_in_tree()` mesmo longe da heroina, na penumbra completa.
- **Avisos por cima da nevoa** (propriedade testada): as partes de aviso visiveis de cada perigo durante o aviso — nos chamados `AreaLine`, `FillLine`, `EdgeLeft`, `EdgeRight`, `AreaDisc`, `FillDisc`, `Ring`, `WaveEdge`, `ConeArea`, `ConeFill`, `ConeEdge`, e `Area`/`Fill`/`Core` do leque — tem material (`material_override` ou da superficie) **transparente** (`BaseMaterial3D.transparency != TRANSPARENCY_DISABLED`, ou `ShaderMaterial`) com **`render_priority` maior que o `render_priority` do material da nevoa**. Assim eles sao desenhados depois da nevoa e nao sao escurecidos por ela. Cada tipo de `ReflexoSkill.TYPES` mostra pelo menos uma dessas partes logo depois do `fire_skill`.
  - Consequencia: a nevoa nao pode mais usar `RENDER_PRIORITY_MAX`; sugestao: nevoa com prioridade baixa-media (ex.: 100) e materiais de aviso compartilhados com uma prioridade acima (ex.: 110). Vale nos dois modos (os materiais sao os mesmos).
- Os corpos dos perigos (`Projectile`, `Charge`, `Bubble`, `Orb`, `OrbCore`, `Dart`, `Blade`, `Wave`, efeitos `Vfx*`) podem ficar na penumbra (nao testado).

## D-115 (mundo aberto)

O Kiting virou um mundo aberto gerado por semente e montado por blocos ativos. O que mudou neste contrato e nos testes dele esta em `tests/CONTRATO_mundo_aberto.md` (secao "Testes travados ajustados").
