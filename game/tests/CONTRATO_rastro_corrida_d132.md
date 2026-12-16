# Contrato: rastro da corrida com particulas que se esvanecem (D-132)

Escopo: so Kiting. Decisoes: D-132 (esta), D-072 (efeitos em pool), D-002 (performance), D-128 (teste visual).
Testes: `tests/visual/test_rastro_corrida_d132.gd` (novo), `tests/visual/test_animacoes_fx.gd`, `tests/perf/test_animacoes_sem_alocacao.gd` (ajustados).

## 1) As nuvens saem
- O grupo `footstep_dust` e as malhas de esfera/capsula (`FootDust*`) do `HeroFx` deixam de existir. Nenhuma malha de esfera/capsula/cilindro/toro no rastro.
- A particula do rastro e uma malha angular e leve (quad, caixa, prisma; ate 24 vertices, 1 superficie).

## 2) Um sistema de particulas por heroina
- No unico `RastroCorrida` (`GPUParticles3D` ou `CPUParticles3D`), no grupo `rastro_corrida`, dentro da arvore do modo, junto da heroina (<= 1 m).
- Existe e esta **visivel na arvore ja no `add_child` do modo** (pre-aquecido, D-072/preaquecimento); so a propriedade `emitting` liga e desliga. Material em `get_prewarm_list()`/`get_prewarmed_materials()` ou visivel no add_child.
- **Emissao**: `emitting == true` em ate 20 frames depois de comecar a correr e enquanto ela anda acima de `speed_threshold`; `false` parada (inicio, 0,5 s parada, e em ate 20 frames depois de parar).
- **Fade**: `lifetime <= 0.6 s` (>= 0,1 s). Opacidade: gradiente `color_ramp` com alpha > 0 no inicio e 0 no fim. Tamanho: curva de escala (`scale_amount_curve`/`scale_curve`) que termina em <= 25% do inicio. Material `StandardMaterial3D` com transparencia ligada e `vertex_color_use_as_albedo`.
- **Cor**: no tom do chao (luminancia <= 0,6, saturacao <= 0,6), sem branco/azulado da nuvem (`Palette.NEUTRO_CLARO`). Vem dos dados e e a cor base do no (`color` / `ParticleProcessMaterial.color`); pontos visiveis do gradiente tambem respeitam o limite de luminancia.

## 3) Dados: `res://data/rastro_corrida.tres`
Resource com `amount` (int, 1..24), `lifetime` (float, 0,1..0,6 s), `speed_threshold` (float, > 0 e menor que a velocidade normal de andar `current_move_speed()`), `color` (Color). O no usa exatamente `amount` e `lifetime` dos dados.

## 4) Performance (D-002)
- Nenhum no ou objeto criado por passo: `OBJECT_NODE_COUNT` e `OBJECT_COUNT` estaveis em 90 frames correndo (depois de 60 de aquecimento).
- Sem alocacao por frame: o teste estrutural `test_animacoes_sem_alocacao.gd` passa a ler o script do no do grupo `rastro_corrida` (alem de `hero_fx.gd`/`unit_model.gd`); o teste dinamico `test_d072_heroina_andando_com_poeira_nao_cria_objetos` continua valendo sem mudanca.
- Draw calls do rastro <= 1: um no, 1 superficie, 1 draw pass, sem `material_overlay`, sem malhas filhas, um unico `RastroCorrida`.
- `hero_fx.gd` nao contem mais `footstep_dust` nem `_dust_mesh`.

## 5) Verificacao visual (D-128), obrigatoria na entrega
Jogar no desktop oculto (`scripts/shot.ps1`/`scenario.ps1` com a heroina correndo, `animacoes_preview` caso `dust` ou equivalente) e abrir as capturas em movimento: particulas finas e discretas no tom do chao, sem nuvens arredondadas, sem rastro parada, esvanecendo em < 0,6 s; conferir tambem contra o fundo claro e escuro (dia/noite). As capturas acompanham o aviso de entrega. Nao e teste GUT (headless nao desenha particulas).

## Testes travados alterados (por causa do D-132)
| Arquivo | Mudanca | Porque |
| --- | --- | --- |
| `tests/visual/test_animacoes_fx.gd` | removidos `test_d072_poeira_nos_passos_so_enquanto_anda` e `test_d072_pool_da_poeira_nao_cresce` (e o helper `_watch`); `test_d072_pools_existem...` e o de pre-aquecimento so olham `ability_glow`; este renomeado `test_d072_brilho_pre_aquecido` | Assumiam o pool de nos `footstep_dust` (nuvens). Substituidos por `test_rastro_corrida_d132.gd` (emissao, pool unico, nao cresce). |
| `tests/perf/test_animacoes_sem_alocacao.gd` | o grupo observado no estrutural passa de `footstep_dust` para `rastro_corrida` | O grupo antigo some; senao o `assert_gt(groups_seen)` falharia pelo motivo errado. |
| `tests/_support/animacoes.gd` | novo `GROUP_TRAIL`; removidas `DUST_POOL_MAX/NEAR/MAX_HEIGHT/MAX_SECONDS/MIN_PUFFS`; `GROUP_DUST` fica so para o teste negativo | Constantes dos testes removidos. |
| `tests/CONTRATO_animacoes.md` (6) | bullets da poeira apontam para este contrato | Documento. |

Inalterados e validos: `test_d072_heroina_andando_com_poeira_nao_cria_objetos`, `test_d072_modelos_animados_nao_criam_objetos`, `test_d072_velocidade_da_heroina_igual`, brilho das habilidades.
