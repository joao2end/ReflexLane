# Contrato: inimigos afetados pela luz, ocultação total ou parcial (D-141)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: D-141 (ocultação pela luz), D-144 (luzes dos efeitos entram no cálculo), D-125 (dia e noite só na iluminação; de noite pesa mais), D-075/D-078 (névoa de guerra), D-104 (`LuzHeroina`, rim dos times), D-002/D-129 (perf: sem alocar por quadro, sem compilar na hora), D-055/D-136 (balanceamento por robôs), D-131 (avisos), D-140 (um branch por funcionalidade).

| Parte | Arquivo |
| --- | --- |
| Dados + funções puras | `tests/core/test_ocultacao_luz_dados.gd` |
| Registro de luzes (gancho da D-144) | `tests/core/test_ocultacao_luz_registro.gd` |
| No Kiting (dia/noite, penumbra, transição, névoa, legibilidade, materiais) | `tests/kiting/test_ocultacao_luz_kiting.gd` |
| Robôs e IA não leem a visibilidade; simulação passo a passo | `tests/kiting/test_ocultacao_luz_bots.gd` |
| Perf (sem alocação, custo por `refresh`) | `tests/perf/test_ocultacao_luz_perf.gd` |
| Apoio (não é teste) | `tests/_support/ocultacao_luz.gd` |

Rodar só estes: `.\scripts\test.ps1 -Filter ocultacao_luz`. Headless: só objetos, nunca pixels. A aparência final (silhueta escura, contorno mínimo, barra esmaecida) é conferida no teste visual do gerente (D-128), de noite e de dia.

## Modelo

**Nível de luz** num ponto do chão (x, z), em [0, 1]:

```
nivel = clamp(ambient_level(params, night_factor) + registro.sample(ponto), 0, 1)
```

- `night_factor` vem do relógio da D-125 (`KitingMode.get_day_night().get_night_factor()`): de dia o "sol" é a luz ambiente alta (`day_ambient`, tudo iluminado); de noite cai para `night_ambient` (fora de qualquer luz = escuro).
- `registro.sample(p)` = soma (limitada a 1) de `point_light(params, distancia_no_chao, raio, intensidade)` de cada luz ativa. A distância é no chão (x, z): a altura da luz não conta.
- A heroína é uma luz do registro (segue o `Player`), com raio = `omni_range` da `LuzHeroina` (= raio de visão) e intensidade `hero_light_intensity` dos dados, a qualquer hora (de dia o ambiente já ilumina tudo).

**Visibilidade** = `visibility_for_light(params, nivel)` em [`min_visibility`, 1]; **zona** = `zone_for_light`: `&"iluminado"` (nível ≥ `lit_level`), `&"penumbra"` (entre), `&"escuro"` (nível ≤ `dark_level`). Carregando um ataque (`KitingEnemy.is_winding_up()`), a visibilidade-alvo nunca fica abaixo de `telegraph_min_visibility` (a zona continua a da luz). A visibilidade mostrada anda até o alvo com `step_visibility` (no máximo `1 / fade_seconds` por segundo).

## Dados: `res://data/ocultacao_luz.tres` (`LightConcealmentParams`, `res://src/core/light_concealment_params.gd`)

Todos os campos escritos no arquivo:

| Campo | Faixa | O que é |
| --- | --- | --- |
| `lit_level` | [0,5; 0,85] | a partir daqui, normal |
| `dark_level` | [0,05; 0,35], `lit - dark >= 0,25` | até aqui, oculto |
| `min_visibility` | [0; 0,2] | o que sobra no escuro (0 = some; > 0 = contorno mínimo) |
| `day_ambient` | [`lit_level`; 1] | sol: de dia tudo na visão fica iluminado |
| `night_ambient` | [0; `dark_level`] | noite sem luz = escuro |
| `hero_light_intensity` | `+ night_ambient >= lit_level + 0,05` | perto dela é iluminado de noite |
| `falloff_start` | [0,2; 0,7] | fração do raio com luz cheia; depois cai suave até 0 no raio |
| `fade_seconds` | [0,15; 0,6] | transição no tempo, sem estalo |
| `telegraph_min_visibility` | [0,6; 1] | piso de visibilidade carregando um ataque |

Com o raio de visão do jogo (12 m): de dia tudo até o raio é iluminado; de noite a 30% do raio é iluminado, a 95% do raio é escuro, e existe penumbra de pelo menos 1,5 m ao longo de um raio; em qualquer ponto noite ≤ entardecer ≤ dia.

## `LightConcealment` (`res://src/core/light_concealment.gd`): estáticas puras

| Função | Regra |
| --- | --- |
| `ambient_level(p, night_factor)` | `day_ambient` em 0, `night_ambient` em 1, nunca sobe com a noite |
| `point_light(p, dist, radius, intensity)` | `intensity` até `falloff_start × radius`; 0 a partir do raio; não sobe com a distância; sem degrau (inclinação ≤ 2× a de uma rampa linear); raio ≤ 0 → 0 |
| `visibility_for_light(p, level)` | 1 a partir de `lit_level`; `min_visibility` até `dark_level`; monótona e contínua entre eles |
| `zone_for_light(p, level)` | `&"iluminado"` / `&"penumbra"` / `&"escuro"` (StringName) |
| `detail_alpha_for(p, visibility)` | alfa da barra de vida e detalhes: 1 em 1; 0 em ≤ `min_visibility`; monótona; nunca acima da visibilidade; na penumbra média entre 0,02 e 0,95 |
| `step_visibility(p, current, target, delta)` | anda até `target` no máximo `delta / fade_seconds`, sem passar |

## `LightRegistry` (`res://src/core/light_registry.gd`, RefCounted): o gancho da D-144

`LightRegistry.new(params = null)` (null = dados padrão). Capacidade fixa (`get_capacity() >= 16`), slots pré-alocados: **nada é alocado** ao acender, mover, amostrar ou apagar (`Performance.OBJECT_COUNT` estável em 2000 ciclos). Amostra média < 0,05 ms com 16 luzes.

| Método | Regra |
| --- | --- |
| `add_light(pos: Vector3, radius, intensity) -> int` | id ≥ 0; `-1` com o registro cheio ou raio ≤ 0 |
| `add_follow_light(node: Node3D, radius, intensity) -> int` | a posição é a do nó a cada amostra; nó liberado = não ilumina (sem erro) |
| `set_light(id, pos, radius, intensity)` / `set_light_intensity(id, intensity)` | intensidade 0 = não ilumina |
| `remove_light(id)` / `clear()` | id inválido sem erro; slot reaproveitado |
| `is_active(id)`, `get_count()`, `get_capacity()`, `get_light_position(id)`, `get_light_radius(id)`, `get_light_intensity(id)` | leitura |
| `sample(pos: Vector3) -> float` | soma de `point_light` (distância no chão), limitada a 1 |

**Para a D-144:** cada luz do pool (OmniLight3D dos efeitos) chama `add_follow_light(omni, raio_efetivo, intensidade)` ao acender e `remove_light(id)` ao apagar (ou `set_light_intensity` acompanhando o fade). O registro do modo sai de `KitingMode.get_light_registry()`. A intensidade é normalizada (1 = ilumina por completo), não é a `light_energy` do Godot.

## No `OcultacaoLuz` (filho do modo, `KitingMode.get_light_concealment()`)

| Método | Regra |
| --- | --- |
| `get_registry()` | o mesmo de `KitingMode.get_light_registry()` |
| `get_params()` | os dados |
| `get_hero_light_id()` | id ativo da luz da heroína (segue o `Player`) |
| `get_light_level_at(pos: Vector3)` | o nível do Modelo, com o `night_factor` atual |
| `get_target_visibility(enemy)` | visibilidade-alvo agora (luz + piso do aviso) |
| `get_visibility(enemy)` | a mostrada (suavizada) |
| `get_zone(enemy)` | zona da luz onde ele está |
| `refresh()` | recalcula e aplica **na hora**, com a visibilidade mostrada igual ao alvo (gancho de teste, como `FogOfWar.refresh`) |

- No jogo atualiza a cada quadro de física (amostragem por inimigo vivo de `get_enemies()`), aplicando `step_visibility`.
- Simulação passo a passo (`BalanceRunner`: modo `PROCESS_MODE_DISABLED`, `_physics_process` chamado à mão, `can_process()` falso): **não faz nada** (como `FogOfWar` e `DayNightClock`).
- Não cria `Light3D` nem passes de tela: o custo é por inimigo, não por pixel.

### O que é aplicado em cada inimigo
- **Corpo:** em cada `GeometryInstance3D` do nó `Model` do inimigo, `set_instance_shader_parameter(&"luz_visibilidade", visibilidade)`. O shader do overlay (hoje `unit_rim.gdshader`, compartilhado por time/tom) declara `instance uniform float luz_visibilidade = 1.0;` e usa o valor para escurecer a silhueta e reduzir o rim ao contorno mínimo (no `min_visibility`). Padrão 1 = a heroína e quem não recebe o parâmetro não mudam. **Nenhum material por inimigo**: inimigos do mesmo tipo em zonas diferentes têm o mesmo `material_overlay`.
- **Barra de vida (`HealthBar`), `Emblem` dos atiradores e `TeamRing`:** alfa efetivo = `detail_alpha_for(visibilidade)` (tolerância 0,2 na penumbra): inteiro iluminado (≥ 0,99), esmaecido na penumbra (entre 0,05 e 0,95), sumido no escuro (≤ 0,05). Alfa efetivo medido pelo teste: 0 se o `GeometryInstance3D` está com `visible = false`; senão `(1 - transparency) × albedo.a` (quando o material é transparente). Pode ser `transparency`, troca por variantes esmaecidas ou `visible` **das geometrias de detalhe**, mas todo material que aparecer precisa já existir no inimigo iluminado ou estar em `KitingMode.get_prewarm_list()` (D-129: nada criado/compilado na hora). Atenção: `GeometryInstance3D.transparency` troca o pipeline (ver `test_bug2_invisibilidade_usa_materiais_preaquecidos_no_ready`); se usar, pré-aqueça o caminho transparente das barras.
- **Nunca mexe no `visible` do próprio inimigo nem dos nós que a névoa controla:** quem decide se o inimigo é desenhado é a névoa (D-075). Os testes comparam o `visible` de todos os nós do inimigo iluminado, na penumbra e no escuro: iguais.

### Não é ocultado
- A heroína (modelo e barra).
- Projéteis inimigos (`fire_stun`), a gosma e a marca de queda (`get_mark()`): sem `transparency` e sem `luz_visibilidade` < 1, `visible` só pela névoa.
- Inimigo carregando um ataque: visibilidade ≥ `telegraph_min_visibility` já no `refresh()`. Os avisos de ataque forte das formações (D-138) devem usar o mesmo estado (`is_winding_up()`) ou equivalente.

## Integração
- **Névoa (D-075/D-078):** fora da visão o inimigo continua escondido pela névoa **mesmo com uma luz de efeito em cima** (leitura do testador; ver Dúvidas). Dentro da visão, a luz decide o quanto ele aparece.
- **Dia e noite (D-125):** o `night_factor` do relógio entra no ambiente; o entardecer fica entre o dia e a noite.
- **Robôs (D-055/D-136):** só apresentação. `src/sim/*.gd` não contém a API da ocultação nem `.visible`/`is_visible_in_tree`/`transparency`; a IA (`kiting_enemy.gd`, `kiting_shooter.gd`, `kiting_goo_thrower.gd`, `kiting_stunner.gd`, `kiting_run.gd`, `player.gd`) não lê a ocultação; o inimigo no escuro continua em `Player.targets` e ativo. O balanceamento não precisa ser refeito.

## Perf (D-002) — passo manual do gerente
- `refresh()` com 24 inimigos e 16 luzes: média < 1,5 ms (teste); 300 `refresh()` e 60 quadros reais com luzes mudando sem `OBJECT_COUNT` novo.
- `.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15` (PERF OK) e `shot.ps1` de dia, no entardecer e de noite (`day_night_start`) com inimigos perto, na penumbra e no escuro.

## Testes travados alterados
Nenhum.

## Dúvidas para o gerente/usuário
1. Uma luz de efeito (D-144) fora do raio de visão revela o inimigo através da névoa? Os testes assumem que **não** (a névoa manda). Se o usuário quiser que sim, muda `test_nevoa_continua_decidindo_o_visible`.
2. `min_visibility`: totalmente oculto (0) ou contorno mínimo (até 0,2)? Os dados aceitam os dois; sugestão 0,08 (contorno).
3. Inimigo no escuro continua alvo do A + clique (D-053)? Os testes mantêm (só apresentação).
4. "Aviso de ataque forte": os testes valem para qualquer carga de ataque (`is_winding_up()`), não só os fortes, por ser o mais justo.
