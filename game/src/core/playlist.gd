class_name Playlist
extends Resource
## D-124: the music playlist (instance: res://data/playlist.tres). The MusicDirector plays
## it shuffled (PlaylistOrder) with a crossfade; empty = the generated track (D-080) plays.
## Contract: tests/CONTRATO_playlist_d124.md (section 1).

@export var tracks: Array[PlaylistTrack] = []
## Length of the crossfade between two tracks (s).
@export var crossfade_seconds: float = 2.0
## Level of the tracks on their players (dB, before the Music bus).
@export var volume_db: float = -8.0
## Id of the track the menu plays.
@export var menu_track_id: String = ""


## Index of the track `id` (-1 when missing).
func index_of(id: String) -> int:
	for i: int in tracks.size():
		if tracks[i] != null and tracks[i].id == id:
			return i
	return -1


## One line per track: title, author, license and, for CC-BY, the link.
func credits_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for t: PlaylistTrack in tracks:
		if t != null:
			lines.append(t.credits_line())
	return "\n".join(lines)
