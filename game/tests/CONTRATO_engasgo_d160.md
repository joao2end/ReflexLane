# Contrato: sem engasgo no primeiro uso nem na entrada da partida (D-160)

Escrito pelo testador antes do código (D-018, D-045). O implementador não edita os testes; se um teste parecer contradizer `docs/decisoes.md` ou for impossível, avisa o gerente/usuário.

Decisões: D-160 (este bug), D-002 (performance), D-122 (tela de carregamento), D-129 (blocos sem travada), D-150 (métricas), D-116/D-159 (armaduras), D-126 (armas/projéteis), D-142 (partículas), D-143/D-148 (impacto, tremor, vinheta), D-144 (luz dinâmica), D-155 (marcador do clique), D-158 f2 (orbes e cartas), D-134 (chefe), D-138 (formações). Continua valendo `tests/CONTRATO_preaquecimento.md`.

## O problema (logs de métricas do PC do usuário, D-150)

- Jogando, fora da carga: quadros de **45–130 ms** com **4–7 compilações de pipeline** no mesmo quadro, no **primeiro uso** da Q (Deslize) e de outros efeitos.
- Entrada da partida: logo depois do evento `carregamento: fim`, um quadro de **~135–140 ms** com **~30 compilações** e **~340 blocos montados**. Hoje o `Prewarm.attach` roda no `_ready` do modo, depois que a tela de carregamento entregou a partida: as cópias de pré-aquecimento são desenhadas com a partida já valendo, e o primeiro quadro paga a compilação.
- Mesma causa do cartão de bug antigo do pico de 136 ms no `tests/perf/perf_kiting_r.tscn`.

## Regras

1. **Nenhuma compilação de pipeline com a partida jogável.** "Jogável" = o modo está na árvore e a tela de carregamento (`res://src/ui/carregamento.tscn`) já saiu; inclui o quadro da entrega. Vale para o primeiro uso de: Q, W, E, R, D (Flash) e F (Curar) de **cada armadura**; ataque básico e projétil/impacto de **cada arma**; flash e hit-stop ao acertar; tremor e vinheta vermelha ao receber dano; partículas (passos, impactos, habilidades); luz dinâmica; marcador do clique (mover e atacar); orbes de XP e painel de cartas; chefe; formações; reinício de fase; troca de arma.
2. **A partida só fica visível/controlável quando o pré-aquecimento terminou.** O modo expõe
   `is_prewarm_done() -> bool`
   - pela tela de carregamento: já é `true` quando a tela emite `scene_requested(modo)` (entrega);
   - sem tela de carregamento (testes, cenas do harness que fazem `add_child` direto): fica `true` em até 120 quadros de física;
   - quando é `true`, não sobra nenhuma cópia de pré-aquecimento na árvore do modo (nó `Prewarm.NODE_NAME` = `ModePrewarm`), e nenhuma aparece depois.
   - Depois da entrega, nenhum `ModePrewarm` no modo em nenhum quadro (nem logo no `add_child`).
3. **Nenhum quadro acima de 33 ms** (`docs/performance.md`) com a partida jogável, na partida de referência renderizada de 60 s (todas as habilidades em sequência) e nas partidas curtas das outras armaduras — **incluindo o quadro da entrega**.

Como fazer é livre. Caminhos possíveis: aquecer dentro da tela de carregamento (o modo entra na árvore **atrás** da tela depois de gerado, ou a tela desenha a lista num viewport próprio com as mesmas configurações de render), por alguns quadros, até as compilações pararem; desenhar cada material com a mesma malha/formato de vértice, sombra e passe com que o efeito aparece de verdade (o pré-aquecimento atual usa uma esfera com sombra desligada); pré-aquecer também os materiais de `CanvasItem` (vinheta, cartas); montar os ~340 blocos antes da entrega. A tela de carregamento pode ganhar uma etapa ("Aquecendo efeitos") e a barra não chega a 100% antes de `is_prewarm_done()`.

**Emenda a teste travado (D-160):** `tests/ui/test_carregamento.gd` exigia o modo fora da árvore até a entrega. Agora exige só **enquanto gera o mundo** (`is_prepared()` falso); depois de gerado ele pode entrar na árvore atrás da tela para aquecer. Na entrega, se já tiver pai, o teste só troca de pai.

## Lista de pré-aquecimento = registro por efeito

Continua `get_prewarm_list() -> Array` (só `PackedScene` e `Material`, contrato antigo). O teste headless trata a lista como o **registro** do que o pré-aquecimento desenha e confere a cobertura **efeito por efeito**:

- **Coberto** = (a) todo `Material` da lista e sua cadeia `next_pass`; (b) todo material de cada `PackedScene` da lista (instanciada e varrida inteira); (c) `Player.get_prewarmed_materials()`; (d) o que já estava visível na árvore do modo no instante do `add_child`.
- **Visto** (a cada quadro, nós visíveis do modo): `material_override`, `material_overlay`, override de superfície, materiais das superfícies da malha (também `MultiMesh` e passes de desenho de `GPUParticles3D`/`CPUParticles3D`), `process_material` das partículas, `PrimitiveMesh.material`, `CanvasItem.material` (vinheta, cartas, HUD) e cadeia `next_pass`.
- **Comparação por variante de shader**, não por instância: `ShaderMaterial` → o `Shader`; material embutido (`BaseMaterial3D`, `ParticleProcessMaterial`, `CanvasItemMaterial`) → classe + todas as opções inteiras/booleanas gravadas (transparência, sombreamento, flags, recursos ligados). Duas cores do mesmo `StandardMaterial3D` contam como a mesma variante. Pipeline nasce por variante de shader × formato de vértice × passe; o headless só enxerga a primeira parte.

**Por que dividir headless e renderizado:** o headless (driver de render dummy) não compila pipeline, então não mede o engasgo; ele aponta rápido **qual efeito** mostra material/shader que o pré-aquecimento não desenha. Formato de vértice, sombra, passe transparente, especialização (luzes, névoa) e o quadro da entrega só aparecem renderizando: a checagem renderizada é a medida de verdade e a que decide.

## Testes

### Headless (GUT) — `tests/perf/test_engasgo_d160.gd`

| Teste | Provoca | Exige |
| --- | --- | --- |
| `test_carregamento_entrega_a_partida_ja_preaquecida` | `Flow.build_mode` + `carregamento.tscn` (sem navegar) até `scene_requested`; depois 30 quadros | `is_prewarm_done()` verdadeiro na entrega; nenhum `ModePrewarm` no `add_child` nem nos 30 quadros |
| `test_modo_informa_fim_do_preaquecimento` | modo com `add_child` direto | `is_prewarm_done()` em até 120 quadros, sem `ModePrewarm` sobrando |
| `test_habilidades_da_armadura_<id>` (4) | Q, W, E, R, D, F e ataque básico, um por vez | cobertura por efeito; cada habilidade realmente usada |
| `test_lista_de_armaduras_coberta_pelos_testes` | dados do arsenal | armadura nova precisa de teste |
| `test_cada_arma_e_projetil` | as armas do arsenal, 3 por partida, trocando | cobertura por arma; cada arma acertou |
| `test_efeitos_da_partida` | marcador do clique (mover/atacar), projétil na heroína (tremor + vinheta), acertos (flash + hit-stop + partículas + luz), abates com XP, cartas de nível, formação e chefe | cobertura por efeito; dano, acerto, chefe, formação e cartas realmente aconteceram |

Rodar: `.\scripts\test.ps1 -Filter test_engasgo_d160` (e `-Filter test_carregamento` pela emenda).

### Renderizada — `tests/perf/engasgo_d160.tscn` (não é GUT)

    .\scripts\perf.ps1 -Name d160_engasgo -Scene res://tests/perf/engasgo_d160.tscn -Seconds 280

- Roda em **tempo real** (sem Movie Maker) na área de trabalho invisível pelo `perf.ps1`: o `shot.ps1` grava um PNG por quadro (~1 quadro/s) e não cabe no limite de 300 s do `Invoke-Hidden`. A cena desliga o `PerfProbe` (a partida inteira não cabe nos segundos dele) e grava ela mesma o relatório do `perf.ps1` (`out/perf/d160_engasgo.json`) **só com os quadros jogáveis**, para o `perf.ps1` comparar com o `scripts/perf-budget.json`. O veredito da D-160 é o `out/d160/engasgo.json`. Total ~4 min.
- Usa as opções gráficas salvas (`user://graficos.cfg`); os logs do usuário são com tudo ligado (sombras do sol, céu, DOF, motion blur, glow, névoa volumétrica). O cache de pipelines (`user://vulkan/pipelines.*.cache`) não muda a **contagem** de compilações (só o tempo de cada uma), então a regra de zero compilações vale com cache quente ou frio.

- Partidas reais pelo caminho do jogo: `Flow.build_mode` → `Flow.go_to` → tela de carregamento → partida (Misto, Fácil, semente 1001, `leveling` ligado com coleta automática de XP). A primeira é a **referência de 60 s** com a armadura padrão; depois uma partida de **14 s** por armadura restante. As armas do arsenal são distribuídas 3 por partida (todas aparecem).
- Linha do tempo (segundos de partida): mover com marcador → dois projéteis na heroína (dano; a Armadura de Pedra pode bloquear o primeiro) → invulnerável → atacar → Q, W, E, R, D, F → troca para a arma 2 e 3 com ataques → abates (XP, cartas, chefe, formação) → andar longe (blocos novos, D-129) → habilidades de novo. Chefe vivo há 3 s cai; cartas abertas há 0,7 s: escolhe a primeira.
- Por quadro: compilações (soma de `Performance.PIPELINE_COMPILATIONS_CANVAS/MESH/SURFACE/DRAW/SPECIALIZATION`) e tempo do quadro (em tempo real: entre dois `RenderingServer.frame_post_draw`; se rodar sob o Movie Maker, do início da física/processo até o `frame_post_draw`, sem a gravação do PNG).
- Relatório `out/d160/engasgo.json`: `ok`, `failures`, `gpu`, e por partida `pipelines_jogando`, `entrada_pipelines` e `entrada_max_ms` (30 primeiros quadros jogáveis), `jogavel_max_ms`, `acima_33ms`, `pipelines_por_tipo`, `piores` (quadro, tempo, ms, compilações por tipo, último evento), contagem de habilidades, acertos, danos, chefe/cartas/formação, quadros e pior quadro do carregamento (informativo).
- Imprime `D160 ENGASGO OK` ou `D160 ENGASGO FAIL: ...`. **Passa só com `"ok": true`**: zero compilações e nenhum quadro > 33 ms com a partida jogável, em todas as partidas, e as provas de que cada efeito aconteceu.

Depois de verde, rodar também `.\scripts\perf.ps1 -Name kiting_r -Scene res://tests/perf/perf_kiting_r.tscn -Seconds 8` (o cartão antigo) e `.\scripts\metricas.ps1` numa partida jogada (sem linhas `engasgo` com compilação fora da carga).

## Fora do contrato

O tempo dos quadros **durante** a tela de carregamento (coberto pela D-122/`test_carregamento`), a troca de cena do menu e da tela de resultado, e engasgos sem compilação (alocação, física), que têm os próprios testes.
