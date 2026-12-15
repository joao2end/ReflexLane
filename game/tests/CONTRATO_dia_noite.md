# Contrato: ciclo de dia e noite no Kiting, so na iluminacao (D-125)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: D-125 (revisada: estilo A o tempo todo; o ciclo muda **so a iluminacao**), D-002 (perf), D-063/D-076 (sol, ceu, nevoa volumetrica, sol baixo), D-078 (nevoa de guerra), D-102 (ESC pausa), D-104 (so o tom do luar #a9c2ff e a luz quente da heroina continuam; o resto do estilo B sai pela D-125).

| Parte | Arquivo |
| --- | --- |
| Relogio (funcoes puras + dados) | `tests/core/test_dia_noite_relogio.gd` |
| Cena do Kiting (luz aplicada, invariantes, leitura, perf) | `tests/visual/test_dia_noite.gd` |
| Apoio (nao e teste) | `tests/_support/dia_noite.gd` |

Headless: so objetos (luzes, Environment, materiais), nunca pixels. Os testes usam so APIs publicas e nomes de no estaveis (`Sol`, `WorldEnvironment`, `LuzHeroina`, `Vagalumes`, `TeamRing`, `RangeMarker`, `AttackMoveIndicator`, `get_fog()`), para sobreviver as mudancas de relevo/chao (nevoa, chao misturado), obstaculos (D-119) e menu (D-122).

## O que muda com o horario (e so isto)

- Cor, energia e angulo (elevacao) da `DirectionalLight3D` **`Sol`** (de noite ela vira o luar: a mesma luz, sem segunda direcional).
- `ProceduralSkyMaterial.sky_top_color` / `sky_horizon_color` do ceu ja existente.
- `Environment.ambient_light_color` / `ambient_light_energy`.
- `Environment.volumetric_fog_albedo` / `volumetric_fog_density` (a "nevoa" da D-125 e a nevoa volumetrica do D-076; a nevoa de guerra da D-078 nao entra no ciclo).
- `light_energy` da `OmniLight3D` **`LuzHeroina`** (acende no entardecer, fica acesa a noite, apaga no amanhecer). Cor, alcance (= raio de visao) e sem sombra: iguais sempre.

**Nao muda com o horario** (teste `test_so_a_iluminacao_muda_com_o_horario`): nenhum material (instancia, albedo, emissao, energia, shading, parametros de shader que nao sejam textura) de nenhuma `GeometryInstance3D` do modo fora da nevoa de guerra; visibilidade das geometrias; vaga-lumes (`Vagalumes`: visivel, `emitting`, `amount`, materiais); parametros globais de shader (`RenderingServer.global_shader_parameter_*`); glow (`glow_enabled/intensity/bloom/hdr_threshold`) e correcao de cor (`adjustment_saturation/contrast`). Nada de recolorir natureza, runas/flores acendendo ou vaga-lumes surgindo de noite. `tonemap_exposure` fica livre (o gerente permitiu subir a noite).

## Dados: `res://data/dia_noite.tres` (`DayNightParams`, `res://src/core/day_night_params.gd`)

Campos exigidos (escritos no arquivo): `cycle_seconds` (240 ± 10), `day_seconds` (120 ± 10), `dusk_seconds` (30 ± 5), `night_seconds` (60 ± 10), `dawn_seconds` (30 ± 5), soma das fases = ciclo; `start_time_of_day` = 0 (a partida comeca no inicio da manha). Ordem das fases: dia, entardecer, noite, amanhecer; repete. Os valores de luz dos extremos (cores/energias/angulos do sol e da lua, ceu, ambiente, nevoa, energia da luz quente) tambem ficam em dados (nomes livres; sugestao no mesmo `.tres`).

## `DayNight` (`res://src/core/day_night.gd`)

Estaticas puras (deterministicas, sem estado global), `t` = segundos de partida:

| Funcao | Retorno |
| --- | --- |
| `time_of_day_at(params, t)` | float em [0, 1), periodico no ciclo; 0 = inicio da manha |
| `phase_at(params, t)` | `&"dia"`, `&"entardecer"`, `&"noite"` ou `&"amanhecer"` |
| `night_factor_at(params, t)` | float em [0, 1]: 0 no dia, 1 na noite; sobe no entardecer e desce no amanhecer, continuo |
| `lighting_at(params, t)` | Dictionary: `sun_color`, `sky_top_color`, `sky_horizon_color`, `ambient_color`, `fog_color` (Color); `sun_energy`, `sun_elevation_deg`, `ambient_energy`, `fog_density`, `hero_light_energy` (float) |

No do modo: filho direto do Kiting chamado **`DiaNoite`**, devolvido por **`KitingMode.get_day_night()`**, com `get_time_of_day()`, `get_phase()`, `get_night_factor()`, `get_match_time()`, `get_lighting()` (= `lighting_at(params, get_match_time())`), `get_params()` e o gancho de teste **`set_match_time(t)`** (aplica na hora ou no proximo quadro de fisica). O relogio anda com o tempo de partida e **para na pausa do modo** (D-102: `pause()`/`is_paused()`). Chave de cenario **`day_night_start`** (segundos): a partida comeca nesse ponto do ciclo (scenario_setup).

## Regras por teste

### `tests/core/test_dia_noite_relogio.gd`
| Teste | Regra |
| --- | --- |
| `test_dados_do_ritmo_do_ciclo` | ritmo acima, escrito no `.tres`. |
| `test_fases_na_ordem_e_em_loop` | fases no meio de cada uma e depois de 1 e 2 ciclos. |
| `test_hora_do_dia_entre_0_e_1_e_repete` | [0,1), t e t+ciclo iguais, comeco < 0,02. |
| `test_fator_noite` | 0/1 nos extremos, (0,2; 0,8) no meio das transicoes, salto por quadro (1/60 s) <= 1/60 / (transicao/4), monotono nas transicoes. |
| `test_deterministico` | mesma entrada, mesma saida. |
| `test_formato_da_iluminacao` | chaves e tipos do Dictionary. |

### `tests/visual/test_dia_noite.gd`
| Teste | Regra |
| --- | --- |
| `test_modo_tem_o_relogio_e_comeca_de_manha` | no `DiaNoite` filho do modo; fase `dia`, hora < 0,05, night_factor 0. |
| `test_relogio_anda_com_a_partida_e_para_na_pausa` | 30 quadros = 0,5 s (± 0,06); pausado nao anda; volta a andar ao continuar. |
| `test_chave_de_cenario_forca_o_horario` | `day_night_start` no meio da noite -> fase `noite`. |
| `test_cena_segue_a_iluminacao_do_relogio` | no meio de cada fase: Sol (cor ± 0,01, energia ± 0,01, elevacao ± 1 grau), ceu, ambiente, nevoa volumetrica e energia da `LuzHeroina` = `get_lighting()`. |
| `test_dia_sol_quente_ceu_claro_nevoa_clara` | manha e meio-dia: sol quente (r >= b + 0,05), energia >= 0,9; ceu (topo e horizonte) com luminancia >= 0,35; nevoa clara (lum >= 0,5) e leve (0; 0,05]. Elevacao: inicio em [15, 35] (sol baixo do D-076, mantem `test_iluminacao_cinematica`), meio-dia em [35, 75]. Luz quente de dia <= 10 % da noite. |
| `test_entardecer_dourado` | sol no meio do entardecer com matiz em [0,03; 0,15], saturacao >= 0,3, mais baixo que ao meio-dia. |
| `test_noite_luar_ceu_escuro_nevoa_azulada_luz_quente` | luar a <= 0,08 de #a9c2ff, energia [0,15; 0,6], elevacao > 10; ceu lum <= 0,15; nevoa azulada (b >= r + 0,05) e leve; ambiente mais fraco que de dia; luz quente em (0; 3]. |
| `test_transicoes_suaves_no_ciclo_inteiro` | `lighting_at` a cada 1/60 s no ciclo inteiro (inclui a volta amanhecer -> manha): nenhum valor varia mais que (amplitude no ciclo) / 10 s por segundo; elevacao <= 4 graus/s (sol vira lua sem pulo). |
| `test_cena_sem_estalo_quadro_a_quadro_no_entardecer` | partida comecando 0,5 s antes do entardecer, 90 quadros reais: cor e energia do Sol variam < 0,02 por quadro; chega ao entardecer. |
| `test_so_a_iluminacao_muda_com_o_horario` | retrato do meio-dia = retrato da meia-noite (ver "Nao muda"); mesmo numero de geometrias; e o Sol de fato mudou (> 0,1). |
| `test_luzes_e_sombras_no_mesmo_orcamento` | em todas as fases: uma so `DirectionalLight3D`, so o Sol faz sombra, mesmo numero de luzes, mesmo `Environment`, `Sky` e `ProceduralSkyMaterial` (sem recriar), `LuzHeroina` existe sempre sem sombra. |
| `test_sem_alocacao_ao_avancar_o_relogio` | 600 `set_match_time` ao longo do ciclo: `Performance.OBJECT_COUNT` nao muda (sem alocacao por quadro, D-002). |
| `test_leitura_igual_ao_meio_dia_e_a_meia_noite` | aneis de time (heroina azul, inimigo vermelho), `RangeMarker` (alcance) e `AttackMoveIndicator` (dano) com a cor de sempre e independentes da luz (unshaded ou emissivos) nos dois extremos; `vision_radius` e `omni_range` da luz quente iguais; indice de luz do chao (sol x seno da elevacao x luminancia + ambiente x luminancia) a meia-noite >= 0,15 e >= 15 % do meio-dia; ao meio-dia <= 2,0. |

## Perf (D-002) - passo manual do gerente
```
.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15   # PERF OK
```
Sugestao: o ceu e `PROCESS_MODE_QUALITY` (radiancia so muda quando o ceu muda); mudar as cores do ceu todo quadro pode recalcular a radiancia todo quadro. Atualizar o ceu em degraus (ex.: a cada 0,25 s ou quando a variacao passar de um limiar) ou usar `PROCESS_MODE_INCREMENTAL` e medir. Sombras: as mesmas do D-076 (mesmo atlas e splits); nitidez de dia so por `shadow_blur` se precisar, sem novo split. `shot.ps1` de manha, entardecer e noite (com `day_night_start`).

## Testes travados ajustados (D-125)
- `tests/visual/test_estilo_b_kiting.gd::test_luar_e_luz_quente_seguindo_a_heroina_no_kiting`: exigia o Sol com cor de luar e a luz quente acesa no inicio da partida, mas pela D-125 a partida comeca de manha. Agora o teste abre o Kiting com a chave de cenario `day_night_start` no meio da noite (`mid_of(params, &"noite")` dos dados; sem os dados, 180 s = 120 de dia + 30 de entardecer + 30 de noite) e so entao confere luar #a9c2ff, luz quente, alcance = raio de visao, seguir a heroina, glow e orcamento de luzes. Nenhuma regra foi afrouxada: so o horario em que ela vale. Hoje a chave e ignorada pelo modo (o teste continua passando como antes).
- Revisados e **sem mudanca** (nao assumem noite na cena no inicio): `test_dados_da_luz_noturna` (le o `graficos.tres`, nao a cena; os valores noturnos do estilo B podem continuar la como base ate a tarefa do estilo A), `test_vagalumes_fora_da_area_andavel` (vaga-lumes nao mudam com o horario), os demais do estilo B (materiais, iguais a qualquer hora), `test_iluminacao_cinematica.gd` e `test_iluminacao_efeitos.gd` (ver abaixo), `test_nevoa_guerra.gd`.
- `test_iluminacao_cinematica.gd` continua valendo sem mudanca: na hora de inicio o sol fica no "sol baixo" [15, 35] graus e a densidade da nevoa volumetrica do inicio deve ser a do `graficos.tres` (o teste compara com `volumetric_fog_density` de la). A densidade da manha nos dados do ciclo precisa bater com esse valor.
- Contornar testes (ex.: aplicar a luz da manha so depois de alguns quadros) nao vale.

## Respostas do gerente (fechadas)
- Limiares de leitura (indice de luz a noite >= 0,15 e >= 15 % do dia; dia <= 2,0): aceitos.
- `tonemap_exposure` pode subir a noite: permitido (fica fora da lista do que nao muda).
- Elevacao do sol: inicio em [15, 35] e meio-dia em [35, 75] graus, confirmados; a D-125 substitui o "sol sempre baixo" do D-076 neste ponto.
- "Nevoa" = so a nevoa volumetrica do ambiente; a tinta da nevoa de guerra fica fora do ciclo.
