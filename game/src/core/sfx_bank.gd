class_name SfxBank
extends Resource
## Map of sound event -> audio file (D-034, D-058). Instance lives in res://data/sons.tres.
## Files are built from Kenney CC0 recordings (art/vendor/kenney/) by art/sons/gerar_efeitos.py (D-087)
## into res://assets/sons/ (one credit line per file in res://assets/sons/CREDITOS.md).

## Event name -> res:// path of the stream (.wav/.ogg).
@export var sounds: Dictionary[String, String] = {}
## Mix level of every effect, in dB (D-013: effects are discreet).
@export var volume_db: float = -6.0
## Optional per-event offset in dB, added to volume_db (D-058: the sum stays within -20..0 dB).
@export var volumes: Dictionary[String, float] = {}
## D-080: hero sounds tuned to the soundtrack. Event -> preferred pitch in semitones over
## the recorded sound (taken as C); each play snaps it to the nearest note of the chord
## playing now (or of the scale). Events not listed keep their original pitch.
@export var tunings: Dictionary[String, int] = {}
## AudioStreamPlayer3D.unit_size for positional sounds (meters before falloff starts).
@export var unit_size: float = 18.0
