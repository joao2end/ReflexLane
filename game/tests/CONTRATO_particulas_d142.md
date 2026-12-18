# Contrato: particulas na GPU nos efeitos (D-142)

Escopo: so Kiting. Decisoes: D-142 (esta), D-002 (performance), D-132 (rastro da corrida, continua valendo e separado), D-072/D-073 (pools em efeitos/impactos), D-125 (estilo A), D-118 (passos).
Testes: `tests/visual/test_particulas_d142.gd`, `tests/perf/test_particulas_perf_d142.gd`, apoio `tests/_support/particulas_d142.gd`.
Nenhum teste travado existente foi alterado.

## 1) Os 12 emissores (todos `GPUParticles3D`, criados e pre-aquecidos antes do primeiro frame)
Nome `Part_<id>`, grupo `particulas_d142`, meta `id` e `tipo`, dentro da arvore do modo (criados pelo `HeroFx`, classe nova `ParticleFx` em `src/core/particle_fx.gd`).

| id | tipo | gatilho | modo |
| --- | --- | --- | --- |
| `q_respingo`, `q_gotas` | respingo, gotas | `cast_q` | disparo unico (`one_shot`) |
| `w_gotas`, `w_nevoa` | gotas, nevoa | `cast_w`; ligados durante `w_duration` | continuo |
| `e_respingo`, `e_nevoa` | respingo, nevoa | `cast_e` | disparo unico |
| `r_gotas`, `r_nevoa` | gotas, nevoa | `cast_r`; ligados durante `r_duration` | continuo |
| `impacto_respingo`, `impacto_gotas`, `impacto_poeira` | respingo, gotas, poeira | chegada de um projetil da heroina ao alvo (`_impacts.spawn`), na posicao do alvo (<= 1,5 m) | disparo unico |
| `passo_poeira` | poeira | uma vez por passada (o mesmo evento de `Footsteps.tick`), so andando, nos pes | disparo unico |

Cada gatilho conjura so os emissores da sua linha (Q nao liga os do W etc.). `emitting == true` em ate 3 frames depois do gatilho; os continuos voltam a `false` ao fim da habilidade (em ate 20 frames).
Cada no: `one_shot` como na tabela, sem sombra, 1 draw pass, 1 superficie (quad/prisma, <= 24 vertices, nunca esfera/capsula/cilindro), `ParticleProcessMaterial` com `color_ramp` terminando em alpha 0, material `StandardMaterial3D` com transparencia e `vertex_color_use_as_albedo`. `amount` e `lifetime` vem dos dados.

## 2) API
- `Player.get_fx().get_particles() -> ParticleFx`.
- `ParticleFx.bursts(id: String) -> int`: disparos desde o inicio (0 na partida nova; +1 por gatilho; nao conta por frame).
- `ParticleFx.emitter(id: String) -> GPUParticles3D`.
- `ParticleFx.quality() -> StringName`: `&"full"` ou `&"simple"`.
- `GraphicsSettings.is_minimum() -> bool` (instancia): `true` quando toda chave de `KEYS` exceto `vsync` esta desligada. Nao se acrescenta chave nova a `KEYS` (o teste travado `test_iluminacao_cinematica` fixa 7 chaves).

## 3) Dados `res://data/particulas.tres` (`ParticulasParams`, `src/core/particulas_params.gd`)
- `efeitos: Dictionary` id -> `{tipo: String, amount: int, lifetime: float, color: Color, ...}` (campos extras livres: tamanho, velocidade, gravidade...). Exatamente os 12 ids.
- Limites: `amount` 1..32 por emissor; soma <= `orcamento_total` <= 200; `lifetime` 0,1..0,8 s (nevoa ate 1,5 s).
- Cor (estilo A): respingo/gotas/nevoa com matiz entre 0,45 e 0,70 (agua, como `Palette.AGUA_BASE`); nevoa com alpha <= 0,5; poeira escura e dessaturada (luminancia <= 0,6, saturacao <= 0,6, como o D-132, nunca `NEUTRO_CLARO`).
- `orcamento_total: int`, `simples_fator: float` (0 < f <= 0,5), `simples_sem_nevoa: bool` (true).

## 4) Variante simples (graficos no minimo)
Com `GraphicsSettings.shared().is_minimum()` na criacao do modo, ou ao mudar a opcao em jogo (vale em ate 3 frames, via sinal `changed`; ligar de novo volta ao cheio): `quality() == &"simple"`, todo `amount <= max(1, ceil(amount_dos_dados * simples_fator))` (continua >= 1: simples, nao desligado), emissores de tipo `nevoa` nunca emitem e ficam `visible = false`; respingo/gotas/poeira continuam.

## 5) Performance (D-002)
- Pre-aquecimento: todo material de desenho esta em `get_prewarm_list()` (ou `Player.get_prewarmed_materials()`) ou visivel no add_child; todo `process_material` esta num `GPUParticles3D` visivel na arvore no add_child (copia de pre-aquecimento, como `ProjectileImpact`; so listar nao compila o shader de particulas).
- Pool fixo: em 180 frames correndo, atacando e conjurando Q/W/E/R repetidamente, `OBJECT_NODE_COUNT`, `OBJECT_COUNT` e o numero de `GPUParticles3D` ficam estaveis.
- Sem alocacao por frame: em `particle_fx.gd`, funcoes `_process*/tick*/_physics_process*/update*/follow*/advance*/_play*` nao usam `.new( .duplicate( .instantiate( load( Array()/Packed*Array() .append( .push_back( .resize(` nem literais `[]`/`{}` vazios; funcoes de disparo (`burst*`, `trigger*`, `play*`, `show*`, `start*`) nao criam objetos. O arquivo precisa ter ao menos uma funcao por frame (ex.: `tick(delta)` que desliga os continuos).
- Orcamento: soma dos `amount` na cena <= `orcamento_total` <= 200; variante simples <= metade (+1 por emissor).

## 6) Verificacao visual (D-128), na entrega
Jogar no desktop oculto (`shot.ps1`/`scenario.ps1`) com Q W E R, ataques e corrida, de dia e de noite, em graficos cheios e no minimo, e abrir as capturas em movimento: respingos/gotas azulados legiveis, nevoa translucida sem tampar a heroina, poeira terrosa fina, sem nuvens arredondadas. Rodar `perf.ps1 -Name efeitos_kiting`. Headless nao desenha particulas: nao e teste GUT.

## Duvidas para o usuario/gerente
1. "Graficos no minimo" nao existe hoje (so interruptores). Adotei: todos desligados menos vsync (`is_minimum`). Preferem uma chave propria "particulas" (exigiria ajustar `test_iluminacao_cinematica`, que fixa 7 chaves)?
2. A poeira de passo (GPU, por passada) convive com o rastro `RastroCorrida` do D-132 (CPU, continuo). Manter os dois ou o D-142 substitui o D-132?
3. "Impactos": so o projetil da heroina no alvo. Tiros dos inimigos que acertam a heroina e golpes corpo a corpo tambem?
4. Nevoa fora da variante simples; "desligado total" nao esta no contrato (simples_fator > 0).
