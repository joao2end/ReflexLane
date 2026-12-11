class_name MusicParams
extends Resource
## D-080: data of the generated electronic soundtrack (instance: res://data/musica.tres).
## The MusicDirector synthesizes it in real time; the modes align enemy attacks to the
## attack grid (60 / bpm / attack_subdivision seconds, counted from match time 0).
## Contract: tests/CONTRATO_musica.md.

## Tempo in beats per minute (90..180).
@export var bpm: float = 150.0
## Key root in semitones above C (0 = C, 9 = A).
@export var key_root: int = 9
## Scale degrees (semitones above the root, ascending, < 12). Natural minor by default.
@export var scale: PackedInt32Array = PackedInt32Array([0, 2, 3, 5, 7, 8, 10])
## Chord progression: one scale degree (index into `scale`) per bar, looped.
@export var progression: PackedInt32Array = PackedInt32Array([0, 5, 2, 6])
## Layer names, in the order they enter as intensity rises.
@export var layers: PackedStringArray = PackedStringArray(["pad", "kick", "hat", "bass", "arp"])
## Intensity (0..1) at which each layer enters (same size as `layers`).
@export var layer_thresholds: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.25, 0.45, 0.7])
## Linear gain of each layer in the mix (same size as `layers`).
@export var layer_gains: PackedFloat32Array = PackedFloat32Array([0.22, 0.34, 0.13, 0.2, 0.12])
## Steps of the enemy attack grid per beat (1, 2 or 4).
@export var attack_subdivision: int = 4
## Percussion voices the enemy shots play (rhythmic element of the track).
@export var enemy_voices: PackedStringArray = PackedStringArray(["clap", "perc"])
## Linear gain of the enemy percussion voices.
@export var enemy_gain: float = 0.3
## Match intensity = intensity_base + intensity_per_threat * threats on the field
## (living enemies in Kiting, hazards in flight in Reflexo), limited to 0..1.
@export var intensity_base: float = 0.15
@export var intensity_per_threat: float = 0.18
## Synthesis rate (Hz). 22050 keeps the GDScript synth cheap.
@export var mix_rate: int = 22050
## Level of the track on its player (dB).
@export var volume_db: float = -6.0
## Seconds the generator buffer holds (latency between synthesis and the speakers).
@export var buffer_seconds: float = 0.12
