"""D-087: builds every sound effect of the game from real Kenney CC0 recordings with FFmpeg.

Assets are code: this script writes every file mapped in game/data/sons.tres
(game/assets/sons/*.wav, 16-bit PCM, mono, 44.1 kHz). Each sound is a small mix of
recordings vendored in art/vendor/kenney/<pack>/Audio/ (credits: game/assets/sons/CREDITOS.md):

  1. layers   - a real transient + a real body (atrim, asetrate pitch, areverse, fades, adelay);
  2. EQ       - gentle highpass/lowpass/equalizer per sound;
  3. glue     - light acompressor;
  4. space    - a short room tail: afir convolution with a decaying pink-noise impulse
                response (rendered by ffmpeg anoisesrc), mixed in quietly;
  5. length   - the file ends where the room tail sits ~30 dB under the active level,
                with a clean afade at the end and no leading silence;
  6. level    - volumedetect reads the peak, the active level (10 ms blocks gated 20 dB
                under the loudest) is measured here, and one gain per file puts every file of
                a category on the same active level with the peak inside -6..-1 dBFS.

The hero sounds (D-080/D-081) stay soft electronic drum elements, roughly centred on C (the
Sfx autoload pitches them onto the chord of the soundtrack), but every layer is a recording,
so they do not sound like pure tones (D-087, spectral residual >= -35 dB).

Run from the repository root:   python art/sons/gerar_efeitos.py [file.wav ...] [--report]
Needs only the Python standard library plus ffmpeg on PATH (or FFMPEG_BIN).

D-118: the fire sounds (hero_flame, enemy_shot, goo_throw, stun_shot) are made from the CC0 pack
"Fire Staff Sound Effects" by LEGIT Audio (OpenGameArt), kept as small mono Ogg Vorbis excerpts in
art/vendor/legit_audio_fire_staff/ (fire_staff_NN.ogg = "LEGIT_FIR_Fire_Staff NN-Audio.wav" of the
pack, first second). The footsteps (step_stone_*, step_grass_*) come from the Kenney Impact Sounds
footstep_concrete_* / footstep_grass_* recordings.
Deterministic: same recordings, same ffmpeg, same bytes.
"""

import cmath
import math
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import wave

RATE = 44100
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
KENNEY = os.path.join(ROOT, "art", "vendor", "kenney")
FIRE_PACK = "legit_audio_fire_staff"
FIRE_DIR = os.path.join(ROOT, "art", "vendor", FIRE_PACK)
OUT = os.path.join(ROOT, "game", "assets", "sons")

PEAK_LO_DB, PEAK_HI_DB = -5.5, -1.5   # contract: -6..-1 dBFS, with margin
# Hero hits play 15 dB under the bank level (D-080) and must still reach -25 dBFS on the SFX
# bus with -1.5 dB of jitter (test_som_habilidades_audivel): their peaks stay near the top.
PEAK_LO_BY_CAT = {"heroina": -3.0}
PEAK_FIRST_CATS = ("heroina",)
LEVEL_TOL_DB = 3.0                    # contract: +-4 dB around the category median
PEAK_AIM_DB = -3.0                    # where a typical file's peak lands (when there is room)
TAIL_AIM_DB = -30.0                   # last 20 % of the file vs. the active level
HERO_MAX_S = 0.95                     # D-081: hero sounds are short hits (<= 1 s)
GAME_MAX_S = 1.9                      # D-058: <= 2 s
MIN_S = 0.06
FADE_OUT_FRAC = 0.18                  # final afade, fraction of the length
LEAD_KEEP_S = 0.001                   # pre-roll kept before the first audible sample
LEAD_REL_DB = -44.0                   # "audible" = this far under the file's own peak
ROOM_TAU_S = 0.065                    # room decay time constant (RT60 ~ 0.45 s): small room
ROOM_PREDELAY_MS = 6
ROOM_CAL_DB = 26.0                    # afir normalises the IR; this brings the wet back to the dry level


def L(pack, name, gain=0.0, start=0.0, dur=None, pitch=1.0, delay_ms=0, reverse=False,
      fade_in=0.0, fade_out=0.004, filt=""):
    """One layer: a slice of a Kenney recording with its own treatment."""
    return dict(pack=pack, name=name, gain=gain, start=start, dur=dur, pitch=pitch,
                delay_ms=delay_ms, reverse=reverse, fade_in=fade_in, fade_out=fade_out, filt=filt)


IMP, UI, RPG, SCI = "impact-sounds", "interface-sounds", "rpg-audio", "sci-fi-sounds"
FIRE = FIRE_PACK  # D-118: LEGIT Audio, Fire Staff Sound Effects (CC0)

# Default glue/space; a sound can override "comp", "eq", "room" (wet dB) and "room_s".
COMP = "acompressor=threshold=-20dB:ratio=2.5:attack=4:release=90:knee=4:makeup=1"
# Hero hits sit under the music (D-080): the glue plus a fast peak catcher keeps their crest
# factor low, so they read louder at the same peak.
# (alimiter with 1.5 ms look-ahead, delay compensated: shaves only the first clicks of a hit;
# input peak sits at -1 dBFS here, the limit at -6 dBFS)
PEAK_CATCH = "alimiter=limit=0.5:attack=1.5:release=25:level=disabled:latency=1"
HERO_COMP = PEAK_CATCH + "," + COMP
# Short hits (rim, hat, tom, zap): a harder look-ahead limit on the first click, so the body
# that follows (what is still sounding 30-250 ms after the command, over the music) sits
# within a few dB of the peak; the sound stays a soft hit, not a needle.
HIT_CATCH = "alimiter=limit=0.25:attack=2:release=40:level=disabled:latency=1"
HIT_COMP = HIT_CATCH + "," + COMP
# Sustained bodies (tom, zap): only a light glue, so the hit keeps its punch over the body.
COMP_LIGHT = "acompressor=threshold=-12dB:ratio=1.8:attack=8:release=120:knee=4:makeup=1"
# Flam of a clap: firm and fast, so the three hits read as one.
COMP_CLAP = HIT_CATCH + ",acompressor=threshold=-32dB:ratio=6:attack=0.3:release=50:knee=3:makeup=1"
# Peaky grains (coins, cloth, claps): a faster, firmer acompressor evens the crest factor.
COMP_GRAINS = HIT_CATCH + ",acompressor=threshold=-26dB:ratio=4:attack=0.5:release=60:knee=3:makeup=1"

SOUNDS = {
    # --- hero: soft electronic drum elements (D-081), one per action -----------------------
    "hero_rim.wav": dict(cat="heroina", desc="ataque basico: rimshot suave", layers=[
        L(IMP, "impactGeneric_light_000.ogg", -6, dur=0.06, filt="highpass=f=900"),
        L(IMP, "impactPlate_light_000.ogg", 3, dur=0.4, pitch=0.96, fade_out=0.15, filt="highpass=f=300,lowpass=f=6000"),
    ], eq="equalizer=f=2400:t=q:w=1.2:g=2", comp=HIT_COMP),
    "hero_flame.wav": dict(cat="heroina", max_s=0.30, desc="projetil da heroina: chama lancada, suave", layers=[
        L(FIRE, "fire_staff_11.ogg", 0, dur=0.28, fade_out=0.2, fade_in=0.006, filt="highpass=f=350,lowpass=f=4800"),
        L(FIRE, "fire_staff_03.ogg", -9, dur=0.26, fade_out=0.2, fade_in=0.02, delay_ms=8, filt="highpass=f=250,lowpass=f=3200"),
    ], eq="highshelf=f=5000:g=-3", comp=HIT_COMP),
    # D-126: one shot per weapon = the hero_flame base (same two LEGIT recordings) + an own
    # Kenney layer that says what the weapon is. Same length cap and level as hero_flame.
    "hero_shot_jato_agua.wav": dict(cat="heroina", max_s=0.30, peak=-3.0, desc="Jato d'Agua: chama + gota d'agua", layers=[
        L(FIRE, "fire_staff_11.ogg", -2, dur=0.26, fade_out=0.2, fade_in=0.006, filt="highpass=f=350,lowpass=f=4800"),
        L(FIRE, "fire_staff_03.ogg", -10, dur=0.24, fade_out=0.2, fade_in=0.02, delay_ms=8, filt="highpass=f=250,lowpass=f=3200"),
        L(UI, "drop_002.ogg", -3, dur=0.2, fade_out=0.08, filt="highpass=f=300,lowpass=f=6000"),
    ], eq="highshelf=f=5000:g=-3", comp=HIT_COMP),
    "hero_shot_arco_longo.wav": dict(cat="heroina", max_s=0.30, desc="Arco Longo: chama + corda e assobio", layers=[
        L(FIRE, "fire_staff_11.ogg", -5, dur=0.24, fade_out=0.2, fade_in=0.006, filt="highpass=f=450,lowpass=f=4800"),
        L(FIRE, "fire_staff_03.ogg", -12, dur=0.22, fade_out=0.18, fade_in=0.02, delay_ms=8, filt="highpass=f=300,lowpass=f=3200"),
        L(RPG, "knifeSlice.ogg", -2, dur=0.22, fade_out=0.12, filt="highpass=f=900"),
        L(IMP, "impactWood_light_002.ogg", -6, dur=0.06, filt="highpass=f=500"),
    ], eq="equalizer=f=2500:t=q:w=1:g=1", comp=HIT_COMP),
    "hero_shot_besta_rapida.wav": dict(cat="heroina", max_s=0.30, desc="Besta Rapida: chama curta + trava metalica", layers=[
        L(FIRE, "fire_staff_11.ogg", -5, dur=0.18, fade_out=0.14, fade_in=0.004, pitch=1.1, filt="highpass=f=500,lowpass=f=5200"),
        L(FIRE, "fire_staff_03.ogg", -12, dur=0.16, fade_out=0.12, fade_in=0.01, delay_ms=6, filt="highpass=f=300,lowpass=f=3200"),
        L(RPG, "metalClick.ogg", -1, dur=0.1, filt="highpass=f=700"),
        L(RPG, "drawKnife3.ogg", -9, dur=0.15, fade_out=0.08, delay_ms=10, filt="highpass=f=1500"),
    ], eq="equalizer=f=3500:t=q:w=1:g=1", comp=HIT_COMP),
    "hero_shot_canhao_mare.wav": dict(cat="heroina", max_s=0.30, peak=-3.0, desc="Canhao da Mare: chama grave + baque", layers=[
        L(FIRE, "fire_staff_11.ogg", -6, dur=0.22, fade_out=0.18, fade_in=0.006, filt="highpass=f=150,lowpass=f=3000"),
        L(FIRE, "fire_staff_03.ogg", -9, dur=0.2, fade_out=0.16, fade_in=0.02, delay_ms=8, pitch=0.85, filt="highpass=f=120,lowpass=f=2500"),
        L(IMP, "impactPunch_heavy_001.ogg", -2, dur=0.14, fade_out=0.1, filt="highpass=f=120,lowpass=f=3000"),
        L(IMP, "impactSoft_heavy_000.ogg", -8, dur=0.14, fade_out=0.1, filt="highpass=f=120,lowpass=f=2000"),
    ], eq="highpass=f=120,equalizer=f=240:t=q:w=1:g=2", comp=HIT_COMP),
    "hero_shot_disco_bumerangue.wav": dict(cat="heroina", max_s=0.30, desc="Disco Bumerangue: chama + giro cortante", layers=[
        L(FIRE, "fire_staff_11.ogg", -5, dur=0.24, fade_out=0.2, fade_in=0.006, filt="highpass=f=400,lowpass=f=4800"),
        L(FIRE, "fire_staff_03.ogg", -12, dur=0.22, fade_out=0.18, fade_in=0.02, delay_ms=8, filt="highpass=f=250,lowpass=f=3200"),
        L(RPG, "knifeSlice2.ogg", -3, dur=0.2, fade_out=0.1, filt="highpass=f=1200"),
        L(SCI, "engineCircular_001.ogg", -10, dur=0.24, fade_out=0.15, fade_in=0.01, filt="highpass=f=300,lowpass=f=5000"),
    ], eq="equalizer=f=3000:t=q:w=1:g=1", comp=HIT_COMP),
    "hero_shot_orbe_ricochete.wav": dict(cat="heroina", max_s=0.30, peak=-3.0, desc="Orbe Ricochete: chama + cristal vibrando", layers=[
        L(FIRE, "fire_staff_11.ogg", -5, dur=0.24, fade_out=0.2, fade_in=0.006, filt="highpass=f=350,lowpass=f=4800"),
        L(FIRE, "fire_staff_03.ogg", -12, dur=0.22, fade_out=0.18, fade_in=0.02, delay_ms=8, filt="highpass=f=250,lowpass=f=3200"),
        L(UI, "glass_004.ogg", -4, dur=0.24, fade_out=0.12, filt="highpass=f=900"),
        L(SCI, "forceField_001.ogg", -10, dur=0.22, fade_out=0.15, filt="highpass=f=400,lowpass=f=6000"),
    ], eq="lowpass=f=10000", comp=HIT_COMP),
    "hero_shot_lanca_geada.wav": dict(cat="heroina", max_s=0.30, peak=-3.0, desc="Lanca de Geada: chama + gelo estalando", layers=[
        L(FIRE, "fire_staff_11.ogg", -5, dur=0.24, fade_out=0.2, fade_in=0.006, pitch=1.05, filt="highpass=f=500,lowpass=f=5200"),
        L(FIRE, "fire_staff_03.ogg", -12, dur=0.22, fade_out=0.18, fade_in=0.02, delay_ms=8, filt="highpass=f=300,lowpass=f=3200"),
        L(IMP, "impactGlass_light_002.ogg", -3, dur=0.2, fade_out=0.1, filt="highpass=f=1200"),
        L(IMP, "footstep_snow_001.ogg", -8, dur=0.2, fade_out=0.1, filt="highpass=f=400"),
    ], eq="equalizer=f=4500:t=q:w=1:g=1", comp=HIT_COMP),
    "hero_clap.wav": dict(cat="heroina", desc="Q: palma suave", layers=[
        L(IMP, "footstep_concrete_000.ogg", 0, filt="highpass=f=800,lowpass=f=5000"),
        L(IMP, "footstep_concrete_001.ogg", -3, delay_ms=11, filt="highpass=f=900,lowpass=f=4500"),
        L(RPG, "bookClose.ogg", -12, dur=0.2, delay_ms=5, filt="highpass=f=500,lowpass=f=4000"),
    ], eq="equalizer=f=1500:t=q:w=1:g=2", comp=COMP_CLAP, room=-12),
    "hero_brush.wav": dict(cat="heroina", swell=True, desc="avanco do Q: vassourinha", layers=[
        L(RPG, "cloth4.ogg", 0, dur=0.3, fade_in=0.12, filt="highpass=f=1800"),
        L(RPG, "cloth2.ogg", -4, start=0.02, dur=0.25, fade_in=0.08, delay_ms=30, filt="highpass=f=2500"),
    ], eq="lowpass=f=9000,equalizer=f=4000:t=q:w=1:g=2", comp=COMP_GRAINS),
    "hero_shaker.wav": dict(cat="heroina", swell=True, desc="W: shaker que cresce", layers=[
        L(RPG, "handleCoins.ogg", 0, dur=0.42, fade_in=0.3, filt="highpass=f=3000"),
        L(RPG, "handleCoins2.ogg", -3, dur=0.22, fade_in=0.12, delay_ms=180, filt="highpass=f=3500"),
    ], eq="lowpass=f=11000,equalizer=f=6000:t=q:w=1:g=1", comp=COMP_GRAINS),
    "hero_tom.wav": dict(cat="heroina", desc="E: tom eletronico", layers=[
        L(IMP, "impactGeneric_light_001.ogg", 0, dur=0.05, filt="highpass=f=500"),
        L(IMP, "impactPlank_medium_000.ogg", 0, dur=0.5, pitch=0.65, fade_out=0.25, filt="lowpass=f=2500"),
        L(IMP, "impactPunch_medium_000.ogg", -8, dur=0.25, pitch=0.9, filt="lowpass=f=1200"),
    ], eq="highpass=f=70,equalizer=f=180:t=q:w=1:g=2", comp=PEAK_CATCH + "," + COMP_LIGHT),
    "hero_crash.wav": dict(cat="heroina", swell=True, desc="R: prato invertido suave", layers=[
        L(SCI, "impactMetal_000.ogg", 0, dur=0.6, reverse=True, fade_in=0.2, fade_out=0.002, filt="highpass=f=2500"),
        L(IMP, "impactGlass_heavy_000.ogg", -6, dur=0.24, reverse=True, delay_ms=360, fade_in=0.08,
          fade_out=0.002, filt="highpass=f=3000"),
        L(IMP, "impactMetal_light_001.ogg", -8, dur=0.25, delay_ms=600, filt="highpass=f=4000"),
    ], eq="lowpass=f=11000", room=-10),
    "hero_zap.wav": dict(cat="heroina", desc="Flash: tom curto com zap", layers=[
        L(IMP, "impactGeneric_light_000.ogg", -2, dur=0.05, filt="highpass=f=1200"),
        L(SCI, "forceField_000.ogg", 0, dur=0.24, fade_out=0.2, filt="highpass=f=400,lowpass=f=7000"),
        L(SCI, "laserSmall_000.ogg", -6, dur=0.16, pitch=0.8, filt="lowpass=f=5000"),
    ], eq="equalizer=f=3000:t=q:w=1:g=-2", comp=PEAK_CATCH + "," + COMP_LIGHT),
    "hero_bell.wav": dict(cat="heroina", desc="Curar: sino suave", layers=[
        L(IMP, "impactBell_heavy_000.ogg", 0, dur=0.95, pitch=1.39, fade_out=0.25, filt="highpass=f=250"),
        L(UI, "glass_001.ogg", -8, dur=0.25, filt="highpass=f=1500"),
    ], eq="lowpass=f=9000,equalizer=f=2500:t=q:w=1:g=-2", room=-11),
    # --- game -------------------------------------------------------------------------
    "enemy_shot.wav": dict(cat="jogo", max_s=0.30, desc="atirador do Kiting dispara (fogo aspero)", layers=[
        L(FIRE, "fire_staff_06.ogg", 0, dur=0.27, fade_out=0.15, filt="highpass=f=300"),
        L(FIRE, "fire_staff_20.ogg", -4, dur=0.2, fade_out=0.12, filt="highpass=f=1500"),
    ], eq="equalizer=f=3000:t=q:w=1:g=3"),
    "player_hit.wav": dict(cat="jogo", desc="jogador leva acerto", layers=[
        L(IMP, "impactPunch_heavy_002.ogg", 0, filt="highpass=f=60"),
        L(IMP, "impactPunch_medium_000.ogg", -9, dur=0.2, pitch=0.85, filt="lowpass=f=1500"),
    ], eq="lowpass=f=8000,equalizer=f=250:t=q:w=1:g=1.5"),
    # D-093: collectibles of the Kiting map (weapons and buffs sound different).
    "pickup_weapon.wav": dict(cat="jogo", desc="Kiting: pega uma arma do mapa", layers=[
        L(RPG, "metalLatch.ogg", 0, dur=0.3, filt="highpass=f=300,lowpass=f=8000"),
        L(RPG, "drawKnife1.ogg", -8, dur=0.25, filt="highpass=f=1500"),
    ], eq="lowpass=f=10000,equalizer=f=3000:t=q:w=1:g=-1"),
    "pickup_buff.wav": dict(cat="jogo", desc="Kiting: pega um aprimoramento do mapa", layers=[
        L(UI, "pluck_002.ogg", 0, filt="highpass=f=200"),
        L(UI, "glass_003.ogg", -6, filt="highpass=f=1500"),
    ], eq="lowpass=f=10000"),
    # D-105: the Kiting Gosmento (goo), Atordoador (stunning bolt) and the E shield.
    "goo_throw.wav": dict(cat="jogo", max_s=0.30, desc="Kiting: Gosmento lanca a gosma (fogo grave e aspero)", layers=[
        L(FIRE, "fire_staff_09.ogg", 0, dur=0.22, fade_out=0.2, pitch=0.8, filt="highpass=f=150,lowpass=f=6000"),
        L(FIRE, "fire_staff_07.ogg", -5, dur=0.17, fade_out=0.15, pitch=0.7, filt="highpass=f=200"),
    ], eq="equalizer=f=500:t=q:w=1:g=2"),
    "goo_splat.wav": dict(cat="jogo", desc="Kiting: a gosma cai e vira poca", layers=[
        L(IMP, "impactSoft_medium_001.ogg", 0, dur=0.25, fade_out=0.1, filt="highpass=f=80"),
        L(SCI, "slime_000.ogg", -6, dur=0.25, pitch=0.7, filt="highpass=f=150,lowpass=f=5000"),
    ], eq="lowpass=f=8000,equalizer=f=250:t=q:w=1:g=1.5"),
    "stun_shot.wav": dict(cat="jogo", max_s=0.30, desc="Kiting: Atordoador dispara o projetil atordoante (fogo agudo e aspero)", layers=[
        L(FIRE, "fire_staff_08.ogg", 0, dur=0.27, fade_out=0.18, pitch=1.15, filt="highpass=f=700"),
        L(FIRE, "fire_staff_13.ogg", -5, dur=0.22, fade_out=0.15, pitch=1.3, filt="highpass=f=900"),
    ], eq="equalizer=f=4000:t=q:w=1:g=2"),
    "player_stunned.wav": dict(cat="jogo", desc="Kiting: a heroina fica atordoada", layers=[
        L(UI, "glitch_002.ogg", 0, filt="highpass=f=200"),
        L(IMP, "impactBell_heavy_002.ogg", -10, dur=0.5, pitch=1.6, fade_out=0.2, filt="highpass=f=600"),
    ], eq="lowpass=f=10000", comp=COMP_GRAINS),
    "e_shield_block.wav": dict(cat="jogo", desc="Kiting: o escudo de agua bloqueia um projetil", layers=[
        L(UI, "drop_003.ogg", 0, filt="highpass=f=150"),
        L(IMP, "impactGlass_medium_001.ogg", -9, dur=0.25, filt="highpass=f=1200"),
    ], eq="lowpass=f=10000"),
    # D-134: a boss comes in (low bell + distant rumble; plays under the enemy fire, sons.tres).
    "boss_arrive.wav": dict(cat="jogo", desc="Kiting: um chefe entra em campo", layers=[
        L(IMP, "impactPunch_heavy_000.ogg", 0, filt="highpass=f=60"),
        L(IMP, "impactBell_heavy_001.ogg", -4, dur=0.9, pitch=0.7, fade_out=0.3, filt="highpass=f=90"),
        L(SCI, "lowFrequency_explosion_000.ogg", -12, dur=0.9, fade_out=0.4, filt="lowpass=f=2500"),
    ], eq="lowpass=f=9000"),
    # D-118: footsteps of the heroine (Kenney Impact Sounds footstep recordings).
    "step_stone_1.wav": dict(cat="jogo", max_s=0.28, room=-20, desc="passo da heroina (stone)", layers=[
        L(IMP, "footstep_concrete_000.ogg", 0, dur=0.26, filt="highpass=f=90"),
    ], eq="highpass=f=160,lowpass=f=7000"),
    "step_stone_2.wav": dict(cat="jogo", max_s=0.28, room=-20, desc="passo da heroina (stone)", layers=[
        L(IMP, "footstep_concrete_001.ogg", 0, dur=0.26, filt="highpass=f=90"),
    ], eq="highpass=f=160,lowpass=f=7000"),
    "step_stone_3.wav": dict(cat="jogo", max_s=0.28, room=-20, desc="passo da heroina (stone)", layers=[
        L(IMP, "footstep_concrete_002.ogg", 0, dur=0.26, filt="highpass=f=90"),
    ], eq="highpass=f=160,lowpass=f=7000"),
    "step_stone_4.wav": dict(cat="jogo", max_s=0.28, room=-20, desc="passo da heroina (stone)", layers=[
        L(IMP, "footstep_concrete_003.ogg", 0, dur=0.26, filt="highpass=f=90"),
    ], eq="highpass=f=160,lowpass=f=7000"),
    "step_grass_1.wav": dict(cat="jogo", max_s=0.28, room=-20, desc="passo da heroina (grass)", layers=[
        L(IMP, "footstep_grass_000.ogg", 0, dur=0.26, filt="highpass=f=90"),
    ], eq="highpass=f=160,lowpass=f=7000"),
    "step_grass_2.wav": dict(cat="jogo", max_s=0.28, room=-20, desc="passo da heroina (grass)", layers=[
        L(IMP, "footstep_grass_001.ogg", 0, dur=0.26, filt="highpass=f=90"),
    ], eq="highpass=f=160,lowpass=f=7000"),
    "step_grass_3.wav": dict(cat="jogo", max_s=0.28, room=-20, desc="passo da heroina (grass)", layers=[
        L(IMP, "footstep_grass_002.ogg", 0, dur=0.26, filt="highpass=f=90"),
    ], eq="highpass=f=160,lowpass=f=7000"),
    "step_grass_4.wav": dict(cat="jogo", max_s=0.28, room=-20, desc="passo da heroina (grass)", layers=[
        L(IMP, "footstep_grass_003.ogg", 0, dur=0.26, filt="highpass=f=90"),
    ], eq="highpass=f=160,lowpass=f=7000"),
    # --- interface ----------------------------------------------------------------------
    "ui_click.wav": dict(cat="interface", desc="clique em botao de tela", layers=[
        L(UI, "click_001.ogg", 0, filt="highpass=f=300"),
        L(UI, "tick_001.ogg", -10, filt="highpass=f=1500"),
    ], eq="lowpass=f=11000"),
    "phase_start.wav": dict(cat="interface", desc="inicio de fase do Kiting", layers=[
        L(UI, "maximize_006.ogg", 0, filt="highpass=f=150"),
        L(UI, "click_002.ogg", -10, filt="highpass=f=800"),
    ], eq="lowpass=f=10000"),
    "phase_cleared.wav": dict(cat="interface", desc="fase do Kiting limpa", layers=[
        L(UI, "confirmation_002.ogg", 0, filt="highpass=f=150"),
        L(UI, "glass_002.ogg", -12, filt="highpass=f=1500"),
    ], eq="lowpass=f=10000"),
    "match_end.wav": dict(cat="interface", desc="fim da partida", layers=[
        # the chime swells into its second note: ease it back so the hit stays up front
        L(UI, "confirmation_004.ogg", 0, filt="highpass=f=150,asetnsamples=n=64,"
          "volume=volume='if(lt(t,0.04),1,max(0.3,1-(t-0.04)*7))':eval=frame"),
        L(UI, "bong_001.ogg", -5, dur=0.6, fade_out=0.2, filt="highpass=f=200"),
    ], eq="lowpass=f=10000", comp="acompressor=threshold=-12dB:ratio=1.8:attack=8:release=150:knee=4:makeup=1"),
}


# --- ffmpeg -----------------------------------------------------------------------------

def ffmpeg_bin():
    b = os.environ.get("FFMPEG_BIN") or shutil.which("ffmpeg")
    if not b:
        sys.exit("ffmpeg not found: put it on PATH or set FFMPEG_BIN")
    return b


def run(args, capture=True):
    r = subprocess.run([ffmpeg_bin(), "-hide_banner", "-nostdin", "-y"] + args,
                       capture_output=capture)
    if r.returncode != 0:
        sys.exit("ffmpeg failed:\n" + r.stderr.decode(errors="replace")[-3000:])
    return r


def room_ir(path, seconds):
    """Impulse response of a small room: pink noise with an exponential decay."""
    run(["-f", "lavfi", "-i", "anoisesrc=d=%.3f:c=pink:r=%d:a=0.5:seed=87" % (seconds, RATE),
         "-af", "aeval=val(0)*exp(-t/%.3f),highpass=f=200,lowpass=f=6500" % ROOM_TAU_S,
         "-ac", "1", "-c:a", "pcm_f32le", path])


def layer_path(ly):
    if ly["pack"] == FIRE_PACK:
        return os.path.join(FIRE_DIR, ly["name"])
    return os.path.join(KENNEY, ly["pack"], "Audio", ly["name"])


def render(spec, ir, tmp_wav, mix_only=False, pre_db=0.0):
    """Layers -> EQ -> acompressor -> afir room tail, padded; float wav in tmp_wav.
    mix_only: just the layer mix (to read its peak); pre_db: gain that puts that peak at
    -1 dBFS, so the acompressor thresholds are relative to the sound."""
    args, chains, labels = [], [], []
    for i, ly in enumerate(spec["layers"]):
        args += ["-i", layer_path(ly)]
        f = ["aformat=sample_fmts=flt:sample_rates=%d:channel_layouts=mono" % RATE]
        trim = "atrim=start=%.4f" % ly["start"]
        if ly["dur"]:
            trim += ":duration=%.4f" % ly["dur"]
        f += [trim, "asetpts=PTS-STARTPTS"]
        if ly["reverse"]:
            f.append("areverse")
        if ly["pitch"] != 1.0:
            f += ["asetrate=%d" % round(RATE * ly["pitch"]), "aresample=%d" % RATE]
        if ly["filt"]:
            f.append(ly["filt"])
        if ly["fade_in"] > 0:
            f.append("afade=t=in:d=%.4f:curve=qsin" % ly["fade_in"])
        f.append("areverse,afade=t=in:d=%.4f,areverse" % ly["fade_out"])  # fade out at the slice end
        f.append("volume=%.2fdB" % ly["gain"])
        if ly["delay_ms"]:
            f.append("adelay=%d:all=1" % ly["delay_ms"])
        chains.append("[%d:a]%s[l%d]" % (i, ",".join(f), i))
        labels.append("[l%d]" % i)
    n = len(labels)
    mix = "%samix=inputs=%d:normalize=0:duration=longest" % ("".join(labels), n)
    if mix_only:
        run(args + ["-filter_complex", mix, "-ac", "1", "-c:a", "pcm_f32le", tmp_wav])
        return
    args += ["-i", ir]
    wet = spec.get("room", -14.0)
    room_s = spec.get("room_s", 0.6)
    comp = spec.get("comp", HIT_COMP if spec["cat"] == "heroina" else COMP)
    chains.append("%s,volume=%.2fdB,highpass=f=35,%s,%s,apad=pad_dur=%.3f,asplit[dry][toroom]" % (
        mix, pre_db, spec.get("eq", "anull"), comp, room_s))
    chains.append("[toroom][%d:a]afir=gtype=none:dry=1:wet=1[room]" % n)
    chains.append("[room]adelay=%d:all=1,volume=%.1fdB[wet]" % (ROOM_PREDELAY_MS, wet + ROOM_CAL_DB))
    chains.append("[dry][wet]amix=inputs=2:normalize=0:duration=first[out]")
    args += ["-filter_complex", ";".join(chains), "-map", "[out]", "-ac", "1", "-ar", str(RATE),
             "-c:a", "pcm_f32le", tmp_wav]
    run(args)


def volumedetect(path):
    err = run(["-i", path, "-af", "volumedetect", "-f", "null", "-"]).stderr.decode(errors="replace")
    m = re.search(r"max_volume:\s*(-?[\d.]+|-inf) dB", err)
    return float(m.group(1)) if m and m.group(1) != "-inf" else -200.0


def shape(tmp_wav, out_path, lead_s, length_s):
    """Cut the leading silence, set the length, clean fades at both ends (float wav)."""
    fo = max(0.03, length_s * FADE_OUT_FRAC)
    af = ("atrim=start=%.5f,asetpts=PTS-STARTPTS,atrim=duration=%.5f,afade=t=in:d=0.0006,"
          "afade=t=out:st=%.5f:d=%.5f:curve=tri" % (lead_s, length_s, length_s - fo, fo))
    run(["-i", tmp_wav, "-af", af, "-ac", "1", "-ar", str(RATE), "-c:a", "pcm_f32le", out_path])


def finalize(shaped_wav, out_path, gain_db):
    """Level gain and 16-bit PCM."""
    run(["-i", shaped_wav, "-af", "volume=%.3fdB" % gain_db, "-ac", "1", "-ar", str(RATE),
         "-c:a", "pcm_s16le", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", out_path])


# --- measures (same definitions as game/tests/_support/audio_wav.gd) --------------------

def read_wav(path):
    with open(path, "rb") as fh:
        b = fh.read()
    pos, fmt, bits = 12, 1, 16
    while pos + 8 <= len(b):
        cid, sz = b[pos:pos + 4], struct.unpack("<I", b[pos + 4:pos + 8])[0]
        if cid == b"fmt ":
            fmt, bits = struct.unpack("<H", b[pos + 8:pos + 10])[0], struct.unpack("<H", b[pos + 22:pos + 24])[0]
            if fmt == 0xFFFE:
                fmt = struct.unpack("<H", b[pos + 32:pos + 34])[0]
        elif cid == b"data":
            d = b[pos + 8:pos + 8 + sz]
            if fmt == 3:
                return list(struct.unpack("<%df" % (len(d) // 4), d[:len(d) // 4 * 4]))
            return [v / 32768.0 for v in struct.unpack("<%dh" % (len(d) // 2), d[:len(d) // 2 * 2])]
        pos += 8 + sz + (sz % 2)
    sys.exit("no data chunk in " + path)


def db(v):
    return 20.0 * math.log10(v) if v > 0 else -120.0


def rms(x, a, b):
    a, b = max(0, a), min(len(x), b)
    return math.sqrt(sum(v * v for v in x[a:b]) / (b - a)) if b > a else 0.0


def blocks(x, ms=10.0):
    n = max(1, int(RATE * ms / 1000.0))
    return [rms(x, i, i + n) for i in range(0, len(x) - n + 1, n)]


def active_db(x):
    e = [r * r for r in blocks(x)]
    top = max(e) if e else 0.0
    if top <= 0:
        return -120.0
    on = [v for v in e if v >= top * 0.01]
    return 10.0 * math.log10(sum(on) / len(on))


def lead_s(x, thr_db=-50.0):
    thr = 10 ** (thr_db / 20.0)
    for i, v in enumerate(x):
        if abs(v) > thr:
            return i / RATE
    return len(x) / RATE


def loudest_s(x):
    e = blocks(x)
    return e.index(max(e)) * 0.01


def max_drop(x, floor_db=-70.0):
    e = [max(db(r), floor_db) for r in blocks(x)]
    best = e.index(max(e))
    return max([e[i] - e[i + 1] for i in range(best, len(e) - 1)] or [0.0])


def late_peak_db(x, a=0.035, b=0.25):
    """Peak once the first click is over (35-250 ms): what still reads over the music."""
    return db(max([abs(v) for v in x[int(a * RATE):int(b * RATE)]] or [0.0]))


def tail_db(x):
    return db(rms(x, int(len(x) * 0.8), len(x))) - active_db(x)


def _fft(a):
    n = len(a)
    if n == 1:
        return a
    ev, od = _fft(a[0::2]), _fft(a[1::2])
    tw = [cmath.exp(-2j * math.pi * k / n) * od[k] for k in range(n // 2)]
    return [ev[k] + tw[k] for k in range(n // 2)] + [ev[k] - tw[k] for k in range(n // 2)]


def residual_db(x, n=1024, hop=512):
    """Energy outside the 12 strongest bins (150 Hz-15 kHz) over the band, median of loud frames."""
    starts = list(range(0, len(x) - n + 1, hop))
    if not starts:
        return -120.0
    lv = [rms(x, s, s + n) for s in starts]
    gate = max(lv) * 0.1
    win = [0.5 - 0.5 * math.cos(2 * math.pi * k / (n - 1)) for k in range(n)]
    b0, b1 = int(150.0 * n / RATE), min(int(15000.0 * n / RATE), n // 2)
    vals = []
    for s, l in zip(starts, lv):
        if l < gate:
            continue
        sp = _fft([x[s + k] * win[k] for k in range(n)])
        pw = sorted(abs(c) ** 2 for c in sp[b0:b1])
        tot = sum(pw)
        if tot > 0:
            vals.append(10.0 * math.log10(max(sum(pw[:-12]) / tot, 1e-12)))
    vals.sort()
    return vals[len(vals) // 2] if vals else -120.0


def dominant_hz(x):
    """Strongest partial of the loudest 4096-sample window (to centre the hero bodies on C)."""
    n = 4096
    if len(x) < n:
        return 0.0
    e = blocks(x)
    s = min(len(x) - n, e.index(max(e)) * int(RATE * 0.01))
    win = [0.5 - 0.5 * math.cos(2 * math.pi * k / (n - 1)) for k in range(n)]
    sp = _fft([x[s + k] * win[k] for k in range(n)])
    k = max(range(int(60 * n / RATE), n // 2), key=lambda i: abs(sp[i]))
    return k * RATE / n


def note_of(hz):
    if hz <= 0:
        return "-"
    names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    m = 69 + 12 * math.log2(hz / 440.0)
    r = int(round(m))
    return "%s%d%+.0fc" % (names[r % 12], r // 12 - 1, (m - r) * 100)


# --- build ----------------------------------------------------------------------------

def contract_warnings(name, y):
    """The D-087 checks of game/tests/som/test_efeitos_naturais.gd that one file can fail alone."""
    spec, out = SOUNDS[name], []
    pk, dur = db(max(abs(v) for v in y)), len(y) / RATE
    if not -6.0 <= pk <= -1.0:
        out.append("peak %.1f dBFS outside -6..-1" % pk)
    if lead_s(y) > 0.010:
        out.append("starts late (%.0f ms)" % (lead_s(y) * 1000))
    top = loudest_s(y)
    if (spec.get("swell") and top > 0.75 * dur) or (not spec.get("swell") and top > 0.09):
        out.append("loudest block at %.2f s" % top)
    if not -48.0 <= tail_db(y) <= -14.0:
        out.append("tail %.1f dB" % tail_db(y))
    if max_drop(y) > 22.0:
        out.append("drop %.1f dB" % max_drop(y))
    if abs(sum(y) / len(y)) > 0.0025:
        out.append("DC %.4f" % (sum(y) / len(y)))
    if spec["cat"] == "heroina":
        if dur > HERO_MAX_S + 0.04:
            out.append("too long for a hit (%.2f s)" % dur)
        if late_peak_db(y) < -10.0:
            out.append("late peak %.1f dBFS: may read too soft on the SFX bus" % late_peak_db(y))
    return out


def choose_length(x, lead, cat, max_s=None):
    """Shortest length (after the loudest block) whose last 20 % sits near TAIL_AIM_DB under
    the active level; the final fade takes ~3 dB more off that region."""
    body = x[int(lead * RATE):]
    act = active_db(body)
    cap = min(HERO_MAX_S if cat == "heroina" else GAME_MAX_S, len(body) / RATE)
    if max_s:
        cap = min(cap, max_s)
    t = max(MIN_S, loudest_s(body) / 0.7)
    best, best_err = None, 1e9
    while t <= cap + 1e-9:
        n = int(t * RATE)
        tl = db(rms(body, int(n * 0.8), n)) - act - 3.0
        err = abs(tl - TAIL_AIM_DB)
        if err < best_err:
            best, best_err = t, err
        if tl < TAIL_AIM_DB:
            break
        t += 0.01
    return best if best else cap


def build(names, report):
    tmpdir = tempfile.mkdtemp(prefix="rl_sfx_")
    ir = os.path.join(tmpdir, "room.wav")
    room_ir(ir, 0.6)
    pre = {}
    for name in names:
        spec = SOUNDS[name]
        raw = os.path.join(tmpdir, "raw_" + name)
        shaped = os.path.join(tmpdir, name)
        render(spec, ir, raw, mix_only=True)
        render(spec, ir, raw, pre_db=-1.0 - volumedetect(raw))
        x = read_wav(raw)
        lead = max(0.0, lead_s(x, db(max(abs(v) for v in x)) + LEAD_REL_DB) - LEAD_KEEP_S)
        length = choose_length(x, lead, spec["cat"], spec.get("max_s"))
        shape(raw, shaped, lead, length)
        pre[name] = dict(tmp=shaped, peak=volumedetect(shaped), act=active_db(read_wav(shaped)))
    # One gain per file: same active level inside a category, peak inside -6..-1 dBFS.
    cats = {}
    for name in names:
        cats.setdefault(SOUNDS[name]["cat"], []).append(name)
    for cat, group in cats.items():
        # each file can reach active levels in [LO - crest, HI - crest]; pick the level that
        # keeps the whole category closest together
        crest = {n: pre[n]["peak"] - pre[n]["act"] for n in group}
        peak_lo = PEAK_LO_BY_CAT.get(cat, PEAK_LO_DB)
        lo = max(peak_lo - c for c in crest.values())
        hi = min(PEAK_HI_DB - c for c in crest.values())
        aims = sorted(PEAK_AIM_DB - c for c in crest.values())
        target = (lo + hi) / 2.0 if lo > hi else min(max(aims[len(aims) // 2], lo), hi)
        for n in group:
            g = target - pre[n]["act"]
            pre[n]["gain"] = min(max(g, peak_lo - pre[n]["peak"]), PEAK_HI_DB - pre[n]["peak"])
        if cat in PEAK_FIRST_CATS:
            # loudest possible: every peak at the top, then only the files sitting too far
            # above the category median come down (never under their peak floor)
            for n in group:
                pre[n]["gain"] = PEAK_HI_DB - pre[n]["peak"]
            for _ in range(4):
                lv = sorted(pre[n]["act"] + pre[n]["gain"] for n in group)
                med = lv[len(lv) // 2]
                for n in group:
                    over = pre[n]["act"] + pre[n]["gain"] - (med + LEVEL_TOL_DB)
                    if over > 0:
                        pre[n]["gain"] = max(pre[n]["gain"] - over, peak_lo - pre[n]["peak"])
    # D-126: a sound can pin its own peak (dBFS) so its active level does not pull the
    # category median up (the weapon shots that are denser than hero_flame).
    for name in names:
        if "peak" in SOUNDS[name]:
            pre[name]["gain"] = SOUNDS[name]["peak"] - pre[name]["peak"]
    for name in names:
        out = os.path.join(OUT, name)
        finalize(pre[name]["tmp"], out, pre[name]["gain"])
        y = read_wav(out)
        line = "wrote %-18s %-9s %.2f s  peak %5.1f dBFS  active %5.1f dB" % (
            name, SOUNDS[name]["cat"], len(y) / RATE, db(max(abs(v) for v in y)), active_db(y))
        if report:
            line += "  lead %2.0f ms  top %.2f s  tail %5.1f dB  end %5.1f  drop %4.1f  dc %.4f" % (
                lead_s(y) * 1000, loudest_s(y), tail_db(y), db(max(abs(v) for v in y[-int(RATE * 0.005):])),
                max_drop(y), sum(y) / len(y))
            line += "  crest %4.1f  late %5.1f" % (db(max(abs(v) for v in y)) - active_db(y), late_peak_db(y))
            if SOUNDS[name]["cat"] == "heroina":
                line += "  residual %5.1f dB  pitch %s" % (residual_db(y), note_of(dominant_hz(y)))
        print(line)
        for w in contract_warnings(name, y):
            print("  WARNING %s: %s" % (name, w))
    for cat, group in cats.items():
        lv = sorted(active_db(read_wav(os.path.join(OUT, n))) for n in group)
        med = lv[len(lv) // 2] if len(lv) % 2 else 0.5 * (lv[len(lv) // 2 - 1] + lv[len(lv) // 2])
        if lv[0] < med - 3.5 or lv[-1] > med + 3.5:
            print("  WARNING %s: active levels %.1f..%.1f dB around the median %.1f (contract +-4)" % (
                cat, lv[0], lv[-1], med))
    shutil.rmtree(tmpdir, ignore_errors=True)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    report = "--report" in sys.argv
    names = [n for n in SOUNDS if not args or n in args]
    if not names:
        sys.exit("unknown sound(s): %s (known: %s)" % (args, ", ".join(SOUNDS)))
    if args and len(names) != len(SOUNDS):
        print("note: levels are matched only among the files built in this run")
    os.makedirs(OUT, exist_ok=True)
    build(names, report)


if __name__ == "__main__":
    main()
