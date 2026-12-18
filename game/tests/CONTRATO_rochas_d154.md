# Contrato: rochas e penhascos realistas com modelos escaneados do Poly Haven (D-154)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-154** (pedido do usuário em 2026-12-18: "as pedras do pacote sejam mais realistas... analise qual combina com o estilo do jogo"), D-151 (texturas de rocha no shader triplanar, `RockTexture`), D-119 (obstáculos com modelos baixados, pegada, cobertura, MultiMesh por modelo, estilo A, sem emissão), D-117 (relevo; `get_ground_height`; pedras nas encostas), D-129 (blocos montados no carregamento, materiais pré-aquecidos), D-125 (estilo A), D-002 (performance).

Frentes paralelas: **D-152** vegetação, **D-153** pontes, vaus e ruínas. Aqui só rochas: afloramentos (`rocha`), penhascos da borda (`borda_rocha`), as pedras do canteiro e as pedras decorativas (margens, laje, encostas). Ruínas (`statue_*` e os `stone_*` das ruínas), pontes e vaus continuam como estão até a D-153.

**Ordem:** a D-151 entra no `main` antes da implementação da D-154. Os testes usam a API dela (`res://src/core/rocha_textura.gdshader`, `res://src/core/rock_texture.gd`, `Tex.bound_paths` com `Texture2DArray` + meta `layer_paths`).

## Testes

| Arquivo | O que prova | Hoje |
| --- | --- | --- |
| `tests/arte/test_rochas_realistas_d154.gd` (GUT, novo) | Pipeline no Blender; manifesto; modelos reduzidos com base centrada, UV e material fosco; normais assados importados e diferentes do original; crédito; dados (`blocker_models` e regras) só com rochas escaneadas; parâmetros do material em dados; mundo gerado só com rochas escaneadas, variadas, com escala e giro; assentadas sem flutuar; modo com o shader da D-151 e orçamento de triângulos; cor e claridade casando com o chão (espelho `RockTexture.scanned_albedo`), musgo verde. | 11 vermelhos |
| `tests/kiting/test_obstaculos_modelos.gd` (D-119, travado, via `_support/obstaculos.gd`) | Pegada fora do andável, cobertura ≥ 85%, chão do relevo, travessias, variedade, MultiMesh por modelo, ≤ 64 draws, ≤ 120.000 triângulos, câmera: tudo passa a valer para as rochas escaneadas. | 2 vermelhos (dados e mundo com `stone_*`/`Rock_*` em `rocha`) |
| `tests/visual/test_estilo_a_obstaculos.gd` (D-119, travado) | Só o `_used_ids` muda (aceita o pacote `polyhaven`). | verde |
| `tests/arte/test_rochas_textura_d151.gd` (D-151, travado) | `STONE_MODEL_RE` inclui `rr_`: as rochas escaneadas usam o mesmo shader e entram na mistura pelo mundo. | vermelho (D-151 ainda não implementada) |

Rodar: `.\scripts\test.ps1 -Filter d154`, `-Filter obstaculos` e `-Filter d151`.

## Escolha dos modelos (decisão do testador)

Todos já baixados em `art/vendor/polyhaven/models/<nome>/` (glTF 1K com `diff`, `nor_gl` e `arm`/`rough`, renomeados com o sufixo `_` para o Godot não importar; autor no `LICENSE.txt`). O estilo do jogo hoje é o A (D-125) com chão fotográfico (D-149/D-151): rochas escaneadas combinam com o chão e com as faces de rocha do relevo, que já usam fotos; o low-poly do Kenney destoa.

| Origem | Peças | Uso (`kind`) | Por quê |
| --- | --- | --- | --- |
| `rock_face_01`, `rock_face_02` | 1 cada | `penhasco` (`borda_rocha`), obrigatórios | paredes de rocha: o que a borda do mundo precisa |
| `boulder_01` | 1 | `rocha` ou `penhasco` (o terceiro penhasco pode sair dele) | pedregulho grande, bom para o miolo dos afloramentos |
| `rock_07`, `rock_09`, `stone_01` | 1 cada | `rocha` ou `pedra` | rochas soltas de formas diferentes |
| `namaqualand_boulders_01` | 2 (`_a`, `_b`) | `rocha` | pedregulhos arredondados, variação de silhueta |
| `namaqualand_rocks_01`, `namaqualand_stones_01` | 4 e 5 | `pedra` | pedrinhas para margens, laje e beiradas dos afloramentos |
| `rock_moss_set_01`, `rock_moss_set_02` | 6 e 7 | `rocha` (com `moss: true`) | rochas com musgo, no lugar do `Rock_Moss_2` |

Mínimos: ≥ 10 modelos no manifesto, de ≥ 7 origens; ≥ 4 `rocha`, ≥ 3 `penhasco`, ≥ 3 `pedra`; `rock_face_01`, `rock_face_02` e `boulder_01` entram; pelo menos um `rock_moss_set`. As peças dos conjuntos viram modelos separados (cada nó do glTF), não um bloco com várias pedras.

**Ids**: `rr_<origem>` ou `rr_<origem>_<peça>` (ex.: `rr_rock_face_01`, `rr_namaqualand_stones_01_c`, `rr_rock_moss_set_02_rock10`), regex `^rr_[a-z0-9_]+$`. O prefixo não colide com os `rock_*`/`stone_*` do Kenney, os `Rock_*` da Quaternius nem com os ids da D-152/D-153.

## 1. Pipeline (`art/blender/rochas_realistas.py`, assets são código)

Blender 5.2 headless (`--factory-startup`), sem janela. Lê `art/vendor/polyhaven/models` (o texto do script cita esse caminho; o `.gltf_`/`.bin_` pode ser copiado para uma pasta temporária com o nome certo antes de importar), e para cada peça:
1. separa a peça (nó do glTF), aplica as transformações, escala para metros na altura nominal do tipo;
2. reduz com o modificador **Decimate** (`DECIMATE`) até o orçamento;
3. assa o **normal** do original (alta) no reduzido (`bpy.ops.object.bake(type="NORMAL", use_selected_to_active=True)`, espaço tangente, convenção OpenGL), em 1024 px; pode reaproveitar o UV do original (o Decimate do tipo Collapse preserva o UV) ou desembrulhar de novo; o albedo e a rugosidade/ARM também vão para o UV do reduzido (cópia se o UV for preservado, bake se não);
4. centra a base: menor y = 0 (pode afundar até 15% da altura, nunca flutuar) e o centro da caixa em XZ na origem;
5. um material só (StandardMaterial3D no .glb), nome com `rock`/`stone` e **sem** `moss`/`leaf`/`grass` (família "pedra" de `Obs.family`; ex.: `rr_scan_rock`), com albedo, normal e rugosidade/ARM; `metallic` ≤ 0,15, `roughness` ≥ 0,6, sem emissão;
6. exporta `game/assets/rochas_realistas/<id>.glb` e as texturas em `game/assets/rochas_realistas/` (subpasta livre, por exemplo `texturas/<id>_nor_gl.png`), e escreve `manifest.json`.

Rodar sugerido: `.\scripts\natureza.ps1 -Pack rochas` ou `blender -b --factory-startup --python-exit-code 1 -P art/blender/rochas_realistas.py`. O script precisa conter `DECIMATE`, `bake(` (ou `bake_type`), `NORMAL`, `manifest.json` e o caminho do vendor.

## 2. Manifesto (`game/assets/rochas_realistas/manifest.json`)

```
{ "script": "art/blender/rochas_realistas.py", "source_dir": "art/vendor/polyhaven/models",
  "license": "CC0 (Poly Haven)", "blender": "...",
  "models": [ { "name": "rr_rock_face_01", "file": "rr_rock_face_01.glb", "source": "rock_face_01",
      "source_node": "rock_face_01", "author": "<do LICENSE.txt>", "url": "https://polyhaven.com/a/rock_face_01",
      "kind": "penhasco", "moss": false, "tris": 2950, "tris_original": 20174, "surfaces": 1,
      "height": 3.5, "footprint": [4.9, 3.8],
      "textures": {"albedo": "res://assets/rochas_realistas/...", "normal": "res://...", "arm": "res://..."} } ] }
```

| Campo | Regra |
| --- | --- |
| `kind` | `rocha` 400–2.500 tris, altura nominal 0,6–3,5 m; `penhasco` 800–3.000 tris, 2–8 m; `pedra` 150–500 tris, 0,12–0,9 m |
| `tris_original` | ≥ 4× `tris` |
| `surfaces` | 1 (um draw por MultiMesh) |
| `author` | aparece no `LICENSE.txt` da origem |
| `moss` | `true` só nos `rock_moss_set_*` |
| `.glb` | triângulos = `tris` (±2%), altura e pegada (caixa XZ) = manifesto (±3%), base e centro como no pipeline, com UV |
| `textures` | `albedo`, `normal` e `roughness` ou `arm`, dentro de `res://assets/rochas_realistas/`; importadas com mipmaps, `compress/mode` 2 ou 4, normal com `compress/normal_map=1` e as outras não, largura 1024–2048 (`Tex.import_problems`) |
| normal assado | desvio médio de R e G ≥ 0,03 (tem detalhe) e diferença média ≥ 0,02 do `<origem>_nor_gl_1k.jpg_` do Poly Haven (copiar o original não vale) |

Crédito: `game/assets/rochas_realistas/CREDITOS.md` (ou `LICENSE.txt`) com "CC0", cada origem com o autor e `polyhaven.com/a/<origem>`; `res://assets/CREDITOS.md` cita cada origem.

## 3. Dados

`res://data/terreno/semantico/kiting.tres`:
- `blocker_models["rocha"]`: ≥ 5 ids do manifesto de `kind` `rocha` ou `pedra` (as pedras fecham as beiradas onde uma rocha grande invadiria o andável), de ≥ 4 origens, com pelo menos uma de musgo.
- `blocker_models["borda_rocha"]`: ≥ 3 ids de `kind` `penhasco`.
- `blocker_models["canteiro"]`: as pedras viram `rr_*`; nada de `rock_*`/`stone_*`/`cliff_*`/`Rock_*`.
- Toda regra de `world_rules` (e as de `rules` que o mundo usa, como `pedras_margem` e `pedras_laje`) fora de `ruinas`: nenhuma pedra do Kenney/Quaternius; pedras decorativas = `rr_*` de `kind` `pedra` ou `rocha` (penhasco não).
- Cada `rr_*` usado é um `AssetModule` com a etiqueta `pedra` (o `test_relevo` conta as pedras por essa etiqueta: pedras mais em encostas íngremes e topos) e `DecorationBuilder.model_mesh(id, lib)` acha o modelo (`MODEL_DIRS` com `res://assets/rochas_realistas`).
- Os modelos do Kenney e da Quaternius **continuam importados e no manifesto deles** (os testes da D-119 contam ≥ 18 no do Kenney); só saem dos dados das rochas.

`res://data/rochas_realistas.tres` (script `res://src/core/realistic_rocks_params.gd`):

| Campo | Regra |
| --- | --- |
| `scan_albedo_mix` | 0,2–0,5: peso do albedo escaneado sobre a cor da D-151 |
| `moss_albedo_mix` | 0,5–0,85: idem nos modelos com musgo (o musgo aparece) |
| `scan_ao_strength` | 0,3–1: oclusão (canal R do ARM, ou assada) escurecendo frestas |
| `scan_normal_strength` | 0,5–2: força do normal assado |

## 4. Material (decisão do testador)

**Shader das rochas da D-151 (`rocha_textura.gdshader`) com as texturas do próprio modelo por cima**, não as texturas escaneadas sozinhas nem a triplanar sozinha:
- **Normal**: o normal assado do modelo (UV) é a base: é ele que devolve o detalhe de forma que a redução tirou, e só existe no UV daquela malha (a triplanar não carrega isso). O detalhe triplanar da D-151 pode somar por cima.
- **Cor**: `mix(albedo triplanar da D-151 no grupo da instância, albedo escaneado graduado, scan_albedo_mix)` × oclusão. A parte da D-151 deixa as rochas com o mesmo tom e as mesmas fotos dos penhascos do relevo e das outras pedras (casando com o chão, que a D-151 já calibrou); a parte escaneada traz as manchas, liquens e frestas que acompanham a forma de cada pedra. Nas rochas com musgo o peso é `moss_albedo_mix`, para o musgo escaneado continuar verde (a D-151 manda o musgo continuar).
- **Rugosidade**: do modelo e da D-151, com o piso da D-151 (≥ 0,6, fosco). Sem `EMISSION`.

Uma `ShaderMaterial` por modelo (cada MultiMesh é de um modelo só, D-129), com as 15 texturas da D-151 (arrays) e as do modelo (albedo, normal, ARM/rugosidade): ≤ 12 samplers; sem `next_pass`; uma superfície; pré-aquecido no carregamento (D-129). Grupo por instância como na D-151 (`rocha`, `borda_rocha`; decoração = `rocha`).

Espelho na CPU (mesma fórmula do shader): `RockTexture.scanned_albedo(model_id: String, group: String, pos: Vector3, nrm: Vector3, uv: Vector2) -> Color` (sRGB antes da luz), em `res://src/core/rock_texture.gd`.

## 5. Regras medidas

### Mundo gerado (`generate_world`)
- **Só rochas escaneadas** (sementes 7001–7006): blocos `rocha` e `borda_rocha`, pedras do `canteiro` e decoração fora de `ruinas`/`ponte`/`vau`: todo id de pedra é `rr_*` do manifesto (nenhum `^(rock_|stone_|cliff_|Rock_)`).
- **Variedade**: `rocha` ≥ 5 modelos diferentes desenhados, de ≥ 4 origens, nenhum > 45% dos blocos; `borda_rocha` ≥ 3; decoração ≥ 3. Escala max/min ≥ 1,5 e giro em ≥ 9 faixas de 30° nos blocos `rocha`.
- **Assentadas** (sementes 7001–7004): base (`y` + menor y da caixa × escala) ≤ chão mais baixo sob a pegada encolhida a 50% + 0,3 m em ≥ 95% das rochas (nada flutuando no declive); a D-119 continua exigindo |y − `get_ground_height`| ≤ 0,6 m no ponto. Pedra decorativa com mais de 0,6 m de altura não fica sobre chão andável (pegada encolhida 0,3 m).
- **D-119 (travados, agora com as rochas novas)**: pegada fora do andável (encolhida 0,3 m), cobertura ≥ 70% por obstáculo e ≥ 85% na média, variedade ≥ 3 por tipo, escala ≥ 1,3, giros ≥ 6 faixas, nenhum modelo > 70%.

### Modo (`kiting_mode.tscn`, sementes 1001, 7001, 7002)
- Nenhum MultiMesh de `rock_*`/`stone_*`/`cliff_*`/`Rock_*` no `Arena3D`/`Decoracao3D`, a não ser os ids de ruínas, pontes e vaus (D-153).
- Cada MultiMesh `rr_*`: 1 superfície, `ShaderMaterial` com `rocha_textura.gdshader`, liga o albedo e o normal do modelo (`Tex.bound_paths`), sem `next_pass`, sem `EMISSION`, ≤ 12 samplers. O teste da D-151 confere também as 15 texturas dela.
- **Orçamento só das rochas escaneadas** (MultiMesh visíveis, triângulos × instâncias): **≤ 60.000 no `Arena3D`** e **≤ 20.000 na `Decoracao3D`**. Os limites travados da D-119 continuam: `Arena3D` ≤ 120.000 triângulos e ≤ 64 draws na tela, `Decoracao3D` ≤ 150.000 e ≤ 48, nós ≤ pares (bloco, modelo) + blocos + 1, câmera com ≤ 2% de pontos andáveis tapados.
- Medido no `main` 42c5a36 (antes): `Arena3D` 88–104 mil triângulos no total, dos quais ~35–45 mil de pedra (≈ 450–550 instâncias de 37–90 triângulos); `Decoracao3D` 113–129 mil, ~5 mil de pedra. Ou seja: com rochas de 400–2.500 triângulos, **o número de instâncias de rocha visíveis precisa cair muito** (rochas maiores, escala maior, as pedras pequenas só nas beiradas), mantendo a cobertura da D-119. Se não fechar, avisar o gerente antes de mexer em qualquer limite (orçamento é decisão do usuário, D-002).

### Cor e claridade (`RockTexture.scanned_albedo`, até 160 triângulos de cada modelo, grupo `borda_rocha` para penhasco e `rocha` para o resto)
- Por modelo: luma média 0,15–0,42, p99 ≤ 0,60 (faixas da D-151); saturação média ≤ 0,25 (≤ 0,35 nos com musgo).
- Musgo: nos modelos com musgo, ≥ 8% das amostras verdes (matiz 0,17–0,42, saturação ≥ 0,10).
- O escaneado aparece: no mesmo ponto do mundo e mesma normal, trocar só o UV dá desvio de luma ≥ 0,01.
- A D-151 aparece: o mesmo UV em dois pontos distantes do mundo muda a luma em média ≥ 0,005.
- Todas as amostras juntas: luma rocha/chão andável (`ground_color`, semente 7001) 0,6–1,8.

## Testes travados alterados (D-154)

- `tests/_support/obstaculos.gd` (usado por `test_obstaculos_modelos.gd` e `test_estilo_a_obstaculos.gd`, D-119): `ALLOWED["rocha"]` e `ALLOWED["borda_rocha"]` passam a aceitar só `^rr_[a-z0-9_]+$` (antes: `rock_large?`, `rock_tall?`, `stone_*`, `Rock_<n>`, `Rock_Moss_<n>` e `cliff_*`), e `ALLOWED["canteiro"]` troca as pedras (`Rock_*`, `Rock_Moss_*`, `stone_small*`, `rock_small*`) por `rr_*`; `source_of`/`path_of` conhecem o pacote `polyhaven` (`res://assets/rochas_realistas` + manifesto) e `vendor_exists` aceita a origem em `art/vendor/polyhaven/models/<source>`. Motivo: a D-119 escolheu os modelos do Kenney/Quaternius para as rochas; a D-154 (pedido do usuário) troca exatamente esses tipos por rochas escaneadas. Ruínas, pontes e vaus não mudam (D-153). Todas as outras regras da D-119 (pegada, cobertura, chão, travessias, variedade, orçamento, câmera) ficam iguais e agora valem para as rochas novas.
- `tests/visual/test_estilo_a_obstaculos.gd::_used_ids`: o dicionário ganha a chave `polyhaven` (sem ela, um id `rr_*` nos dados quebraria o teste com erro de índice). As cores lisas do estilo A continuam auditadas só nos manifestos do Kenney e da Quaternius; a cor das rochas escaneadas vem da textura e é medida aqui (seção 5).
- `tests/arte/test_rochas_textura_d151.gd`: `STONE_MODEL_RE` inclui `rr_`, para o teste da D-151 exigir o shader das rochas também nos modelos escaneados (e não passar sem pedras quando os `rock_*`/`Rock_*` saírem).
- Revisados e **sem mudança**: `test_relevo.gd` (pedras por etiqueta `pedra`: as `rr_*` precisam dela), `test_decoracao_kiting.gd` (conta natureza pela Quaternius; tirar as `Rock_*` da decoração tira poucas instâncias), `test_mundo_aberto_jogo.gd` (mesmos orçamentos).

## Conflitos com as frentes paralelas
- D-152 e D-153 também mexem em `kiting.tres` (regras de decoração, `bridge_models`, `ford_models`, ruínas) e talvez em `_support/obstaculos.gd` (`ALLOWED` de `bosque`, `ponte`, `vau`, `ruina`): o gerente junta uma por vez. O orçamento das rochas (60 mil/20 mil) deixa o resto do `Arena3D`/`Decoracao3D` para a vegetação.

## Teste visual (D-128)
Depois de verde: capturas do mundo aberto de dia e de noite (sementes 1001 e 7001), perto de afloramentos, da borda de penhascos e das margens: rochas com cara de rocha (sem facetas de low-poly, sem textura esticada), mesmo tom dos penhascos do relevo e do chão, musgo verde nas de musgo, nada flutuando nem enterrado demais, nenhuma rocha tapando a heroína; `perf.ps1 -Name kiting_mapa` e `-Name blocos_d129` dentro de `scripts/perf-budget.json`.

## Nota (2026-12-18, integracao D-154)
- `_support/obstaculos.gd::vendor_exists` aceita os `rr_*` do manifesto cuja `source` (ou `sources`) tem `LICENSE.txt` em `art/vendor/polyhaven/models/<source>`.
- `_support/decoracao.gd::nature_models` inclui as pedras escaneadas (`kind` "pedra" do manifesto da D-154) como o tipo "pedra" exigido por `test_decoracao_kiting :: test_quantidade_e_variedade...` (`REQUIRED_KINDS`), porque a D-154 proibe os `Rock_*` da Quaternius na decoracao fora de ruinas, pontes e vaus.
