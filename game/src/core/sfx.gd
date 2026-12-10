extends Node
## Sound effects (autoload "Sfx", D-034). Contract: tests/CONTRATO_som.md.
## Sfx.play("player_attack", target.global_position)   # positional
## Sfx.play("phase_start")                              # non-positional
## D-002: fixed pool created once in _ready, streams loaded once; play() allocates no nodes.
## Full pool: the voice started longest ago is stolen (round-robin = least recently started).
## D-021: every play() of a known event logs Log.event("sfx", event).

const BANK: SfxBank = preload("res://data/sons.tres")
const POOL_SIZE: int = 24  ## total voices (D-046: at most 32)
const POOL_FLAT: int = 8  ## of those, non-positional AudioStreamPlayer; the rest are 3D

var _streams: Dictionary[String, AudioStream] = {}
var _db: Dictionary[String, float] = {}  ## effective dB per event (volume_db + optional offset)
var _flat: Array[AudioStreamPlayer] = []
var _spatial: Array[AudioStreamPlayer3D] = []
var _next_flat: int = 0
var _next_spatial: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for ev: String in BANK.sounds:
		var s: AudioStream = load(BANK.sounds[ev]) as AudioStream
		if s == null:
			Log.error("sfx", "missing_stream", {"event": ev, "path": BANK.sounds[ev]})
			continue
		_streams[ev] = s
		_db[ev] = BANK.volume_db + float(BANK.volumes.get(ev, 0.0))
	for i: int in POOL_FLAT:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Voice%d" % i
		p.volume_db = BANK.volume_db
		add_child(p)
		_flat.append(p)
	for i: int in POOL_SIZE - POOL_FLAT:
		var p3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3.name = "Voice3D%d" % i
		p3.volume_db = BANK.volume_db
		p3.unit_size = BANK.unit_size
		add_child(p3)
		_spatial.append(p3)


## Plays `event`; with a `position` (global) it uses a positional voice there.
func play(event: String, position: Vector3 = Vector3.INF) -> void:
	var s: AudioStream = _streams.get(event, null) as AudioStream
	if s == null:
		Log.warn("sfx", "unknown_event", {"event": event})
		return
	if position == Vector3.INF:
		var p: AudioStreamPlayer = _flat[_next_flat]
		_next_flat = (_next_flat + 1) % _flat.size()
		p.stream = s
		p.volume_db = _db[event]
		p.play()
	else:
		var p3: AudioStreamPlayer3D = _spatial[_next_spatial]
		_next_spatial = (_next_spatial + 1) % _spatial.size()
		p3.stream = s
		p3.volume_db = _db[event]
		p3.global_position = position
		p3.play()
	Log.event("sfx", event, {"positional": position != Vector3.INF})


func events() -> PackedStringArray:
	return PackedStringArray(_streams.keys())


func stream_path(event: String) -> String:
	return BANK.sounds.get(event, "")


func pool_size() -> int:
	return _flat.size() + _spatial.size()
