# Contrato: nevoa de guerra no Kiting

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-075** (fora da visao da heroina, nevoa escura; inimigos fora da visao nao sao desenhados; raio de visao em dados; Reflexo sem nevoa), **D-077** (a nevoa vale so no Kiting), D-074 (mapa exploravel, `TerrainMap`), D-002 (performance), D-023/D-037 (reinicio de fase), D-030 (atirador e projeteis).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/kiting/test_nevoa_guerra.gd` | Raio em dados (todo elo), nevoa usando o raio do elo da partida, no e textura, um desenho, cobertura do mapa, montada uma vez, claro dentro / escuro fora do raio, paredes e obstaculos tapando a visao, inimigo e barra de vida escondidos fora da visao, inimigo escondido continua perseguindo e acerta (guarda de jogabilidade), projetil inimigo na nevoa escondido e voando, taxa de atualizacao limitada, sem alocacao (estrutural + contagem de Objects), custo de uma atualizacao, Reflexo sem nevoa. |

Rodar: `.\scripts\test.ps1 -Filter test_nevoa_guerra`. Os testes antigos do Kiting (`-Filter kiting`) continuam verdes. `test_reflexo_nao_tem_nevoa` ja passa hoje (guarda).

## Dados

- **`EloParams.vision_radius: float`** (m), preenchido para todo elo em `res://data/elos.tres` (grupo sugerido "Vision").
  - Em **[10, 16] m** em todo elo (a nevoa aparece na tela, `CAMERA_ORTHO_SIZE` 24) e **>= `player_attack_range` + 3** e **>= `ranged_attack_range` + 3** (a heroina ve quem ela acerta e o atirador que a acerta).
  - Valor sugerido: 12 m em todos os elos. Variar por elo e livre (o teste so exige a faixa).

## Nevoa: `res://src/core/fog_of_war.gd` (`class_name FogOfWar`, `extends Node3D`)

- Criada **uma vez** no `_ready` do Kiting, como **filho direto** do modo chamado **`FogOfWar`**, **fora de `Arena3D`** (a geometria de `Arena3D` continua = layout, `test_mapa_kiting.gd`). O reinicio de fase nao recria o no nem a textura.
- Kiting ganha **`get_fog() -> FogOfWar`**.
- API exigida:
  - `const UPDATE_HZ: float` em **[10, 20]**.
  - `vision_radius: float` = `EloParams.vision_radius` do elo da partida.
  - `update_count: int` — soma 1 a cada atualizacao da textura (automatica ou por `refresh()`).
  - `refresh() -> void` — atualiza **agora**: textura **e** visibilidade dos inimigos e projeteis inimigos, a partir da posicao atual da heroina.
  - `is_point_visible(x: float, z: float) -> bool` — visao logica (regra abaixo).
  - `get_density(x: float, z: float) -> float` — densidade da nevoa no ponto, **lida da mesma imagem enviada para a textura** (0 = claro, 1 = escuro). Codificacao da imagem livre.
  - `get_fog_texture() -> Texture2D` — a textura que o desenho usa.
- Atualizacao automatica a no maximo `UPDATE_HZ` por segundo (acumulador de tempo; pode pular quando a heroina nao se mexeu). Andando, **>= 5 e <= UPDATE_HZ + 1** atualizacoes por segundo; depois de um salto da heroina (`reset_to`) a nevoa abre no destino em ate `ceil(60 / UPDATE_HZ) + 2` frames de fisica, sem `refresh()` manual.

### Regra de visao (simples, documentada)

Um ponto `P` (x, z) e visivel se:
1. `distancia_xz(heroina, P) <= vision_radius`, **e**
2. o segmento no chao heroina -> `P` nao atravessa nenhuma **celula bloqueada** do `TerrainMap` (modulo nao andavel: parede, obstaculo; ou sem piso). Usar a grade do `TerrainMap` (celulas de `cell_size`), sem a margem `MARGIN` dos corpos.

Plataformas e rampas (celulas andaveis) **nao** tapam a visao. A altura (heroina em plataforma vendo por cima de obstaculo) fica livre e nao e testada: o teste so usa a heroina em chao plano (y = 0).

### Densidade (o que se ve)

- Dentro do raio, na clareira central (nada tapa), a ate `raio - 1,5 m`: densidade **<= 0,15** e `is_point_visible` true.
- Em todo o mapa, a `>= raio + 1,5 m`: densidade **>= 0,8** e `is_point_visible` false.
- Atras de um obstaculo: heroina a 4 m do centro de uma celula bloqueada, alvo 4 m depois dela na mesma reta (8 m, dentro do raio): `is_point_visible` false e densidade **>= 0,6**. Onde a heroina esta: <= 0,15.
- A borda pode ser macia (ate 1,5 m em volta do raio e das sombras).
- **Sem memoria de explorado** (decisao do testador): fora da visao e sempre a mesma nevoa escura, ja visitado ou nao (D-075 fala so em "nevoa escura"). Um "explorado mais claro" pode virar proposta para o usuario depois.

### Desenho e orcamento (D-002)

- Exatamente **1 `GeometryInstance3D`** sob `FogOfWar`: um `MeshInstance3D`, malha com **1 superficie**, `cast_shadow` desligado, visivel no Kiting.
- O material (`material_override` ou o da superficie) usa a textura de `get_fog_texture()`: `ShaderMaterial` com um uniform cujo valor e essa textura, ou `BaseMaterial3D.albedo_texture`.
- Textura **<= 128 x 128** e cada texel cobre **<= 1 m** do mapa (64 x 64 m: de 64 a 128 texels por lado).
- O AABB global do desenho cobre `get_map_bounds()` em XZ (+-0,5 m). Altura e shader livres (sugestao: plano acima do chao com alpha = densidade, sem escrita de profundidade).
- Nenhuma luz dentro da nevoa.
- **Sem alocacao**: no `fog_of_war.gd`, as funcoes que comecam com `_process`, `_physics_process`, `tick`, `_tick`, `update`, `_update`, `refresh`, `_refresh` nao podem conter `.new(`, `.duplicate`, `.instantiate(`, `load(` (preload ok), construtor de `Array`/`Packed*Array`, `.append(`, `.push_back(`, `.push_front(`, `.insert(`, `.resize(`, literais `[]`/`{}`, `Image.create`, `.get_image(`. Crie a `Image`, a `ImageTexture` e os buffers uma vez; atualize com `set_pixel`/`set_data` em buffer fixo e `ImageTexture.update(image)`. 60 chamadas de `refresh()` seguidas nao mudam `Performance.OBJECT_COUNT`.
- **Custo**: `refresh()` em media **<= 3 ms** (20 chamadas em posicoes diferentes, headless). Dica: so os texels dentro do raio precisam de linha de visao; o resto e escuro; reaproveite o resultado por celula do `TerrainMap`.
- Perf (o gerente roda antes de juntar; limites de `scripts/perf-budget.json`), o cenario existente ja passa pela nevoa:
  ```powershell
  .\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15
  ```

## Unidades e projeteis

- **Inimigos** (filhos de `Enemies`): depois de cada atualizacao, `visible = false` quando o ponto deles nao e visivel e `true` quando e (a barra de vida `HealthBar` e o aviso do atirador somem junto, por serem filhos). `is_visible_in_tree()` e o que o teste olha.
- **Jogabilidade nao muda**: inimigo escondido continua andando, perseguindo e atacando (`passive`/`active`, caminho e ataque intactos). Teste: inimigo corpo a corpo a `raio + 4 m` (diagonal da clareira) fica escondido enquanto esta a > `raio + 1,5 m`, anda pelo menos 80% desse trecho escondido, aparece ao entrar a < `raio - 1,5 m` e chega/acerta a heroina parada.
- **Projeteis inimigos em voo** (`get_projectiles()`, filhos de `Projectiles`): **so aparecem dentro da visao** (mesma regra dos inimigos); escondidos, continuam voando e acertando normalmente.
- A heroina **sempre** aparece. Os projeteis e efeitos da heroina nao sao escondidos.
- Inimigos morrendo (`Dying`): livre.
- Recomendado (D-075, "fora da visao e da camera nao e atualizado visualmente"), nao testado: pausar a animacao/efeitos visuais de inimigos escondidos, sem mexer na simulacao.
- Fora do escopo (nao decidido; nao muda): mirar/atacar inimigo escondido (clique, A + clique da D-053).

## Reflexo

- Nenhum no `FogOfWar` (nem com o script `fog_of_war.gd`) no Reflexo; se ele tiver `get_fog()`, devolve `null`.
