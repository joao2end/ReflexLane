# Contrato: iluminação cinematográfica (D-076)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o usuário.

Decisões: D-076 (sol baixo, sombras suaves, rim nas unidades, neon com glow, névoa volumétrica leve, tonemapping filmic/ACES, correção de cor, chave nas Opções para cada efeito caro, padrão no orçamento), D-063 (opções gráficas, padrão ligado, tela de Opções), D-071, D-077 (só Kiting e Reflexo), D-002 (perf), D-003 (câmera isométrica), D-019 (paleta), D-022 (headless).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/visual/test_iluminacao_cinematica.gd` | Chaves novas `glow` e `volumetric_fog` (padrão ligadas, persistem, `CheckButton` na tela de Opções, alternar grava e aplica na hora); números em `data/graficos.tres` dentro das faixas; nos modos Kiting e Reflexo (D-077): sol baixo com sombra suave, tonemap + correção de cor dos dados, glow e névoa = opção (desligados = `false` no `Environment`, custo zero), rim nos materiais das unidades, neon emissivo no cenário acima do limiar do glow, chão abaixo do limiar; mudança em jogo aplicada na hora. |
| `tests/visual/test_iluminacao_efeitos.gd` (D-063, ajustado) | Continua valendo para as 4 opções do D-063; agora aceita as opções a mais do D-076 (compara só as 4 chaves dele e conta os `CheckButton` por `GraphicsSettings.KEYS`). |
| `tests/perf/perf_efeitos.gd` + `perf_efeitos_kiting.tscn` / `perf_efeitos_reflexo.tscn` (novo) | Cenários de perf (não são GUT): todas as 6 opções ligadas; avisam se `glow` ou `volumetric_fog` estiverem desligados. `target` = `"kiting"` ou `"reflexo"` (via `Flow.build_mode`). |

Headless não renderiza: só objetos (`Environment`, `DirectionalLight3D`, `BaseMaterial3D`), nunca pixels nem `RenderingDevice`.

## `GraphicsSettings` (res://src/core/graphics_settings.gd)
- Duas chaves novas, seguindo o padrão das existentes: `const GLOW: String = "glow"` e `const VOLUMETRIC_FOG: String = "volumetric_fog"`, incluídas em `KEYS` (6 no total).
- `defaults()` = as 6 chaves `true`. Persistência/arquivo/sinal `changed` iguais ao D-063.
- Sombras: a chave existente `sun_shadows` já é a chave do efeito caro "sombras" (desligada = `Sol.shadow_enabled == false`).

## Tela de Opções (res://src/ui/opcoes.tscn)
- Um `CheckButton` por chave de `GraphicsSettings.KEYS` (6), `get_toggle(key)`.
- Texto em português contendo: `glow` → "brilho" (ou "glow"/"bloom"); `volumetric_fog` → "névoa" (ou "nevoa"/"neblina"). Ex.: "Brilho do neon (glow)", "Névoa volumétrica".
- Estado inicial = `shared()`; alternar → `set_enabled` + `save()`, aplica na hora.

## Dados: `GraphicsParams` + `res://data/graficos.tres`
Campos novos em `GraphicsParams`, **definidos também no `graficos.tres`** (o teste procura a linha `campo = ` no arquivo para `rim_amount`, `glow_intensity`, `glow_hdr_threshold`, `volumetric_fog_density`, `tonemap_mode`, `adjustment_contrast`, `adjustment_saturation`):

| Campo | Faixa |
| --- | --- |
| `sun_rotation_deg` (existente) | elevação do sol (graus acima do horizonte da direção `-Z` do nó) em **[15, 35]** — sol baixo. Hoje: 50. |
| `shadow_blur` (existente) | **[1.0, 3.0]** — sombra suave. Hoje: 0,5. |
| `rim_amount` | (0, 1] |
| `rim_tint` | [0, 1] |
| `glow_intensity` | (0, 1.5] |
| `glow_bloom` | [0, 0.2] (só o que passa do limiar brilha) |
| `glow_hdr_threshold` | [0.8, 1.5] |
| `volumetric_fog_density` | (0, 0.02] e transmissão `exp(-densidade × distância da câmera ao chão ao longo da vista) >= 0,6` (com a câmera de hoje, densidade ≲ 0,015) |
| `tonemap_mode` | `Environment.TONE_MAPPER_FILMIC` ou `TONE_MAPPER_ACES` |
| `tonemap_exposure` | [0.8, 1.3] |
| `tonemap_white` | [1, 16] |
| `adjustment_brightness` | [0.9, 1.1] |
| `adjustment_contrast` | [1.0, 1.3] |
| `adjustment_saturation` | [1.0, 1.3] |
| leitura | `adjustment_brightness × adjustment_contrast >= 1` (a correção não encolhe a diferença de luminância unidade × chão) |

LUT de correção (`adjustment_color_correction`) é opcional e não testada; se usada, não pode reduzir o contraste (o gerente confere no screenshot).

## Cena de cada modo (Kiting e Reflexo, D-077) — `SceneEnvironment`
- **Sol** (`"Sol"`): elevação em [15, 35]°, `shadow_blur` = dados, em [1, 3]; `shadow_enabled` = `sun_shadows`.
- **Environment** (sempre, independente das chaves — barato): `tonemap_mode`/`tonemap_exposure`/`tonemap_white` = dados; `adjustment_enabled = true` com brilho/contraste/saturação = dados.
- **Glow** (`glow`): `glow_enabled` = opção; ligado ⇒ `glow_intensity`, `glow_bloom`, `glow_hdr_threshold` = dados. Desligado ⇒ `glow_enabled == false` (custo zero).
- **Névoa volumétrica** (`volumetric_fog`): `volumetric_fog_enabled` = opção; ligada ⇒ `volumetric_fog_density` = dados (leve, transmissão ≥ 0,6 até o chão). Desligada ⇒ `volumetric_fog_enabled == false`.
- **Rim nas unidades**: unidade = nó com filhos `"Model"` e `"TeamRing"` (`UnitModel.attach`: heroína e inimigos). Em toda `GeometryInstance3D` sob `Model`: ou `material_overlay` é `BaseMaterial3D` com `rim_enabled` e `rim > 0`, ou **todo** material visível (`material_override`, senão `get_active_material(i)` de cada superfície) é `BaseMaterial3D` com `rim_enabled` e `rim == rim_amount` (± 0,001). Sugestão: duplicar os materiais do .glb uma vez por modelo (compartilhados, sem alocação por frame) com `rim_enabled`, `rim`, `rim_tint` dos dados; manter o furtivo (`build_ghost_materials`) funcionando.
- **Neon no cenário**: alguma `GeometryInstance3D` visível **fora das unidades** com `BaseMaterial3D.emission_enabled` e `max(emission.rgb) × emission_energy_multiplier > glow_hdr_threshold` (o neon floresce com o glow). Obrigatório nos **dois** modos. Hoje os dois já passam (neon do terreno modular, `TerrainPiece` `neon_ciano`/`neon_violeta`): é uma trava para o neon não sumir ao mexer na luz. Valores do neon vêm de dados ou constantes nomeadas.
- **Chão legível**: o nó `Ground` do modo não emite acima do limiar e o `albedo` dele fica abaixo do limiar do glow (o chão não floresce).
- **Na hora**: `GraphicsSettings.shared().set_enabled("glow"/"volumetric_fog", v)` muda o `Environment` do modo aberto na mesma chamada.

## Perf (D-002) — passo manual do gerente antes de juntar
Os cenários de perf ligam todas as 6 opções (arquivo próprio apagado antes; padrão = tudo ligado) e imprimem `PERF_EFEITOS {…}`:

    .\scripts\perf.ps1 -Name efeitos_kiting -Scene res://tests/perf/perf_efeitos_kiting.tscn

Os dois precisam imprimir **`PERF OK`** (limites de `scripts/perf-budget.json`). Se a névoa volumétrica estourar, baixe o custo dela (ex.: `ProjectSettings rendering/environment/volumetric_fog/volume_size`/`volume_depth` menores, `volumetric_fog_length` curto só até a arena) antes de mexer em qualquer padrão; mudar o padrão para desligado é decisão do usuário.

## Leitura do treino
- Contraste unidade × chão não pode cair: `brilho × contraste ≥ 1`, saturação ≥ 1, chão sem bloom, névoa com transmissão ≥ 0,6. Os checks de paleta (`tests/guardrails/test_palette.gd`: personagem com contraste contra o chão) continuam valendo.
- O gerente confere no screenshot (`shot.ps1`) que anéis de time, indicadores vermelhos e a heroína seguem legíveis com sol baixo (sombras longas não podem esconder marcadores).

## Decisões confirmadas pelo gerente
- Glow e névoa volumétrica **ligados por padrão**.
- Rim pelo material (não por uma luz extra; o teste do D-063 exige exatamente uma `DirectionalLight3D`).
- Neon exigido nos dois modos que restam (Kiting e Reflexo, D-077).
