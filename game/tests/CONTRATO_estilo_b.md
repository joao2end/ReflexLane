# Contrato: estilo visual B — ruínas bioluminescentes (D-104)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: D-104 (estilo B; substitui o visual "neon de computador" de D-062/D-070/D-085), D-002 (perf), D-019/D-020 (paleta única), D-062 (terreno modular), D-070/D-074 (mapa do Kiting, colisão igual), D-076 (iluminação cinematográfica), D-078 (névoa), D-085/D-090/D-091 (estrada do Reflexo), D-101/D-103 (natureza no Kiting). Referência: `docs/img/estilo/estilo_B_bioluminescente.png`.

Duas partes, em sequência (cada uma pode ser implementada e juntada sozinha):

| Parte | Arquivo | Ordem |
| --- | --- | --- |
| Kiting | `tests/visual/test_estilo_b_kiting.gd` | 1ª |
| Reflexo | `tests/visual/test_estilo_b_reflexo.gd` | 2ª (depois do Kiting) |
| Apoio | `tests/_support/estilo_d104.gd` (não é teste) | — |

Headless: só objetos (materiais, malhas, luzes, partículas), nunca pixels. Os uniforms de shader são lidos **do código do shader** (`uniform tipo nome = padrão;`) e do `ShaderMaterial` (o render "dummy" do headless não lista uniforms). Mecânica e colisão não mudam: `tests/kiting/test_mapa_kiting.gd`, `test_decoracao_kiting.gd`, `test_nevoa_guerra.gd` e os testes da estrada continuam valendo.

## Comum (as duas partes)

### Paleta (`art/palette.json` → `scripts/palette.ps1` → `game/data/palette.gd`)
- Cores novas: `"pedra_chao": "#1d2a33"`, `"pedra_bloco": "#3a4656"`; `palette.gd` regerado (`Palette.PEDRA_CHAO`, `Palette.PEDRA_BLOCO`, em `Palette.ALL`).
- Não mudam: `time_aliado #4aa8ff`, `time_inimigo #ff5a4e`, `alcance #7fe3ff`, `dano #ff3d3d`, `vida #5be37a`, `agua_base #2fd6c8`, `cristal_acento #9b6cf2`, `planta_acento #f27eb8`.
- `tests/guardrails/test_palette.gd` (ajustado, ver abaixo): `pedra_chao` e `pedra_bloco` obrigatórias; o contraste personagem × chão passa a ser medido contra `pedra_chao`; a regra "cores distintas entre si" (distância RGB > 0,12) **continua**. Hoje `arena_chao #252c3e` fica a 0,05 de `pedra_chao` e `arena_linha #3a4560` a 0,04 de `pedra_bloco`: o implementador precisa **remover ou reajustar** `arena_chao`/`arena_linha` (cores do visual neon antigo) e migrar quem usa `Palette.ARENA_CHAO`/`ARENA_LINHA` (UI, `terrain_piece.gd`, `reflexo_terrain.gd`, ...).

### Luz (dados em `data/graficos.tres`, `GraphicsParams`)
- **Luar** = a `DirectionalLight3D` `"Sol"` de sempre (`SceneEnvironment`): `light_color` a ≤ 0,06 (RGB) de `#a9c2ff`; `light_energy` em [0,15; 0,8]; `shadow_blur` ≥ 1,5 (sombras suaves; o D-076 já limita a ≤ 3). Elevação continua em [15, 35]° (D-076). Dados: `sun_color` ≈ `#a9c2ff`, `sun_energy` em [0,15; 0,8], ambos escritos no `graficos.tres`.
- **Noite**: `sky_top_color` e `sky_horizon_color` com luminância ≤ 0,25.
- **Glow leve**: `glow_intensity` em (0; 1,0], `glow_bloom` ≤ 0,1; glow continua ligado por padrão (opção do D-076).
- **Luz quente da heroína**: exatamente uma `OmniLight3D` chamada **`LuzHeroina`** em algum lugar do modo (pode ser filha da heroína), `light_color` ≈ `#ffd9a0` (≤ 0,06), `shadow_enabled = false`, `light_energy` em (0; 3], `omni_range` = raio de visão do modo (`get_fog().vision_radius`) ± 20 %. Segue a heroína: depois de `reset_to(p)` e 6 frames de física, XZ da luz a ≤ 0,5 m da heroína e altura entre 0,3 e 5 m acima dela. Campos novos em `GraphicsParams` **e** no `graficos.tres`: `hero_light_color` (≈ `#ffd9a0`) e `hero_light_energy`.
- **Orçamento de luzes**: no máximo 10 `Light3D` no modo; só o `"Sol"` faz sombra.

### Rim na cor do time (personagens)
- Unidade = nó com `Model` e `TeamRing` (`UnitModel.attach`). Em toda `GeometryInstance3D` visível sob `Model`: um **`ShaderMaterial` em `material_overlay`** (ou o material de cada superfície ser `ShaderMaterial`) com os uniforms **`rim_color`** (cor; matiz a ≤ 0,04 da cor do time e saturação ≥ 0,35) e **`rim_strength`** (float em (0; 1], "leve"). Heroína = `Palette.TIME_ALIADO`; inimigos (corpo a corpo e atirador) = `Palette.TIME_INIMIGO`. Sugestão: um overlay compartilhado por time (fresnel aditivo, unshaded), sem alocação por frame. Os anéis de time (`TeamRing`) continuam com a cor do time.
- O rim antigo do D-076 (`BaseMaterial3D.rim`) pode ficar ou sair: `test_iluminacao_cinematica.gd` aceita o overlay acima como rim (ajuste abaixo).

## Parte 1 — Kiting (`test_estilo_b_kiting.gd`)

Classificação das células do layout `kiting_futurista.json` (não andáveis): **muro** = retângulo da célula fora do mapa (`get_map_bounds()`) mas a ≤ 1 m dele (o anel da borda); **ilha** = centro da célula dentro do mapa; ilhas = componentes 4-conectados dessas células. Os ids de módulo de muro e de ilha precisam ser **disjuntos**: hoje `obstaculo_baixo` aparece nos dois papéis — separe em dois módulos (ex.: `muro_pedra_baixo` na borda e `ilha_pedra` dentro), mesma pegada e mesma colisão (camada 2). Módulos medidos montando a célula sozinha com `TerrainBuilder.build` (mesmo recolor do jogo); todo triângulo do cenário com `BaseMaterial3D`.

| Teste | Regra |
| --- | --- |
| `test_paleta_tem_as_pedras_da_d104` / `test_cores_de_time_alcance_e_dano_nao_mudam` | ver Paleta. |
| `test_muros_sao_blocos_de_pedra_chanfrados_com_runa_ciano` | Cada módulo de muro: pedra (triângulos não emissivos) com albedo efetivo médio (por área) a ≤ 0,1 de `pedra_bloco`; rugosidade ≥ 0,6 com variação ≤ 0,2; `metallic` ≤ 0,15. Runa/cristal: área emissiva em (0; 15 %] do módulo, toda com centro em y ≥ 70 % da altura do módulo (topo), emissão da família `agua_base` (matiz ± 0,03, saturação ≥ 0,35) e acima do limiar do glow (`glow_hdr_threshold`). Chanfro: faces inclinadas (0,3 < \|n.y\| < 0,95) ≥ 3 % da área. |
| `test_obstaculos_internos_sao_ilhas_de_pedra_baixas` | Cada módulo de ilha: mesma pedra (pedra_bloco, fosca, não metal); topo da pedra (não emissiva) em [0,45; 1,2] m; id diferente dos muros. |
| `test_cada_ilha_tem_plantas_cristal_violeta_e_flores_ciano` | Para **cada** ilha: ≥ 1 instância de natureza (`Decoracao3D`, modelo do manifesto) com origem na pegada da ilha (+0,5 m); ≥ 1 triângulo emissivo da família `cristal_acento` e ≥ 1 da família `agua_base` com centro **dentro** da pegada e y ≥ 0,2 (cristal violeta e flores ciano em cima da ilha; em `Arena3D` ou `Decoracao3D`). |
| `test_chao_do_estilo_a_sem_grade_neon` (era `test_chao_de_laje_escura_sem_grade_neon`) | Chão andável (tampos do `Arena3D` na altura do chão + tipos do `Chao3D`). Cada tom: emissão (máx(rgb) × energia) ≤ 0,05 e luminância ≥ 0,3 (chão claro do estilo A, sem a laje escura); ≥ 2 tons com ≥ 2 % da área cada. **D-125:** saíram "RGB a ≤ 0,12 de `pedra_chao`", "luminância a ≤ 0,06 dela" e "diferença ≤ 0,08 entre tons", porque o estilo B sai. |
| `test_chao_legivel_contra_aneis_e_marcadores` | **D-125:** todo tom de chão passa no contraste de cor OKLab contra `time_aliado`, `time_inimigo`, `alcance` e `dano` (`tests/_support/chao_estilo_a.gd`; regra em `CONTRATO_mapa_semantico.md`, seção "Chão do estilo A"). Era "≥ 0,2 de luminância abaixo", que não vale com chão claro. |
| `test_emissao_so_em_runas_cristais_e_flores` | Em `Arena3D` + `Decoracao3D`: toda emissão é da família `agua_base`, `cristal_acento` ou `planta_acento`; nada emissivo no chão andável; dentro do mapa, violeta só nas ilhas (± 1 m); área emissiva ≤ 5 % da área do cenário até 10 m fora do mapa. (Props/luzes de decoração também: lâmpadas e postes, se ficarem, brilham em ciano runa.) |
| `test_natureza_recolorida_ao_luar` | Pipeline `art/blender/natureza.py` → `res://assets/natureza/manifest.json`: campo raiz `"look": "luar"`; cada modelo com `"colors": [{"material": <resource_name do material no .glb>, "original": "#rrggbb" (FBX, sRGB), "final": "#rrggbb" (.glb)}]`, uma entrada por material do .glb e `albedo_color` do .glb a ≤ 0,03 do `final`. Folhagem (original com matiz em [0,17; 0,45] e saturação ≥ 0,2): V(final)/V(original) em [0,45; 0,70] e matiz puxado para azul-petróleo (final − original ≥ +0,03, final ≤ 0,55). ≥ 5 materiais de folhagem auditados. Os testes do D-101 (orçamento, legibilidade da decoração, natureza visível) continuam valendo. |
| `test_dados_da_luz_noturna` | ver Luz (dados). |
| `test_luar_e_luz_quente_seguindo_a_heroina_no_kiting` | ver Luz (cena) + glow ligado + orçamento de luzes. |
| `test_vagalumes_fora_da_area_andavel` | Filho `Node3D` **`Vagalumes`** do modo com 1–8 emissores `GPUParticles3D` (com `ParticleProcessMaterial`) ou `CPUParticles3D`; soma de `amount` em [8, 96]; `one_shot = false`. Área de emissão (ponto, esfera, anel, caixa, com `emission_shape_offset`; ou `CPUParticles3D.emission_points`), crescida pelo voo máximo (`initial_velocity_max × lifetime + ½ \|gravity\| × lifetime²`), não toca célula andável do mapa. Em pool: os mesmos emissores durante a partida e depois de reiniciar a fase. |
| `test_rim_na_cor_do_time` / `test_aneis_de_time_nao_mudam` | ver Rim. |
| `test_orcamento_estrutural_mantido` | `Arena3D` ≤ 120 mil triângulos, `Decoracao3D` ≤ 150 mil; draws dentro do orçamento; luzes ≤ 10, só o Sol com sombra. Os limites estritos de `test_mapa_kiting` / `test_decoracao_kiting` continuam. |

### Perf (D-002) — passo manual do gerente
```
.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15   # PERF OK
```
Mais `shot.ps1` antes/depois (D-104 pede capturas de antes e depois).

## Parte 2 — Reflexo (`test_estilo_b_reflexo.gd`)

| Teste | Regra |
| --- | --- |
| `test_estrada_vira_calcada_de_pedra_sem_neon_violeta` | `road_material` (`data/terreno_reflexo.tres`) e o material da `TerrenoDinamico/Estrada` em jogo: o shader tem o uniform de cor **`base_color`** com valor (material ou padrão do código) a ≤ 0,08 de `pedra_chao` ou `pedra_bloco`; **nenhum** uniform de cor (vec3/vec4) violeta (saturação ≥ 0,25 e matiz a ≤ 0,08 de `cristal_acento`/`vazio_base`) — sai o `edge_color` roxo. Os uniforms que outros testes usam (`road_offset`, `lane_count`, `lane_width`, `tile_length`, `arena_half`) continuam. |
| `test_trilhos_viram_faixas_de_runa_ciano` | `TerrenoDinamico/Guardas` (os trilhos do D-090): parte emissiva só da família `agua_base` (nunca violeta), ≤ 35 % da área do trilho; corpo não emissivo com albedo efetivo médio a ≤ 0,1 de `pedra_bloco`. |
| `test_cores_de_perigo_do_terreno_nao_mudam` | Trava (passa hoje): albedo/emissão/energia de `wet_material`, `sticky_material`, `hole_material`, `hole_rim_material`, `barrier_material`, `ramp_material` iguais aos de hoje. |
| `test_luar_e_luz_quente_seguindo_a_heroina_no_reflexo` | Mesmas regras de luz do Kiting no Reflexo com estrada (raio = `get_fog().vision_radius`). |
| `test_cenario_de_perf_do_terreno_continua` | Cena de perf existe; passo manual abaixo. |

### Perf (D-002) — passo manual do gerente
```
```

## Testes travados ajustados (D-104)
- `tests/guardrails/test_palette.gd`: `arena_chao` sai das cores obrigatórias e entram `pedra_chao`/`pedra_bloco`; o contraste dos personagens é medido contra `pedra_chao` (o chão novo). Nada afrouxado: a regra de cores distintas fica igual.
- `tests/visual/test_iluminacao_cinematica.gd` (`check_rim`): além do `BaseMaterial3D.rim`, aceita como rim um `ShaderMaterial` em `material_overlay` com `rim_color` e `rim_strength > 0` (o rim na cor do time da D-104 não é possível com `BaseMaterial3D.rim`, que só pinta de branco/albedo). `check_neon` continua: as runas precisam brilhar acima do limiar do glow nos dois modos.

## D-115 (mundo aberto)

O Kiting virou um mundo aberto gerado por semente e montado por blocos ativos. O que mudou neste contrato e nos testes dele esta em `tests/CONTRATO_mundo_aberto.md` (secao "Testes travados ajustados").

## D-125 (ciclo de dia e noite)

A partida comeca de manha. `test_luar_e_luz_quente_seguindo_a_heroina_no_kiting` agora forca o meio da noite pela chave de cenario `day_night_start`; detalhes em `tests/CONTRATO_dia_noite.md` (secao "Testes travados ajustados").
