# Contrato: som da v1 (D-034)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo testador antes do código. O implementador não edita `tests/som/test_sfx.gd`.
Decisões: D-034 (som: ataques, acertos, last hit, início/fim de fase), D-002 (performance: nada de alocação por som), D-021 (log estruturado).

No headless o driver de áudio é dummy, então os testes verificam o **contrato** (mapa de eventos, pool, log), não a saída de áudio.

## Autoload `Sfx`
- `project.godot`: `Sfx="*res://src/core/sfx.gd"` (nó `/root/Sfx`).
- `const POOL_SIZE: int` (1..32). O pool é feito de `AudioStreamPlayer` (som sem posição) e/ou `AudioStreamPlayer3D` (som posicional), **filhos do Sfx, criados uma vez no `_ready`**. `pool_size() -> int` == `POOL_SIZE` == número desses players. Nunca cresce: com o pool cheio, rouba a voz mais antiga. `play()` não cria nós.
- Streams carregados uma vez (no `_ready`/preload), nunca `load()` por `play()`.
- `play(event: String, position: Vector3 = Vector3.INF)`:
  - evento conhecido: toca o stream do evento e faz `Log.event("sfx", event, {...})` (um por chamada, mesmo roubando voz).
  - `position != Vector3.INF`: usa um `AudioStreamPlayer3D` do pool posicionado em `position` (global), com `stream` = o stream do evento.
  - evento desconhecido: não toca, não loga `sfx/<evento>`, faz `Log.warn("sfx", "unknown_event", {"event": event})`.
- `events() -> PackedStringArray`: os eventos mapeados.
- `stream_path(event) -> String`: caminho do arquivo do evento (`""` se desconhecido).

## Dados e arquivos
- Mapa evento → arquivo em `res://data/sons.tres` (recurso de dados; nada de caminhos soltos no código).
- Arquivos em `res://assets/sons/` (`.ogg` ou `.wav`), cada um carrega como `AudioStream`.
- **Licença:** todo som é original (gerado pelo projeto, ex.: script de síntese versionado) ou CC0. `res://assets/sons/CREDITOS.md` cita **cada arquivo** com a origem e a licença, e contém o texto `CC0`. Nada de sons com atribuição obrigatória, não-comercial ou de jogos existentes (D-013). Baixar sons de fora exige o "sim" do usuário (regra do projeto).

## Eventos obrigatórios (todos em `events()`)
| Evento | Quando toca (uma vez por ocorrência) |
| --- | --- |
| `player_attack` | ataque básico do jogador acerta (mesmo momento do log `combat/player_attack_landed`) |
| `player_hit` | jogador leva acerto (mesmo momento de `combat/hit_taken`) |
| `phase_start` | início de cada fase do Kiting (`kiting/phase_started`), incluindo a fase 1 |
| `phase_cleared` | fase do Kiting limpa (todos os inimigos mortos) |
| `match_end` | fim da partida do Kiting (`kiting/ended`), uma vez |
| `ability_q`, `ability_e`, `ability_r` | `cast_q/cast_e/cast_r` com efeito (em recarga não toca) |
| `flash`, `heal` | `cast_flash` / `cast_heal` com efeito (em recarga não toca) |

Sons de jogo devem passar a posição do evento (jogador/alvo) quando fizer sentido; `phase_*` e `match_end` podem ser sem posição.

## Setup usado pelos testes (já existente)
Kiting: `elo`, `player_pos`, `enemies`, `enemies_passive`, `phase`.

**D-077:** os eventos `last_hit` (Farm) e `tower_shot` (torre do Wave) saíram com os modos: não estão mais nos eventos obrigatórios e não podem continuar mapeados em `sons.tres` (`tests/guardrails/test_remocao_d077.gd`). O arquivo de som em si pode ficar ou sair (se sair, sai também de `CREDITOS.md`).

---

# D-058: sons reais (Kenney CC0) e cobertura maior

Substitui D-046 (sons gerados). Testes novos em `tests/som/test_sfx_cobertura.gd` (os de `test_sfx.gd` continuam valendo sem mudança).

## Eventos novos (todos em `events()`, um `sfx/<evento>` por ocorrência)
| Evento | Quando toca |
| --- | --- |
| `hero_shot` | o projétil do ataque básico do herói **sai** (`HeroFx.fire_attack`). Diferente de `player_attack`, que toca na chegada. Um por projétil: depois que todos chegam, `hero_shot` == número de `combat/player_attack_landed`. O projétil do E não toca `hero_shot`. |
| `q_dash` | início do avanço do Q (`cast_q` com efeito). `ability_q` continua sendo logado no mesmo momento (podem apontar para o mesmo arquivo). Em recarga, nenhum dos dois toca. |
| `enemy_shot` | atirador do Kiting dispara (mesmo momento de `combat/projectile_fired`). |
| `skill_warn` | aviso de habilidade do Reflexo aparece (mesmo momento de `reflexo/warn`). |
| `ui_click` | qualquer `Button` das telas de menu, resultado, histórico e controles é apertado (sinal `pressed`); um por clique. Sugestão: ligar em `UiStyle.button`. |
| `ui_hover` | opcional (não testado). |

## Arquivos reais
- Todo caminho do mapa (`res://data/sons.tres`) fica em `res://assets/sons/`.
- `CREDITOS.md`: a linha que cita cada arquivo mapeado contém `Kenney` + o nome do pacote e `CC0`, e não contém `gerado`.
- Nenhum arquivo mapeado é um dos `.wav` gerados por `art/sons/gerar_sons.py` (o teste compara o MD5 com os 11 arquivos gerados que existiam antes de D-058), mesmo que tenha sido renomeado.
- Cada stream tem duração (`AudioStream.get_length()`) entre 0,05 s e 2,0 s.
- A pasta `game/assets/sons/` inteira (sem contar `.import`) soma menos de 15 MB.
- Os originais baixados ficam em `art/vendor/kenney/` (não testado aqui).

## Volume
- `SfxBank.volume_db` fica entre -20 e 0 dB.
- Opcional: `SfxBank.volumes: Dictionary[String, float]`, ajuste em dB por evento (somado a `volume_db`). Se existir, só tem eventos conhecidos e cada `volume_db + volumes[evento]` fica entre -20 e 0 dB. Sem o dicionário, vale só `volume_db`.

---

# D-080: trilha gerada e heroína afinada

Contrato completo em `tests/CONTRATO_musica.md`. O que muda para o `Sfx` (testes novos em `tests/som/test_heroina_afinada.gd` e `tests/som/test_musica.gd`; `test_sfx.gd` e `test_sfx_cobertura.gd` continuam valendo sem mudança, nada deles contradiz a D-080):
- Todas as vozes do pool tocam no barramento `SFX` (o `default_bus_layout.tres` tem `Master`, `Music`, `SFX`).
- `tuned_events()`: os sons da heroína (`hero_shot`, `player_attack`, `ability_q`, `q_dash`, `ability_w`, `ability_e`, `ability_r`, `flash`, `heal`) tocam com `pitch_scale = 2^(s/12)`, `s` numa nota da escala de `musica.tres`; o log `sfx/<evento>` ganha `semitones` e `pitch_scale`. Os outros eventos ficam em `pitch_scale` 1.
- Volume efetivo de cada som da heroína ≤ `musica.volume_db - 6` e ≤ volume efetivo de `enemy_shot` - 3 (continua ≥ -20 dB, regra da D-058).
- Nada é quantizado no `Sfx`: o som toca e loga na própria chamada de `play()` (mesmo frame do comando).


## Sons da heroina audiveis (bug do usuario: "as habilidades do campeao nao estao com nenhum som")

Testes: `tests/som/test_som_habilidades_audivel.gd`. Aqui o teste mede a **saida de audio**: um `AudioEffectCapture` no barramento `SFX` (antes do fader) le o que o mixer produziu (o driver Dummy do headless mixa em tempo real; nada sai no alto-falante). As opcoes usadas sao as padrao do `AudioSettings` (arquivo inexistente; o do jogador nao e lido nem gravado) e o `after_each` reaplica `AudioSettings.shared()`.

Causa medida: `Sfx.play()` e chamado e uma voz toca o `.wav` certo no `SFX`, mas o nivel que sai e 10 a 25 dB abaixo dos outros efeitos. Somam-se o volume do banco (-15 dB), o som posicional (`AudioStreamPlayer3D`, ouvinte na camera a 30 m, `unit_size` 18) e o filtro de atenuacao padrao do `AudioStreamPlayer3D` (5 kHz, -24 dB), que corta a bateria suave da D-081, quase toda aguda (hi-hat, shaker, crash, brush: 70-80% da energia acima de 5 kHz). Picos hoje: W -36, R -34, Q -28, ataque basico -27, Flash -26, Heal -27 dBFS (E, um tom grave tocado no inimigo, ja passa). Os `.wav` importam bem (QOA, com amostras), o `SFX` nao esta mudo e o export inclui tudo (`all_resources`).

- Cada acao da heroina feita pela API real do `Player` (`command_attack` no ataque basico, `cast_q`, `cast_w`, `cast_e`, `cast_r`, `cast_flash`, `cast_heal`) no Kiting (todas) e no Reflexo (Q, W, R, Flash, Heal) da um pico >= **-25 dBFS** no barramento `SFX` (antes do fader) em ate 0,7 s, e alguma voz do `Sfx` comeca a tocar.
- Continua valendo a D-080 (`test_heroina_afinada.gd`): volume do banco de cada som da heroina <= `musica.volume_db - 6` e <= `enemy_shot - 3`. Ou seja, a correcao nao e so subir o volume: o caminho natural e tocar os sons da propria heroina sem a atenuacao/filtro de distancia (voz sem posicao, ou 3D com `attenuation_model = ATTENUATION_DISABLED` e `attenuation_filter_db = 0`), e ajustar o R (crash), que sem posicao fica perto de -24 dBFS, dentro da margem da D-080.
- Guardas (ja passam): opcoes padrao deixam `SFX` e `Master` sem mudo e `SFX` > -30 dB indo para o `Master`; os `.wav` dos eventos da heroina existem, carregam como `AudioStreamWAV` com amostras; cada habilidade poe uma voz do `Sfx` tocando o stream do evento no `SFX` com `pitch_scale > 0` e `volume_db > -30`.

---

# D-087: efeitos sonoros menos artificiais

Testes: `tests/som/test_efeitos_naturais.gd` (medidas em `tests/_support/audio_wav.gd`). Refina a D-081: os efeitos continuam bateria eletronica suave e afinada (D-080/D-081), mas partem de gravacoes reais. As medidas leem o `.wav`-fonte do disco (RIFF), nunca tocam audio. Continuam valendo `test_sfx.gd`, `test_sfx_cobertura.gd`, `test_musica.gd`, `test_som_habilidades_audivel.gd` e `test_heroina_afinada.gd` (este com uma unica mudanca de tolerancia, abaixo).

## 1. Origem: script versionado + FFmpeg + gravacoes Kenney CC0
- `art/sons/gerar_efeitos.py` monta **todos** os arquivos mapeados em `data/sons.tres` (heroina e jogo) a partir das gravacoes de `art/vendor/kenney/<pacote>/Audio/*.ogg`, tratando-as com o FFmpeg. O texto do script cita `ffmpeg`, o nome de cada arquivo que gera e cada gravacao de origem, e usa os filtros do tratamento da D-087: `acompressor` (compressao leve), `loudnorm`/`ebur128`/`volumedetect` (normalizacao de loudness), `aecho` ou `afir` (cauda curta de ambiencia/reverb) e algum EQ (`equalizer`, `highpass`, `lowpass`, `highshelf`, `lowshelf`, `treble` ou `bass`). Camadas: transiente real + corpo (o corpo tambem vem de gravacao, ou leva bastante dela: ver item 4).
- `CREDITOS.md`: a linha de cada arquivo mapeado cita `art/sons/gerar_efeitos.py`, pelo menos uma gravacao de origem `nome.ogg` (que existe em `art/vendor/kenney/<pacote>/Audio/` e aparece no script), `Kenney` + pacote e `CC0` (D-058), e **nao** cita `bateria_heroina.py` nem a palavra `gerado` (regra da D-058: use "montado"/"tratado").
- Todo arquivo mapeado e `.wav` PCM 16 bits, 44,1 ou 48 kHz, mono ou estereo (os `.ogg` atuais viram `.wav` tratados; o `sons.tres` aponta para eles). Os limites da D-058 continuam: 0,05..2,0 s cada, pasta < 15 MB.

## 2. Nivel consistente
- Pico (qualquer canal) entre **-6 e -1 dBFS** (sem clipping).
- **Nivel ativo** = energia media dos blocos de 10 ms que ficam ate 20 dB abaixo do bloco mais alto (porta relativa; a cauda nao conta). Em cada categoria, cada arquivo fica a **+-4 dB da mediana** da categoria. Categorias: `heroina` = `Sfx.tuned_events()`; `interface` = `ui_click`, `phase_start`, `phase_cleared`, `match_end`; `jogo` = o resto (`enemy_shot`, `player_hit`, `skill_warn`, `bubble_pop`...). O balanco entre eventos continua no `sons.tres` (`volume_db`/`volumes`).

## 3. Envelope natural, sem DC
- Comeca na hora: primeira amostra acima de -50 dBFS em ate **10 ms**.
- Ataque rapido: o bloco de 10 ms mais alto comeca em ate **100 ms**. Excecao, sons que crescem (`q_dash`, `ability_w`, `ability_r`): pico ate **75%** da duracao (sobra cauda depois do pico).
- Cauda curta de ambiencia: RMS dos **ultimos 20%** do arquivo entre **-50 e -12 dB** do nivel ativo (nem silencio digital, nem som ainda alto no fim).
- Sem corte seco: pico dos **ultimos 5 ms <= -40 dBFS**; depois do bloco mais alto, nenhuma queda maior que **24 dB** entre blocos de 10 ms consecutivos (piso -70 dBFS).
- DC: |media das amostras| <= **0,003**.

## 4. Sons da heroina nao soam como tom puro
- **Residuo espectral** (Hann 1024, passo 512, faixa 150 Hz-15 kHz, so quadros ate 20 dB abaixo do mais alto): energia fora dos **12 bins mais fortes** sobre a energia da faixa, em dB, mediana dos quadros. Cada arquivo da heroina tem residuo **>= -35 dB**. Referencia: seno puro ~ -60 dB, soma de 3 senos ~ -37 dB (os dois reprovam, autoverificado no teste), ruido ~ -1 dB. Um corpo tonal precisa vir de gravacao com textura (ataque, ruido de sala, reverb) e nao de oscilador limpo.

## 5. Variacao por disparo (`Sfx`)
- `Sfx.seed_variation(seed: int)`: semeia o gerador **proprio** da variacao (um `RandomNumberGenerator` do `Sfx`, nao o global; `seed()` global nao muda o resultado). Mesma semente -> mesma sequencia; outra semente -> outra. Fora dos testes, o `Sfx` comeca com semente aleatoria.
- Cada `play()` sorteia:
  - `volume_jitter_db` uniforme em **[-1,5; +1,5] dB**: `voz.volume_db = nivel do evento no banco + volume_jitter_db` (o nivel do banco nao muda; as regras da D-058/D-080 continuam sobre o banco).
  - `pitch_jitter` (relativo): eventos comuns em **[-3%; +3%]**; sons afinados da heroina (`tuned_events`) em **[-0,6%; +0,6%]** (~ +-10 cents); `enemy_shot` (elemento ritmico da trilha, D-080) **0** (continua com `pitch_scale` 1).
- **Afinacao x variacao:** primeiro o `Sfx` escolhe os semitons na nota do acorde (D-080, igual a hoje); depois multiplica: `pitch_scale = 2^(semitons/12) x (1 + pitch_jitter)`. Como +-0,6% e menos de 1/8 de semitom, o tom continua na nota do acorde: `round(12 x log2(pitch_scale)) == semitons`.
- O log `sfx/<evento>` de todo evento ganha `pitch_scale` (o da voz), `pitch_jitter`, `volume_db` (o da voz) e `volume_jitter_db`; os afinados continuam com `semitones`. A voz que tocou tem exatamente esses `pitch_scale` e `volume_db`.
- Mudanca coerente em teste travado: `test_heroina_afinada.gd::test_pitch_cai_numa_nota_da_escala_da_trilha` passa a aceitar `pitch_scale = 2^(s/12) x (1 +- 0,006)` (antes `+- 0,001`). O resto do teste (nota da escala, uma oitava, a voz com o `pitch_scale` do log, log na hora do comando) fica igual.

## 6. Mixagem nos barramentos (`default_bus_layout.tres`)
- `Music`: `AudioEffectCompressor` ligado (ratio 1,5..4; threshold -30..-6 dB; gain -6..6 dB), `AudioEffectReverb` ligado (wet 0,03..0,3; dry >= 0,7; room_size <= 0,7) e saturacao leve `AudioEffectDistortion` ligada (drive 0,01..0,3; post_gain <= 0).
- `SFX`: `AudioEffectReverb` curto ligado (room_size <= 0,4; wet 0,02..0,25; dry >= 0,8; predelay <= 50 ms).
- Os efeitos estao no arquivo do layout (nao criados por codigo) e ativos no `AudioServer`. `Music` e `SFX` continuam mandando para o `Master` (D-080).

## 7. Heroina continua bateria eletronica suave e audivel
- Cada evento da heroina tem som proprio (nao reaproveita arquivo de evento do jogo) e dura 0,05..1,0 s.
- Continua valendo `test_som_habilidades_audivel.gd` (pico >= -25 dBFS no SFX): com o pico do arquivo em -6..-1 dBFS, a variacao de -1,5 dB e o reverb no SFX, deixe margem.
- Continua valendo `test_heroina_afinada.gd` (heroina <= musica - 6 dB e <= `enemy_shot` - 3 dB no banco).
