# Contrato: playlist de musicas eletronica com erudito (D-124)

Escrito pelo testador antes do codigo (D-018, D-045). O implementador nao edita os testes; se um parecer contradizer `docs/decisoes.md` ou for impossivel, avisa o gerente.

Decisoes: D-124 (playlist), D-080 (trilha gerada e grade de ataques; vira reserva), D-102 (pausa abaixa a musica), D-081/D-118 (sons da heroina continuam), D-002 (sem alocacao por quadro, streaming), D-022 (headless).

No headless o driver de audio e dummy: os testes verificam o **contrato** (dados, API, estado, volumes), com o relogio da faixa **injetado** (`set_track_time_provider`) e o crossfade avancado por `advance(delta)`. Nao dependem de a placa de som existir.

| Teste | O que prova |
| --- | --- |
| `tests/som/test_playlist_dados.gd` | `playlist.tres` (8 faixas, campos, faixas do disco), conferencia com `CREDITOS.md`, `.import` (oggvorbisstr, `loop=false`), sem `preload` das faixas, creditos CC-BY no README e na tela de Opcoes. |
| `tests/som/test_playlist_ordem.gd` | `PlaylistOrder`: embaralhada em blocos, sem repeticao imediata, deterministica por semente. |
| `tests/som/test_playlist_tocando.gd` | Reproducao no `MusicDirector`: streaming, volume/mudo das Opcoes, abaixar na pausa, faixa do menu, crossfade, ordem nas transicoes, reserva sintetizada, sem alocacao. |
| `tests/som/test_beat_clock_faixa.gd` | `BeatClock` com deslocamento e compasso, origem do tempo (posicao do player), relogio segue a faixa, troca limpa no crossfade. |
| `tests/som/test_inimigos_na_faixa.gd` | Kiting toca a playlist; ataques na grade da faixa (nao na do tempo da partida); troca de grade no crossfade sem perder ataque. |
| `tests/_support/playlist.gd` | Apoio (carrega tudo por caminho; falta vira "contrato: ..."). |

## 1. Dados

`res://data/playlist.tres`, recurso do script `res://src/core/playlist.gd` (`class_name Playlist extends Resource`):

| Campo | Tipo | Regra |
| --- | --- | --- |
| `tracks` | `Array[PlaylistTrack]` | as 8 faixas de `game/assets/musica/playlist/*.ogg` (todo `.ogg` do diretorio esta na lista e vice-versa) |
| `crossfade_seconds` | float | 1,5..3,0 (padrao 2,0) |
| `volume_db` | float | -30..0 e `<= musica.tres.volume_db` (a mixagem dos efeitos, D-080, foi feita contra o sintetizador) |
| `menu_track_id` | String | id de uma faixa da lista (a do menu: sugestao `menu-theme-2`) |

Metodos: `credits_text() -> String` (uma linha por faixa: titulo, autor, licenca e, nas CC-BY, o link).

`res://src/core/playlist_track.gd` (`class_name PlaylistTrack extends Resource`), campos:

| Campo | Regra |
| --- | --- |
| `id` | String unica = nome do arquivo sem extensao (`subspace`, `cyberpunk-moonlight-sonata`, ...) |
| `file` | **String** (caminho `res://assets/musica/playlist/<id>.ogg`), nunca um stream embutido |
| `title`, `author` | nao vazios; `title` esta contido no titulo do CREDITOS.md |
| `source_url` | link do OpenGameArt da faixa (inicio do campo `fonte` do CREDITOS.md) |
| `license` | `"CC0"` ou `"CC-BY"`; igual ao inicio do campo licenca do CREDITOS.md (Cruise: `CC0`, a linha dupla usada como CC0) |
| `bpm` | float 60..200; igual ao bpm do CREDITOS.md (Moonlight Sonata: **108**, nao a deteccao crua 72) |
| `first_beat_offset` | float >= 0, < 4 batidas; igual a "1a batida" do CREDITOS.md (+-0,03 s) |
| `beats_per_bar` | int: **3 na Moonlight Sonata**, 4 nas demais |
| `gain_db` | float -12..12 (normaliza o volume da faixa; padrao 0) |
| `attribution` | CC-BY: texto pronto com titulo, autor, link e "CC-BY"; CC0: pode ser vazio |

Regras de licenca: so CC0 e CC-BY; a linha do CREDITOS.md de toda faixa tem `CC0` ou `CC-BY` e nenhum `-NC`, `-ND`, `-SA`. A grade (`60 / bpm / attack_subdivision`, subdivisao de `musica.tres`) de toda faixa tem pelo menos 2 frames de fisica.

## 2. Ordem: `res://src/core/playlist_order.gd`

`class_name PlaylistOrder extends RefCounted`, puro (so um `RandomNumberGenerator` com semente):
- `_init(count: int, seed: int = 0)`; `next() -> int`; `last() -> int` (-1 sem escolhas); `reset(seed: int)` (recomeca a sequencia); `avoid(i: int)` (a proxima escolha nunca e `i`).
- Embaralhamento em **blocos** ("saco"): cada bloco consecutivo de `count` escolhas e uma permutacao; nunca repete a escolha anterior, nem na fronteira entre blocos. `count == 1` sempre 0; `count == 0` devolve -1; `count == 2` alterna. Mesma semente = mesma ordem; sementes diferentes, ordens diferentes.
- O diretor usa uma instancia, com semente de `set_shuffle_seed(seed)` (padrao: aleatoria).

## 3. Reproducao: `MusicDirector`

API nova (alem da da D-080, que continua):

| Metodo | Contrato |
| --- | --- |
| `get_playlist() -> Playlist` / `set_playlist(p)` | o `playlist.tres` por padrao; `set_playlist` troca (teste da reserva) e para a playlist |
| `set_shuffle_seed(seed: int)` | semente do `PlaylistOrder` |
| `play_playlist()` | liga a playlist embaralhada. Parado: toca a primeira escolhida. Ja tocando (ex.: faixa do menu): **crossfade** para a primeira escolhida, que nao e a faixa atual. Com a playlist vazia: nada de faixa, vale a reserva (secao 6) |
| `play_menu_track()` | toca `menu_track_id` (com crossfade se ja tocava outra); essa faixa conta como a ultima escolha (`avoid`), entao a primeira da partida e outra |
| `play_track(id)` | toca a faixa `id` ja (sem crossfade, para testes); id desconhecido: nao muda nada. Conta como a ultima escolha |
| `stop_playlist()` | para tudo |
| `is_playlist_active() -> bool` | ha faixa tocando |
| `is_synth_audible() -> bool` | `true` so quando nao ha playlist ativa (reserva); `false` com playlist |
| `get_current_track_id() -> String` / `get_current_track() -> PlaylistTrack` | a faixa **dona da grade** (vira a entrante no meio do crossfade); `""`/`null` sem playlist ativa |
| `get_incoming_track_id() -> String` | a que entra durante o crossfade; `""` fora dele |
| `get_playlist_players() -> Array[AudioStreamPlayer]` | **exatamente 2**, filhos do diretor, barramento `Music`, criados uma vez |
| `get_current_player() -> AudioStreamPlayer` | o player da faixa atual |
| `get_track_length() -> float` | duracao (s) da faixa atual (`stream.get_length()`) |
| `advance(delta: float)` | um passo da maquina (chamado pelo `_process` com o delta real): decide o inicio do crossfade, avanca o fade (so volume; aqui o delta e permitido), troca a grade no meio e para a faixa que saiu no fim |
| `is_crossfading() -> bool` / `get_crossfade_progress() -> float` | 0..1, monotono |
| `set_duck_db(db)` / `get_duck_db()` | abaixa **todos** os players de musica em `db` (D-102); 0 desfaz |
| `get_music_db() -> float` | nivel (dB, antes do barramento) da musica audivel: `volume_db da playlist + gain_db da faixa - duck` (reserva: `musica.volume_db - duck`) |

**Streaming (D-002):** cada player recebe um `AudioStreamOggVorbis` carregado sob demanda do caminho de `track.file` (nunca `preload` das faixas; `music_director.gd` nao contem `assets/musica/playlist`). Os dois players seguram no maximo as duas faixas da vez. Carregar a proxima pode ser antes do fade (`ResourceLoader.load_threaded_request`) e fora do caminho por quadro.

**Volume:** o player da faixa atual tem `volume_db = playlist.volume_db + track.gain_db - duck`; o volume e o mudo das Opcoes (D-080) valem sem codigo extra porque os players estao no barramento `Music` (`AudioSettings.apply()` continua no `_ready`).

**Crossfade:**
- Comeca quando `get_track_time() >= get_track_length() - crossfade_seconds` (relogio da secao 4), escolhendo a proxima do `PlaylistOrder` (nunca igual a atual); a entrante comeca do zero no outro player.
- Dura `crossfade_seconds` (+-0,1 s) contado pelos `advance(delta)`. As duas tocam durante o fade; a saida desce, a entrada sobe; **sem buraco**: a mais alta das duas fica a menos de 6 dB do nivel cheio o tempo todo (sugestao: potencia constante).
- No **meio** (progresso >= 0,5) a grade passa para a da entrante (`get_current_track_id()` vira o id dela). No fim a que saiu para (`playing == false`) e a entrante esta no nivel cheio.
- Pausa (D-102): o modo chama `set_duck_db` (a musica continua tocando, mais baixa; o tempo da partida congela, entao nenhum ataque novo comeca; a grade e a do audio, sem deriva ao continuar). O menu de pausa deixa de mexer em `get_player().volume_db` e usa `set_duck_db`/`get_duck_db`.

**Quem liga:** o `KitingMode` chama `play_playlist()` ao iniciar a partida (nao a cada reinicio de nivel); o **menu** (`menu.tscn`) chama `play_menu_track()` ao abrir (sugestao: `menu-theme-2`). Risco conhecido: a D-122 mexe no menu; o teste do menu esta nos testes do menu da D-122, nao aqui. O diretor **nao** liga a playlist sozinho no `_ready` (os testes de sintetizador chamam `render_block` direto).

## 4. Relogio de batidas

`BeatClock` continua **puro** (so calcula do tempo recebido; proibido `Time.`, `OS.get_ticks`, `get_ticks_`, `AudioServer`, `randf`, `randi`). Novidades, mantendo `offset = 0` e `beats_per_bar = 4` como padrao (os testes antigos de `test_beat_clock.gd` valem):
- `_init(bpm = 120, subdivision = 1, offset = 0.0, beats_per_bar = 4)`; propriedades `offset`, `beats_per_bar`.
- `configure(bpm, subdivision, offset, beats_per_bar)`: muda **no lugar** (sem alocar).
- `static from_track(t: PlaylistTrack, subdivision: int) -> BeatClock`. `from_params` continua.
- Tempo `t` = segundos desde o inicio do arquivo; a batida k cai em `offset + k * 60/bpm`. `beat_at`, `grid_index_at`, `next_grid_time`, `time_to_next_beat`, `is_on_grid`, `crossed_grid` contam a partir do `offset` (antes dele `beat_at` e negativo; `next_grid_time` devolve pontos `offset + k*grade`, k inteiro, tambem negativo, com a tolerancia de 1e-6).
- `bar_at(t) -> int` e `beat_in_bar_at(t) -> int` (0-based) pelo `beats_per_bar`.

**Origem do tempo:** `MusicDirector.get_track_time() -> float` = `player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()`, limitado a >= 0, do player da faixa atual. **Nada de delta acumulado** no corpo dessa funcao (nao pode ter `delta`, `+=`, `Time.`, `get_ticks`). `set_track_time_provider(c: Callable)` injeta um relogio (`func() -> float`, tempo da faixa **atual**) para os testes; `Callable()` limpa. Sem playlist (reserva), `get_track_time()` = `get_match_time()` (o sintetizador ja anda no tempo da partida, `follow_match_time`).

**Relogio do diretor:** `get_beat_clock() -> BeatClock` e **uma instancia so**, do diretor, reconfigurada no lugar quando a faixa atual muda (`play_track`, meio do crossfade): bpm, offset e compasso da faixa, subdivisao = `attack_subdivision` de `musica.tres`. Sem playlist: bpm de `musica.tres`, `offset == 0`.

**Troca limpa:** na troca da grade, usando `crossed_grid(get_track_time(), dt)` a cada passo: cada (faixa, indice da grade) dispara **no maximo uma vez** (sem disparo duplo) e nenhum intervalo entre disparos passa de **uma batida** (da mais lenta das duas faixas) + 1 frame.

## 5. Modos

- `get_beat_clock()` do Kiting devolve o relogio do diretor (**mesma instancia**, `assert_same`), nao uma copia feita no `_ready`; `kiting_enemy.beat` idem.
- O inicio de cada ataque inimigo cai num ponto da grade **da faixa tocando no tempo da faixa** (`get_track_time()`), tolerancia +-1 frame de fisica (a regra da D-080 com o tempo da faixa no lugar do tempo da partida). Tempo ate o ponto: `next_grid_time(track_time) - track_time`, convertido em tempo da partida (`elapsed + esse intervalo`). A duracao do windup e a regra "primeiro ataque em ate `grade + 2 frames`" nao mudam.
- `music/enemy_hit(voice, grid_t)`: `grid_t` continua em **tempo da partida** (ponto da grade convertido), de modo que a voz do sintetizador/log segue como antes; `music/enemy_hit` por `combat/projectile_fired` continua 1 para 1.
- Troca de faixa no meio da partida: ataques antes do meio do crossfade na grade da antiga, depois na da nova; nenhum ataque se perde.
- `get_music_time()` continua = tempo da partida. `follow_match_time(t)` continua sendo chamado (alimenta a reserva e `get_match_time`).
- Os sons da heroina continuam afinados pela escala de `musica.tres` (D-081); as faixas da playlist nao tem tonalidade em dados. Nao testado nem mudado aqui (pergunta ao gerente).

## 6. Reserva sintetizada (D-080)

`musica.tres`, `render_block`, o `AudioStreamGenerator` (`get_player()`) e toda a API da D-080 ficam. Com a playlist **vazia** (`set_playlist(Playlist.new())`), `play_playlist()` nao ativa playlist, `is_synth_audible() == true`, `get_current_track_id() == ""`, o relogio e o de `musica.tres` e `get_track_time()` = tempo da partida. Com playlist ativa o sintetizador nao e a musica principal (`is_synth_audible() == false`); se o implementador quiser manter as vozes de percussao do disparo inimigo (`enemy_hit`) tocando por cima, a escolha e dele (o log e a contagem continuam).

## 7. Performance

`advance`, `get_track_time`, `get_beat_clock` e `get_music_db` nao usam `.new(`, `.duplicate(`, `PackedFloat32Array(`, `PackedVector2Array(`, `.append(`, `.resize(`, `load(`; 300 passos longe de uma troca nao mudam `Performance.OBJECT_COUNT`. Carregar o stream da proxima faixa acontece uma vez por troca, fora desses corpos.

## 8. Importacao dos OGG

Cada `playlist/*.ogg` tem o `.ogg.import` **no git** (como os `.wav` dos sons), com `importer="oggvorbisstr"` e `loop=false`; `load()` devolve `AudioStreamOggVorbis` com `loop == false` e duracao > 60 s. (O OGG ja e streaming; o contrato e nao desligar isso nem pre-carregar.) Os `.import` ainda nao foram gerados: rodar o import do projeto e comitar.

## 9. Creditos (atribuicao CC-BY)

Tres faixas sao CC-BY (Epic Journey, Classic Modern, Menu Theme 2) e exigem atribuicao. Dois lugares:
1. **README.md**, secao "Creditos": para cada faixa CC-BY, titulo, autor, link e a licenca `CC-BY` (e uma linha para as CC0, opcional).
2. **Tela de Opcoes** (`res://src/ui/opcoes.tscn`, nao depende do menu da D-122): `get_credits_button() -> BaseButton` (rotulo "Creditos"), `get_credits_panel() -> Control` (comeca fechado; apertar o botao o abre), `get_credits_text() -> String` com `Playlist.credits_text()` (titulo, autor e link de cada CC-BY). Se a D-122 trouxer uma tela "Sobre/Creditos", ela pode reaproveitar `credits_text()`; o teste so exige a das Opcoes.
`assets/musica/CREDITOS.md` continua a fonte (os testes comparam os dados com ele).

## 10. Testes travados que mudaram (e por que)

- `tests/_support/musica.gd::mode_grid`: com a playlist tocando, o relogio do modo e o da faixa atual (bpm da faixa, subdivisao de `musica.tres`), nao o de `musica.tres`. Sem playlist, igual a antes. Novo `reset_music_state()`.
- `tests/som/test_inimigos_no_tempo.gd`: herda de `_support/playlist.gd`; cada partida fixa a faixa (`play_track("subspace")`) e injeta o relogio `tempo da partida + 0,37 s`; a conferencia "na grade" passa a usar o tempo da faixa (`t + 0,37 - offset`) em vez de `t`. Motivo: a grade agora e a da faixa e do audio, nao a de `musica.tres` contada do tempo 0.
- `tests/pausa/test_pausa_esc.gd::_music_db`: le `MusicDirector.get_music_db()` (nivel da musica audivel com o abaixamento) em vez de `get_player().volume_db` (o player do sintetizador nao e mais a musica). Mesmas regras (>= 3 dB abaixo na pausa; volta em +-0,5 dB).
- `tests/CONTRATO_musica.md` e `tests/CONTRATO_pausa_esc.md`: notas apontando para este contrato.
- Sem mudanca: `test_musica.gd` (o sintetizador continua como reserva), `test_beat_clock.gd`, `test_heroina_afinada.gd`, `test_opcoes_audio.gd`, `test_sfx*.gd`.
