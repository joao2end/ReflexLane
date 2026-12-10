class_name SfxBank
extends Resource
## Map of sound event -> audio file (D-034, D-058). Instance lives in res://data/sons.tres.
## Files are Kenney CC0 recordings copied from art/vendor/kenney/ into res://assets/sons/
## (one credit line per file in res://assets/sons/CREDITOS.md).

## Event name -> res:// path of the stream (.wav/.ogg).
@export var sounds: Dictionary[String, String] = {}
## Mix level of every effect, in dB (D-013: effects are discreet).
@export var volume_db: float = -6.0
## Optional per-event offset in dB, added to volume_db (D-058: the sum stays within -20..0 dB).
@export var volumes: Dictionary[String, float] = {}
## AudioStreamPlayer3D.unit_size for positional sounds (meters before falloff starts).
@export var unit_size: float = 18.0
