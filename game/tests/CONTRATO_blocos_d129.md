# Contrato: pedacos do mapa sem travada ao andar (D-129)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-129** (blocos montados por inteiro na tela de carregamento; ao andar, ativar/desativar um bloco so troca visibilidade/lista ativa, sem criar nos, sem enviar buffers grandes, sem compilar materiais; nenhum quadro acima do orcamento ao cruzar blocos em qualquer direcao), D-115 (blocos com ativacao por distancia), D-122 (tela de carregamento em etapas, nenhum quadro de carregamento > 50 ms, `prepare_step` <= 40 ms), D-123 (modelos parados sem interpolacao de fisica), D-002 (performance), D-117 (relevo: outro thread reescreve `world_chunks.gd` e `blended_ground.gd`; os testes usam so a API publica abaixo).

## Medicao (2026-12-15, antes do codigo)

Sonda `game/harness/tools/chunk_probe.tscn` (nao e teste): prepara o mundo como a tela de carregamento (`prepare_step` 1x por quadro, modo fora da arvore, depois a entrega), desliga o `_process` do no `Blocos` e chama `update_focus` ela mesma com o mesmo foco da camera, cronometrando. A heroina anda da origem ate 48-60 m e volta em 8 direcoes, duas voltas (1 = fria, 2 = morna). Jogo renderizado de verdade (1920x1080, Forward+, RTX 3060), area de trabalho invisivel. Resultados em `out/perf/chunk_probe*.json`.

| Medida | Semente 7 | Semente 11 |
| --- | --- | --- |
| Carregamento: quadros / pior quadro / pior `prepare_step` | 105 / 34,6 ms / 33,7 ms | 104 / 39,7 ms / 38,9 ms |
| Entrega (`add_child` do modo, `_ready`: fora do orcamento da D-122, assunto da D-123) | 522 ms | 543 ms |
| Andando, volta fria: trocas de conjunto / p99 / pior quadro | 581 / 9,2 ms / 13,2 ms | 598 / 8,9 ms / 11,6 ms |
| Andando, volta morna: trocas / p99 / pior quadro | 569 / 8,9 ms / 12,0 ms | 596 / 8,6 ms / 13,4 ms |
| `update_focus` numa troca (thread principal): mediana / pior | 0,61 / 0,96 ms | 0,62 / 1,22 ms |
| Pior quadro **de troca** de bloco | 9,7 ms | 9,9 ms |
| MultiMesh reenviados por troca (media; instancias media / pior) | 3,1 (195 / 593) | 3,7 (256 / 718) |
| `OBJECT_COUNT` mudando numa troca | 0 | 0 |
| Pipelines compilados (`PIPELINE_COMPILATIONS_*`) | 1-2 por volta, so `SPECIALIZATION` (segundo plano), nunca num quadro de troca, quadro de ~2,5 ms | idem |

Conclusoes da medicao (nesta maquina):
- **Nenhum quadro de troca de bloco passou de 10 ms** (>2.300 trocas). A troca de hoje custa ~0,6 ms de CPU e reenvia ~200 instancias (3-4 MultiMesh) por troca; nao cria objetos nem compila pipeline na hora de desenhar.
- **Picos sem relacao com os blocos**: em 2 de 8 execucoes do cenario de perf e em 1 de 5 da sonda apareceu um grupo de ~6 quadros lentos (pior 135-309 ms) em ~0,5 s, **sem troca de bloco, sem compilacao, sem objeto novo**, em tempo/posicao que nao se repetem na mesma rota deterministica. Durante as medicoes outro thread (relevo D-117) rodava testes Godot na mesma maquina; a causa provavel e disputa de CPU/GPU, nao confirmada. O cenario agora imprime cada quadro > 20 ms (`D129 lento ...`) para o gerente pegar a causa.
- **Piscada / modelos fora do lugar: nao reproduzido.** (a) Camera e heroina paradas junto de muitos modelos, foco dos blocos pulando 16-20 m (buffers reconstruidos e reordenados, 14-20 MultiMesh), com motion blur forcado em 0,9 e em 0: diferenca media de pixel entre o quadro antes e o 1o/2o depois = 0,01-0,04 (ruido; 40 quadros depois 0,1-0,2 pelos inimigos/nevoa) (`out/shots/d129_flicker_*`). (b) Andando no meio dos modelos (60 fps fixos, `--dense=1`, 218 trocas): a diferenca para o quadro anterior nos quadros de troca (mediana 0,83, pior 2,12) e igual a dos outros quadros (0,87 / 2,08); os quadros salvos antes/depois das trocas nao mostram nada fora do lugar (`out/shots/d129_dense`). A interpolacao de fisica ja esta desligada em Arena3D/Decoracao3D (D-123); o `Chao3D` continua interpolado (parado, sem efeito visivel hoje).
- Mesmo sem travada medida, o desenho de hoje reconstroi e reordena buffers a cada troca: e exatamente o que a D-129 proibe e o caminho de risco (o artefato da D-123 veio dele). Os testes abaixo cobram a D-129 como decidida.

## API publica usada (estavel para o relevo D-117)

- `KitingMode` (`res://src/modes/kiting/kiting_mode.tscn`): `scenario_setup`, `prepare_step() -> bool`, `is_prepared()`, `get_prewarm_list() -> Array`, `get_active_chunks() -> Array[Vector2i]`, `get_chunk_size()`, `get_map_bounds()`.
- Filhos do modo: `Arena3D` (bloqueios), `Decoracao3D` (itens), `Chao3D` (chao), `Blocos` (`WorldChunks`).
- `Blocos.update_focus(f: Vector2)` (foco no plano y = 0; troca o conjunto ativo **na mesma chamada**, sem trabalho adiado para quadros seguintes) e `Blocos.get_active_chunks()`.
- **Nova**: `Blocos.get_stats() -> Dictionary` com contadores inteiros cumulativos desde a criacao do no:

| Chave | Conta |
| --- | --- |
| `activations` | blocos que passaram de inativo para ativo (um por bloco) |
| `deactivations` | blocos que passaram de ativo para inativo |
| `nodes_created` | nos criados pelo `WorldChunks` (montagem inclusa) |
| `nodes_freed` | nos liberados por ele |
| `buffer_uploads` | atribuicoes de `MultiMesh.buffer`/`instance_count`/`set_instance_transform` (ou envio de malha) feitas por ele |
| `instances_uploaded` | instancias enviadas nessas atribuicoes |

Na montagem (carregamento) os contadores sobem a vontade; depois da entrega, andando, so `activations`/`deactivations` mudam.

## Exigido

1. **Tudo montado no carregamento.** Com `is_prepared()` verdadeiro e o modo ainda fora da arvore, `Arena3D` e `Decoracao3D` ja tem **todas** as instancias do mundo (`generate_world(rules, library, map_seed)`: `blockers` em `Arena3D`, `items` em `Decoracao3D`), ativas ou nao: por modelo, mesma quantidade e cada instancia na posicao (x, z) do item (+-0,05 m). Nenhuma `MultiMeshInstance3D` vazia (`instance_count` 0) e todo buffer inteiro (`buffer.size() == instance_count x passo`). Cada `prepare_step()` continua <= 40 ms (D-122) com essa montagem a mais: ela entra espalhada nas etapas (ex.: alguns blocos por etapa).
2. **Materiais pre-aquecidos.** Todo material das malhas das camadas dos blocos (`material_override`, `material_overlay` e `surface_get_material` de cada superficie) esta em `get_prewarm_list()` do modo (o `Prewarm` desenha copias pequenas no carregamento; D-002, `CONTRATO_preaquecimento.md`).
3. **Trocar de bloco nao cria, nao libera e nao envia nada.** Depois da entrega, andando o foco (8 direcoes, 0-72 m, passos de 4 m, >= 30 trocas do conjunto ativo): nenhuma troca muda `OBJECT_COUNT` (medido antes/depois de `update_focus`, sincrono); nenhum no entra ou sai de `Arena3D`/`Decoracao3D`/`Chao3D`; nenhuma `MultiMesh` muda `instance_count`, `visible_instance_count` ou o buffer (o indice i de cada MultiMesh guarda a mesma instancia a partida inteira: sem reordenar). `get_stats()`: `nodes_created`, `nodes_freed`, `buffer_uploads`, `instances_uploaded` iguais; `activations`/`deactivations` sobem exatamente o numero de blocos que ativaram/desativaram. Ativar = tornar visivel (ou entrar na lista ativa) o que ja existe.
4. **No quadro da troca, so o certo aparece.** Logo depois de cada `update_focus` que troca o conjunto (sem esperar quadro): toda instancia visivel (`Deco.instances`: no visivel na arvore, ate `visible_instance_count`) esta dentro de um bloco ativo (+2 m) e, por modelo, as instancias visiveis sao exatamente os itens do `generate_world` com origem num bloco ativo, cada uma no lugar final dela (+-0,05 m). Nenhuma sobra do bloco anterior.
5. **Camadas paradas sem interpolacao de fisica.** Toda `GeometryInstance3D` de `Arena3D`, `Decoracao3D` e `Chao3D` tem `physics_interpolation_mode == PHYSICS_INTERPOLATION_MODE_OFF` (estende a D-123 ao chao, que o relevo D-117 pode dividir em blocos).
6. **Custo da troca <= 1 ms.** Cada `update_focus` que troca o conjunto ativo leva <= 1 ms de parede na thread principal (headless; cada troca medida 3 vezes, ida e volta, vale o menor tempo).
7. **Jogo renderizado** (passo do gerente, nao GUT): `.\scripts\perf.ps1 -Name blocos_d129 -Scene res://tests/perf/perf_blocos_d129.tscn -Seconds 40` da `PERF OK` (nenhum quadro > 33 ms, p99 <= 10 ms, draws <= 600, `scripts/perf-budget.json`) e imprime `D129 trocas=N compilacoes=0` com N >= 20 (o cenario prepara como a tela de carregamento, entra na arvore e anda 40 m em 8 direcoes; compilacoes = monitores `PIPELINE_COMPILATIONS_CANVAS/MESH/SURFACE/DRAW` depois dos 2 s de aquecimento; `especializacoes` sao em segundo plano e so informam). Cada quadro > 20 ms sai como `D129 lento ...` (troca no quadro anterior, compilacoes, objetos, tempo de processo/fisica). Rodar com a maquina sem outros Godot pesados; se aparecer um quadro > 33 ms sem troca de bloco, registrar a linha `D129 lento` e repetir (hoje: 6 de 8 execucoes `PERF OK`, max 7,7-9,9 ms; as 2 outras com um grupo de quadros lentos sem troca, sem compilacao, sem objeto).
8. **Carregamento** continua no orcamento da D-122: `tests/ui/test_carregamento.gd` (nenhum quadro > 50 ms, `prepare_step` <= 40 ms) sem mudanca, e o item 1 mede de novo o `prepare_step` com a montagem inteira.

## Testes

| Arquivo / teste | Exige | Hoje |
| --- | --- | --- |
| `tests/kiting/test_blocos_d129.gd::test_todos_os_blocos_montados_no_carregamento` | item 1 (+ `prepare_step` <= 40 ms) | vermelho: so os blocos ativos estao montados (ex.: semente 7, `ilha_pedra` 210 de 445; `PineTree_2` 0 de 18; 2 MultiMesh vazias) |
| `::test_materiais_dos_blocos_preaquecidos` | item 2 | vermelho: os materiais dos modelos da natureza (Bush_2_Green, CommonTree_3_Wood, ...) nao estao em `get_prewarm_list()` |
| `::test_trocar_blocos_nao_cria_nos_nem_envia_buffers` | item 3 | vermelho: falta `get_stats()`; cada troca reescreve 5-17 dos 20 MultiMesh (buffer concatenado de novo e reordenado). `OBJECT_COUNT` e nos ja ficam iguais (guarda) |
| `::test_no_quadro_da_troca_so_instancias_dos_blocos_ativos_no_lugar` | item 4 | verde (guarda de nao regressao: o codigo de hoje reconstroi o buffer certo na mesma chamada) |
| `::test_camadas_paradas_sem_interpolacao_de_fisica` | item 5 | vermelho: `Chao3D/Chao` interpolado (Arena3D/Decoracao3D ja estao desligados pela D-123) |
| `::test_troca_de_bloco_custa_no_maximo_1_ms` | item 6 | verde nesta maquina (0,6-0,9 ms com a reconstrucao de hoje; guarda contra a montagem por bloco ficar cara) |
| `::test_cenario_de_perf_da_caminhada_existe` | item 7 existe | vermelho ate o cenario entrar (entra neste commit: passa) |
| `tests/perf/perf_blocos_d129.tscn` (cenario) | item 7 | passo manual do gerente; no codigo de hoje 6/8 `PERF OK` (trocas 123-130, compilacoes 0, especializacoes 2) |

Rodar: `.\scripts\test.ps1 -Filter test_blocos_d129` (~30 s).

## Testes travados ajustados (D-129)

A D-129 (todos os blocos montados, inativos escondidos, troca so de visibilidade) contradiz os orcamentos que supunham **uma MultiMesh por modelo no mundo inteiro, com so os blocos ativos dentro**: nos (Arena3D <= 150, Decoracao3D <= 64), MultiMesh (<= 40), "um MultiMesh por modelo" e draws contando toda camada visivel (<= 48; um no por bloco visivel daria 116-305 draws assim contados, semente 1001). A troca por visibilidade exige granularidade por bloco, entao:

- **Nos**: cada camada <= pares (bloco, modelo) com instancias + blocos do mundo + 1 (uma MultiMesh por modelo em cada bloco, um no por bloco, a raiz); `Decoracao3D` <= pares (bloco, modelo) `MultiMeshInstance3D`. Continua proibindo um no por instancia.
- **Draws**: os mesmos tetos (48 por camada; 96 com o passe de sombra em `test_estilo_b_kiting`), contados so das `GeometryInstance3D` visiveis cuja caixa toca o frustum da camera (`Deco.draws_in_view`), que e o que a placa desenha. Estimativa feita para a montagem por bloco (semente 1001, 4 paradas): Arena3D 0-34, Decoracao3D 0-7 draws na tela; o codigo de hoje da 12 / 19-33. O teto do quadro inteiro continua o do `perf-budget.json` (600), cobrado no cenario renderizado.
- **Teto de draws da Arena3D em `test_mundo_aberto_jogo::test_orcamento_ao_atravessar_o_mundo`: 48 -> 64.** Com todos os blocos montados, os obstaculos (ilha_pedra com 3 superficies, muro_pedra_baixo com 2, vezes 2 pelo passe de sombra) dao 56-60 draws nas paradas (78,6; 20,0) e (-26,7; 73,3). Medido: perf folgado (222 fps, p99 5,4 ms). A D-121 vai trocar esses modelos. A estimativa 0-34 acima ficou baixa.
- Triangulos (so o visivel), `MeshInstance3D` e luzes: sem mudanca.

Arquivos:
- `tests/_support/decoracao.gd`: funcoes novas `world_aabb`, `outside_frustum`, `draws_in_view`, `chunk_model_pairs`, `chunk_count` (nada existente mudou).
- `tests/kiting/test_mundo_aberto_jogo.gd::test_orcamento_ao_atravessar_o_mundo`: nos e MultiMesh pela regra de pares; draws na tela. Sairam as constantes `ARENA_MAX_NODES`, `DECO_MAX_NODES`, `DECO_MAX_MMI`.
- `tests/kiting/test_obstaculos_modelos.gd`: `_mode_data` guarda draws na tela, tetos de nos/MultiMesh por pares e os pares (modelo, bloco) com duas MultiMesh; `test_arena_e_decoracao_montadas_so_com_modelos_baixados` troca "dois MultiMesh do mesmo modelo" por "dois MultiMesh do mesmo modelo **no mesmo bloco**" e conta os modelos do inicio so entre as MultiMesh visiveis; `test_orcamento_com_os_modelos_baixados_em_varias_sementes` usa os tetos novos. (Os outros vermelhos desse arquivo, D-121, ja estavam vermelhos no `main` e nao mudaram.)
- `tests/kiting/test_decoracao_kiting.gd::test_decoracao_dentro_do_orcamento`: nos/MultiMesh por pares; draws na tela. Sairam `MAX_NODES`, `MAX_MMI`.
- `tests/kiting/test_mapa_kiting.gd::test_arena_dentro_do_orcamento`: nos por pares; `_draws` (toda camada visivel) virou `_draws_in_view` (frustum). Sai `MAX_ARENA_NODES`.
- `tests/visual/test_estilo_b_kiting.gd::test_orcamento_estrutural_mantido`: draws na tela.
- `tests/CONTRATO_mundo_aberto.md`: "bloco inativo fica fora da arvore" vira "escondido" (D-129) e o orcamento atravessando o mundo foi reescrito como acima.

Todos esses testes continuam verdes no codigo de hoje (conferido): a mudanca so abre espaco para a montagem por bloco, sem afrouxar o que a placa desenha.

## Notas para o implementador

- Um desenho que cumpre tudo: na etapa "Montando os blocos" (e espalhado por varias etapas, para cada `prepare_step` ficar <= 40 ms), criar para cada bloco os seus `MultiMeshInstance3D` (um por modelo presente no bloco, buffer enviado uma vez) sob `Arena3D`/`Decoracao3D`, todos com interpolacao desligada; `update_focus` so liga/desliga `visible` dos nos dos blocos que entram/saem (lista por bloco pronta). Os materiais das malhas assadas (`DecorationBuilder.model_mesh`) entram em `get_prewarm_list()`.
- Os limites sao constantes nomeadas no topo de `test_blocos_d129.gd`.
