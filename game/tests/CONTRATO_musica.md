# Contrato: trilha eletrônica gerada e inimigos no tempo da batida (D-080)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

> **D-124:** a playlist de faixas e a musica principal; o sintetizador (este contrato) fica como reserva com a playlist vazia, e o relogio de batidas dos modos passa a seguir a faixa tocando. Ver `tests/CONTRATO_playlist_d124.md`.

Escrito pelo testador antes do código (D-018, D-045). O implementador não edita os testes; se um teste parecer contradizer `docs/decisoes.md` ou for impossível, avisa o gerente.

Decisões: D-080 (trilha gerada, inimigos no tempo, heroína suave e afinada, volumes nas Opções), D-002 (performance: nada de alocação no caminho do áudio), D-021 (log estruturado), D-022 (headless), D-034/D-058 (sons de efeito continuam), D-055/D-064 (perigos escapáveis), D-036/D-055 (balanceamento por bots).

No headless o driver de áudio é dummy: os testes verificam o **contrato** (dados, API, amostras geradas chamando o sintetizador direto, log), não a saída da placa de som.

| Teste | O que prova |
| --- | --- |
| `tests/som/test_musica.gd` | Dados da trilha, autoload `MusicDirector`, sintetizador (amostras válidas, determinismo, sem alocação, custo), camadas por intensidade, voz de percussão do disparo inimigo, barramentos de áudio. |
| `tests/som/test_beat_clock.gd` | Relógio de batidas puro e determinístico (tempo de partida, não relógio de parede). |
| `tests/som/test_inimigos_no_tempo.gd` | Kiting: início do ataque do corpo a corpo e do atirador na grade; cada disparo vira um elemento rítmico. Reflexo: lançamento automático na grade; perigos agendados não são atrasados. Intensidade da partida chega à música. |
| `tests/som/test_heroina_afinada.gd` | Sons da heroína suaves (abaixo da música e do disparo inimigo), afinados na escala da trilha e tocados na hora do comando. |
| `tests/ui/test_opcoes_audio.gd` | Volumes de música e efeitos e o mudo: salvos, aplicados nos barramentos e controlados na tela de Opções. |
| Guardas (não mudam) | `tests/balanceamento/test_balanceamento.gd` (refazer o balanceamento é mudar `elos.tres`/`musica.tres`, nunca o teste), `tests/reflexo/test_perigos_escapaveis.gd`, `tests/kiting/test_inimigo_atirador.gd`, `tests/som/test_sfx*.gd`. |

## 1. Dados da trilha: `res://data/musica.tres`

Recurso de script `res://src/core/music_params.gd` (`class_name MusicParams`, `extends Resource`). Campos (`@export`):

| Campo | Tipo | Regra testada |
| --- | --- | --- |
| `bpm` | float | 90 ≤ bpm ≤ 180 |
| `key_root` | int | 0..11 (semitons acima de Dó; 0 = Dó, 9 = Lá) |
| `scale` | PackedInt32Array | ≥ 5 notas, começa em 0, estritamente crescente, todas < 12 (ex.: menor natural `[0,2,3,5,7,8,10]`) |
| `layers` | PackedStringArray | contém `kick`, `hat`, `bass`, `pad` (pode ter mais) |
| `layer_thresholds` | PackedFloat32Array | mesmo tamanho de `layers`; cada um em [0, 1]; pelo menos um é 0 (toca sempre) e pelo menos um é > 0 (a intensidade muda a música) |
| `attack_subdivision` | int | 1, 2 ou 4: passos da grade de ataques por batida |
| `enemy_voices` | PackedStringArray | ≥ 1 nome de voz de percussão (ex.: `clap`, `snare`, `perc`) usada no disparo inimigo |
| `mix_rate` | int | 22050..48000 (sugestão: 22050, mais barato no GDScript) |
| `volume_db` | float | -30..0 (nível da trilha no player de música) |

Grade de ataques: `grid = 60 / bpm / attack_subdivision` segundos, com `grid ≥ 2 / physics_ticks_per_second` (pelo menos 2 frames de física). Os pontos da grade são `k * grid` (k inteiro ≥ 0) contados do **tempo 0 da partida**.

## 2. Relógio de batidas: `res://src/core/beat_clock.gd`

`class_name BeatClock`, `extends RefCounted`. Puro: só calcula a partir do tempo recebido; **nunca** lê relógio de parede nem áudio (proibido no arquivo: `Time.`, `OS.get_ticks`, `get_ticks_`, `AudioServer`, `randf`, `randi`).

- `_init(bpm: float = 120.0, subdivision: int = 1)`; propriedades `bpm`, `subdivision`.
- `static func from_params(p: MusicParams) -> BeatClock` (bpm de `p`, subdivisão = `p.attack_subdivision`).
- `seconds_per_beat() -> float` = 60 / bpm; `grid_seconds() -> float` = seconds_per_beat / subdivision.
- `beat_at(t) -> int`: batida em curso no tempo `t` (piso de `t / seconds_per_beat`, tolerando erro de ponto flutuante de 1e-6 s).
- `grid_index_at(t) -> int`: idem para a grade.
- `next_grid_time(t) -> float`: menor ponto da grade ≥ `t` (com a mesma tolerância: um ponto a 1e-7 s antes de `t` conta como `t`).
- `time_to_next_beat(t) -> float`: em [0, seconds_per_beat); 0 em cima da batida.
- `is_on_grid(t, tolerance) -> bool`: distância até o ponto da grade mais próximo ≤ `tolerance`.

## 3. Autoload `MusicDirector`

`project.godot`: `MusicDirector="*res://src/core/music_director.gd"` (nó `/root/MusicDirector`). Sintetizador próprio em tempo real (D-080: nada baixado, nenhum arquivo de música).

- `get_params() -> MusicParams` (o `musica.tres`, carregado uma vez).
- `get_player() -> AudioStreamPlayer`: filho criado no `_ready`, `bus == "Music"`, `stream` é um `AudioStreamGenerator` com `mix_rate == params.mix_rate`; `volume_db == params.volume_db`. O director enche o buffer do playback quando existe (`_process`), usando o mesmo `render_block`.
- `const MAX_BLOCK_FRAMES: int` (≥ 512).
- `render_block(frames: int) -> PackedVector2Array`: gera os próximos `frames` quadros estéreo (1 ≤ frames ≤ MAX_BLOCK_FRAMES) no buffer interno **criado uma vez** e devolve esse buffer (tamanho ≥ frames; os `frames` primeiros são os novos). Avança o tempo da música. **Sem alocação por chamada** (D-002): o corpo de `render_block` não contém `.new(`, `PackedVector2Array(`, `PackedFloat32Array(`, `.duplicate(`, `.resize(`, `.append(`; rodar 300 blocos não cria objetos (`Performance.OBJECT_COUNT`) nem faz a memória estática crescer mais que 64 KB.
- Amostras: todo valor finito (sem NaN/inf) e em [-1, 1]. Com intensidade 0 a trilha não é silêncio (RMS > 0,005 em 2 s); com intensidade 1 o RMS é maior que com 0.
- `reset()`: volta a música ao tempo 0, sem vozes pendentes. `reset()` + mesma intensidade + mesmos `render_block` ⇒ **as mesmas amostras** (determinístico; ruído com semente fixa).
- `get_song_time() -> float`: segundos de música gerados desde o `reset()` (quadros / mix_rate).
- Custo: gerar 1 s de música com intensidade 1 (em blocos de `MAX_BLOCK_FRAMES`) leva **< 120 ms** (melhor de 3) no headless. Sugestão: one-shots (kick, hat, percussões) pré-renderizados em tabelas no `_ready`, osciladores por tabela de onda.
- Intensidade: `set_intensity(x: float)` (limitado a [0, 1]), `get_intensity() -> float`, `get_active_layers() -> PackedStringArray` = as camadas cujo `layer_thresholds[i] <= intensidade`, na ordem de `layers`. Em 0: só as de limiar 0 (não vazio); em 1: todas, incluindo `kick`, `hat`, `bass`, `pad`. Monótono: subir a intensidade nunca tira camada.
- Disparo inimigo como elemento rítmico: `enemy_hit(voice: String, grid_t: float)` agenda a voz de percussão `voice` (um de `params.enemy_voices`) para o tempo de música `grid_t` (se já passou, toca já), conta em `get_enemy_hit_count() -> int` e faz `Log.event("music", "enemy_hit", {"voice": voice, "grid_t": grid_t, "t": <tempo da partida agora>})`. Depois de `reset()`, `enemy_hit(voice, 0.0)` muda as amostras dos primeiros 0,5 s (a voz é audível).
- Sincronia com a partida: os modos chamam `follow_match_time(t: float)` a cada passo de física com o tempo da partida (o mesmo do relógio de batidas); `get_match_time() -> float` devolve o último valor. A fase da batida audível segue esse tempo (o implementador escolhe como corrigir a deriva do buffer; não testado além do valor).

## 4. Barramentos de áudio

`res://default_bus_layout.tres` (o padrão de `audio/buses/default_bus_layout`) com os barramentos `Master`, `Music` e `SFX`; `Music` e `SFX` mandam para `Master`. O player de música usa `Music`; **todas** as vozes do pool do `Sfx` usam `SFX`.

## 5. Inimigos no tempo (modos)

Os dois modos expõem `get_beat_clock() -> BeatClock` (de `musica.tres`: mesmo bpm, subdivisão = `attack_subdivision`) e `get_music_time() -> float` = tempo da partida (Kiting: `get_run().clock.elapsed`; Reflexo: `get_clock().elapsed`). Esse tempo é de física (soma dos `delta` do passo fixo), não de relógio de parede: a mesma partida dá os mesmos tempos.

**Kiting**
- O **início** de cada ataque (corpo a corpo: começo do windup; atirador: começo da telegrafia, `is_winding_up()` vira true) acontece num ponto da grade, com tolerância de **±1 frame de física**. A duração do windup/telegrafia continua a dos dados (`ATTACK_WINDUP`, `ranged_windup`; `test_inimigo_atirador.gd` continua valendo).
- Cada início loga `Log.event("combat", "enemy_attack_start", {"by": <nome>, "type": "melee"|"ranged", "t": <tempo da partida>})`.
- Sem atraso grande: um inimigo que já está no alcance e com a recarga pronta começa o ataque no próximo ponto da grade (o primeiro ataque de um corpo a corpo colado no início sai até `grid + 2 frames`).
- Cada disparo do atirador (`combat/projectile_fired`) chama `MusicDirector.enemy_hit(...)` uma vez: o número de `music/enemy_hit` é igual ao de `combat/projectile_fired`; `grid_t` é ponto da grade, entre `t - ranged_windup - 2 frames` e `t + grid + 1 frame` (o tempo do disparo). Corpo a corpo pode ou não ter voz (não testado).
- Intensidade: com 5 inimigos vivos a intensidade da música é maior que com 1 (`MusicDirector.get_intensity()`).

**Reflexo**
- Lançamento **automático** (`spawn: "auto"`): o aviso (`reflexo/warn`) de cada perigo sai num ponto da grade (±1 frame); o log `reflexo/warn` ganha o campo `"t"` (tempo da partida). A cadência continua a de `spawn_interval`: em 9 s com intervalo 0,9 saem 10 ± 1,5 perigos.
- Cada aviso automático chama `MusicDirector.enemy_hit(...)` uma vez (mesma contagem).
- Perigos **agendados** (`skills` com `at`, usados por cenários e pelos testes de escape) saem no `at` pedido (±1 frame), sem esperar a grade: as regras de escape (D-055/D-064, `test_perigos_escapaveis.gd`) e a medição de reação não mudam.
- Intensidade: lançando perigos (auto, intervalo 0,6 s) a intensidade é maior que parado sem perigo (manual sem `skills`).

## 6. Sons da heroína: suaves, afinados e na hora

- `Sfx.tuned_events() -> PackedStringArray` contém `hero_shot`, `player_attack`, `ability_q`, `q_dash`, `ability_w`, `ability_e`, `ability_r`, `flash`, `heal`.
- `Sfx.play(evento)` de um evento afinado põe na voz usada `pitch_scale = 2^(s/12)` com `s` inteiro (semitons sobre o som original, tratado como Dó) tal que `posmod(s - key_root, 12)` está em `scale`; `0,5 ≤ pitch_scale ≤ 2,0`. O log `sfx/<evento>` ganha `"semitones": s` e `"pitch_scale"`. Eventos não afinados ficam em `pitch_scale` 1.
- Volume efetivo (`SfxBank.volume_db + volumes[evento]`) de cada evento afinado ≤ `musica.volume_db - 6` **e** ≤ volume efetivo de `enemy_shot` - 3 (a heroína completa a batida sem cobrir a música nem o disparo inimigo). Continua ≥ -20 dB (`test_sfx_cobertura.gd`).
- Sem quantizar: o som toca na hora do comando. `Sfx.play` loga e dispara a voz na própria chamada; `cast_q` no Kiting loga `sfx/ability_q` antes de qualquer frame passar, no mesmo frame de física.

## 7. Opções: volume de música, de efeitos e mudo

`res://src/core/audio_settings.gd` (`class_name AudioSettings`, `extends RefCounted`), no mesmo molde de `GraphicsSettings`:
- `const DEFAULT_PATH = "user://audio.cfg"`, `const MUSIC = "music"`, `const SFX = "sfx"`; `static set_default_path(path)` (derruba a instância compartilhada), `static get_default_path()`, `static shared() -> AudioSettings`, `_init(path = "")`, `get_path()`.
- `get_volume(key) -> float` (linear 0..1; padrão > 0), `set_volume(key, v) -> bool` (limita a [0, 1]; chave desconhecida = false), `is_muted() -> bool` (padrão false), `set_muted(on)`, `save() -> bool`, `reload()`. Arquivo ausente ou corrompido = padrões, sem erro do motor.
- `apply()`: barramento `Music` com `volume_db = linear_to_db(v_music)` e `SFX` com `linear_to_db(v_sfx)` (±0,01 dB); volume 0 deixa o barramento mudo ou ≤ -60 dB; mudo liga o mute do `Master` (desligar desfaz).
- Tela de Opções (`res://src/ui/opcoes.tscn`): `get_volume_slider(key) -> Range` para `MUSIC` e `SFX` (valor inicial = o salvo; mover = `set_volume` com a fração `(value - min) / (max - min)`, aplica e salva na hora) e `get_mute_toggle() -> BaseButton` (alternar = `set_muted`, aplica e salva). Usa `AudioSettings.shared()`.
- No início do jogo as configurações salvas são aplicadas (o `MusicDirector` ou o `Sfx` chama `AudioSettings.shared().apply()` no `_ready`).

## 8. Balanceamento e escape (guardas)

Alinhar os ataques à grade muda o tempo dos inimigos: o balanceamento por bots (`test_balanceamento.gd`, faixas 40–80%, sementes, tabela de reação) é refeito **mudando dados** (`elos.tres`, `musica.tres`), nunca o teste nem o bot. As regras de escape do Reflexo continuam verdes.


## D-087: mixagem da trilha

O barramento `Music` ganha compressao leve, reverb e saturacao leve no `default_bus_layout.tres`; os sons da heroina ganham variacao de tom de ate +-0,6% em volta da nota do acorde (o tom continua na nota). Contrato e numeros: `tests/CONTRATO_som.md`, secao D-087 (testes em `tests/som/test_efeitos_naturais.gd`).
