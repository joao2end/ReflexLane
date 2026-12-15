# Contrato: motion blur ligado à velocidade da heroína (D-071)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o usuário.

Decisões: D-071 (intensidade segue a velocidade, teto, transição suave, desligado = custo zero), D-063 (motion blur como `CompositorEffect` próprio, opção na tela de Opções), D-002 (performance), D-069 (W +40% de velocidade).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/visual/test_motion_blur_velocidade.gd` | Dados novos em `graficos.tres`; funções puras `target_intensity` e `smooth`; um `MotionBlurDriver` por modo (os 5 modos têm heroína) seguindo `get_player()` e controlando o efeito da câmera; parada = 0, velocidade normal = base, acima = mais forte até o teto, parou = volta a 0; nenhum salto maior que `rate x delta`; Flash (teleporte de 1 frame) não vai ao teto; só velocidade horizontal; `step(0)` e sem heroína; `set_target` zera a medição; opção desligada = driver sem processamento e efeito desligado em qualquer velocidade; desligar/religar em jogo; sem alocação por frame; heroína andando de verdade no Kiting (`_physics_process`, sem `step` manual). |
| `tests/visual/test_iluminacao_efeitos.gd` (alterado) | `check_motion_blur`: `intensity` agora em `[0, 1]` (antes `(0, 1]`), porque com a D-071 a heroína parada tem intensidade 0 com o efeito ligado. O teste de `MotionBlurEffect.new()` continua exigindo `intensity` padrão em `(0, 1]`. |

Tudo headless: sem `RenderingDevice` o efeito não desenha (guardas atuais do `motion_blur_effect.gd`), mas o driver calcula a intensidade e a escreve em `MotionBlurEffect.intensity` mesmo assim.

## Dados: `res://src/core/graphics_params.gd` + `res://data/graficos.tres`
- `motion_blur_intensity` (já existe): **base**, a intensidade na velocidade normal. Em `(0, 1]`.
- `motion_blur_max: float` (novo): **teto**. `motion_blur_intensity < motion_blur_max <= 1`.
- `motion_blur_change_per_second: float` (novo): **suavização**, variação máxima da intensidade por segundo. `> 0`; a 60 fps no máximo `0,1` por frame (`rate / 60 <= 0,1`, ou seja `rate <= 6`); de parada até a base em no máximo `0,5 s` (`base / rate <= 0,5`). Ex.: base 0,5, teto 0,9, rate 2,0.

## `res://src/core/motion_blur_driver.gd` (`extends Node`; `class_name MotionBlurDriver` recomendado)

### Estáticos (funções puras)
- `static func target_intensity(speed: float, normal_speed: float, base: float, cap: float) -> float`
  = `min(base * speed / normal_speed, cap)`; `0` se `speed <= 0` ou `normal_speed <= 0` (sem divisão por zero). Linear: metade da velocidade = metade da base; +40% (W) = base x 1,4; muito rápido = teto.
- `static func smooth(current: float, target: float, delta: float, rate: float) -> float`
  = anda de `current` em direção a `target` no máximo `rate * delta`, sem passar do alvo (como `move_toward`). `delta <= 0` não muda nada.

### Instância
- Exatamente **um** por cena de modo (os modos do jogo, D-077: kiting e reflexo), criado pelo construtor compartilhado do ambiente (ex.: `SceneEnvironment`, filho dele ou do modo). Nome sugerido `MotionBlurDriver`.
- `get_target() -> Node3D`: logo depois do modo entrar na árvore (`add_child` do teste), já é `modo.get_player()`.
- `set_target(n: Node3D) -> void`: troca o alvo (`null` = sem heroína) e **zera a medição**: o próximo `step` não conta o salto de posição (velocidade 0 nesse passo).
- `step(delta: float) -> void`: a atualização de um frame; o `_physics_process(delta)` do driver chama exatamente isso. Mede a velocidade **horizontal** (XZ; `y` ignorado) pelo deslocamento de `global_position` do alvo desde o último `step`, dividido por `delta`; calcula `target_intensity(velocidade, alvo.move_speed, base, teto)`; aplica `smooth(atual, alvo, delta, rate)`; escreve o resultado em `MotionBlurEffect.intensity`. `delta <= 0`: não muda nada (sem NaN). Sem alvo (ou alvo inválido): velocidade 0, intensidade cai suave até 0.
- **Velocidade normal** = `alvo.move_speed` (a `Player.move_speed` do elo, **sem** cartas, haste do F, W ou lentidão), lida a cada `step`. Cartas de velocidade, W, Q e haste deixam a heroína acima da normal = blur mais forte.
- `get_speed() -> float`: última velocidade horizontal medida (m/s).
- `get_intensity() -> float`: intensidade suavizada atual (a mesma escrita no efeito).
- `get_effect() -> CompositorEffect`: o `MotionBlurEffect` que ele controla = o único do `Compositor` da câmera atual do modo.
- Não aloca por frame: `step` não cria `Object` nem `Resource` (o teste confere `Performance.OBJECT_COUNT` e `OBJECT_RESOURCE_COUNT` antes/depois de 400 passos).

### Opção desligada / ligada (GraphicsSettings `motion_blur`, sinal `changed`, na hora)
- **Desligada** (no arquivo ou em jogo): `is_physics_processing() == false` e `is_processing() == false` no driver; efeito com `enabled == false` (D-063 continua: sem `Compositor` ou efeito desligado); `get_intensity() == 0`. `step` chamado à mão com a opção desligada **não faz nada** (não religa o efeito, intensidade fica 0), qualquer que seja a velocidade.
- **Religada em jogo**: driver volta a processar, efeito ligado, intensidade começa de 0 e a medição é zerada (o que a heroína andou com a opção desligada não vira pico).
- Ligada e parada: efeito `enabled == true` com `intensity == 0` (por isso o ajuste para `[0, 1]` no teste de iluminação). O custo de GPU do efeito parado é aceito; o perf da D-063 continua valendo.

## Decisão do testador: Flash não dispara o blur
O Flash é um teleporte de um frame: a velocidade medida nesse frame é enorme (alvo = teto), mas a suavização limita a subida a `rate * delta` (≈ 0,033 a 60 fps com rate 2). O blur **não** pisca até o teto; o Flash quase não muda o blur. Q (vários frames de investida), W (2 s a +40%) e cartas sobem de forma visível. Não há "segurar o pico" (hold). Se o usuário quiser um rastro forte no Flash, vira decisão nova.

## Perf (D-002) — o gerente roda antes de juntar
Os mesmos cenários da D-063:

    .\scripts\perf.ps1 -Name efeitos_kiting -Scene res://tests/perf/perf_efeitos_kiting.tscn

## Dúvidas para o usuário
- Flash sem pico de blur (acima) e números de teto/suavização (sugestão: teto 0,9, 2,0/s) ficam ajustáveis depois do screenshot.
