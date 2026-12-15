class_name PlaylistTrack
extends Resource
## D-124: one track of the playlist (data in res://data/playlist.tres). The audio file is a
## path, streamed on demand by the MusicDirector (never preloaded, D-002).
## Credits and the beat data come from res://assets/musica/CREDITOS.md.
## Contract: tests/CONTRATO_playlist_d124.md (section 1).

## File name without extension (unique).
@export var id: String = ""
## res:// path of the OGG (loaded on demand).
@export var file: String = ""
@export var title: String = ""
@export var author: String = ""
## OpenGameArt page of the track.
@export var source_url: String = ""
## "CC0" or "CC-BY".
@export var license: String = "CC0"
## Tempo of the track (beats per minute).
@export var bpm: float = 120.0
## Seconds from the start of the file to the first beat.
@export var first_beat_offset: float = 0.0
@export var beats_per_bar: int = 4
## Level correction of this track (dB).
@export var gain_db: float = 0.0
## Ready attribution text (required for CC-BY; may be empty for CC0).
@export var attribution: String = ""


## One credits line: title, author, license and, for CC-BY, the link.
func credits_line() -> String:
	if license == "CC-BY":
		return "\"%s\" - %s - %s - CC-BY" % [title, author, source_url]
	return "\"%s\" - %s - %s" % [title, author, license]
