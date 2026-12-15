# Fire Staff Sound Effects (LEGIT Audio)

- Autor: LEGIT Audio
- Origem: OpenGameArt, https://opengameart.org/content/fire-staff-sound-effects
- Licenca: **CC0 1.0** (dominio publico, sem atribuicao obrigatoria)
- Pacote original: `legit_audio_fire_staff_-_free.zip`, sha256
  `8c0668fdde03de52b9b201e672244992ae739438937d4bef6908d1618a86b020` (25 WAVs, 96 kHz estereo, ~143 MB)
  e `sayhello.txt`. O zip e os WAVs ficam so no disco local (no `.gitignore`); aqui estao apenas
  os trechos usados, em Ogg Vorbis mono 44,1 kHz (primeiro segundo de cada gravacao).

| Arquivo aqui | Gravacao original do pacote (`Wavs/`) |
| --- | --- |
| `fire_staff_03.ogg` | `LEGIT_FIR_Fire_Staff 3-Audio.wav` |
| `fire_staff_06.ogg` | `LEGIT_FIR_Fire_Staff 6-Audio.wav` |
| `fire_staff_07.ogg` | `LEGIT_FIR_Fire_Staff 7-Audio.wav` |
| `fire_staff_08.ogg` | `LEGIT_FIR_Fire_Staff 8-Audio.wav` |
| `fire_staff_09.ogg` | `LEGIT_FIR_Fire_Staff 9-Audio.wav` |
| `fire_staff_11.ogg` | `LEGIT_FIR_Fire_Staff 11-Audio.wav` |
| `fire_staff_13.ogg` | `LEGIT_FIR_Fire_Staff 13-Audio.wav` |
| `fire_staff_20.ogg` | `LEGIT_FIR_Fire_Staff 20-Audio.wav` |

Conversao: `ffmpeg -i <wav> -t 1.0 -ac 1 -ar 44100 -c:a libvorbis -q:a 5 -map_metadata -1 fire_staff_NN.ogg`.
Uso no jogo (D-118): `art/sons/gerar_efeitos.py` monta `hero_flame`, `enemy_shot`, `goo_throw` e
`stun_shot` a partir destes trechos; creditos em `game/assets/sons/CREDITOS.md`.
