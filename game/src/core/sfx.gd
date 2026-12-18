extends Node
## Sound effects (autoload "Sfx", D-034). Contract: tests/CONTRATO_som.md.
## Sfx.play("player_attack", target.global_position)   # positional
## Sfx.play("phase_start")                              # non-positional
## D-002: fixed pool created once in _ready, streams loaded once; play() allocates no nodes.
## Full pool: the voice started longest ago is stolen (round-robin = least recently started).
## D-021: every play() of a known event logs Log.event("sfx", event).
## D-080: every voice plays on the "SFX" bus; the hero events (SfxBank.tunings) are tuned
## to the soundtrack (pitch_scale = 2^(s/12), s a note of the current chord, logged as
## "semitones"/"pitch_scale") and still play at once, on the command (no beat quantize).
## D-087: every play() varies a little so repeats do not sound identical: volume_db = bank level
## + U(-1.5, 1.5) dB and pitch_scale = tuned pitch x (1 + jitter), jitter U(-3%, 3%) (hero
## tuned events U(-0.6%, 0.6%), so they stay on the chord note; enemy_shot, a rhythm element
## of the soundtrack, 0). The draws come from an own RNG (seed_variation), not the global one.
## Bug "habilidades sem som": the hero events are the player's own sounds, so a positional
## hero voice keeps its position (panning) but has no distance attenuation and no distance
## low-pass (the listener sits ~30 m away on the camera and the soft drum kit of D-081 is
## mostly above the default 5 kHz cutoff). Other positional events keep the defaults.

const BANK: SfxBank = preload("res://data/sons.tres")
const POOL_SIZE: int = 24  ## total voices (D-046: at most 32)
const POOL_FLAT: int = 8  ## of those, non-positional AudioStreamPlayer; the rest are 3D
const BUS: StringName = &"SFX"
const SEMITONES: int = 12
## Tuned pitch stays within an octave of the recording (pitch_scale 0.5..2).
const MAX_SHIFT: int = 12
## D-087: per-play variation.
const VOLUME_JITTER_DB: float = 1.5
const PITCH_JITTER: float = 0.03
const TUNED_PITCH_JITTER: float = 0.006
## Events that keep their exact pitch (rhythm elements of the soundtrack, D-080).
const STEADY_PITCH_EVENTS: PackedStringArray = ["enemy_shot"]
## Godot's default distance low-pass of AudioStreamPlayer3D (restored for non-hero events).
const DEFAULT_FILTER_DB: float = -24.0
## D-118/D-002: short walking-time cues (footsteps, item pickups) play on dedicated voices that
## play a generator stream forever and get the sample frames pushed, so they create and free
## no AudioStreamPlayback per play (an Object each, collected late by the audio thread).
## One reserved positional voice (the last ones of the pool) per prefix.
const GEN_PREFIXES: PackedStringArray = ["step_", "pickup_"]
const GEN_MIX_RATE: float = 44100.0
const GEN_BUFFER_S: float = 1.0

var _streams: Dictionary[String, AudioStream] = {}
var _db: Dictionary[String, float] = {}  ## effective dB per event (volume_db + optional offset)
var _flat: Array[AudioStreamPlayer] = []
var _spatial: Array[AudioStreamPlayer3D] = []
var _next_flat: int = 0
var _next_spatial: int = 0
var _gen_voices: Array[AudioStreamPlayer3D] = []  ## per GEN_PREFIXES
var _gen_playbacks: Array[AudioStreamGeneratorPlayback] = []
var _gen_frames: Dictionary[String, PackedVector2Array] = {}  ## event -> samples
var _gen_index: Dictionary[String, int] = {}  ## event -> index in GEN_PREFIXES
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GraphicsSettings.apply_startup(GraphicsSettings.startup_args(), DisplayServer.screen_get_refresh_rate())  # D-139
	_rng.randomize()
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
		p.bus = BUS
		add_child(p)
		_flat.append(p)
	for i: int in POOL_SIZE - POOL_FLAT:
		var p3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3.name = "Voice3D%d" % i
		p3.volume_db = BANK.volume_db
		p3.unit_size = BANK.unit_size
		p3.bus = BUS
		add_child(p3)
		_spatial.append(p3)
	for k: int in GEN_PREFIXES.size():
		var v: AudioStreamPlayer3D = _spatial[_spatial.size() - 1 - k]
		var gen: AudioStreamGenerator = AudioStreamGenerator.new()
		gen.mix_rate = GEN_MIX_RATE
		gen.buffer_length = GEN_BUFFER_S
		v.stream = gen
		v.play()
		_gen_voices.append(v)
		_gen_playbacks.append(v.get_stream_playback() as AudioStreamGeneratorPlayback)
	for ev: String in _streams:
		for k: int in GEN_PREFIXES.size():
			if ev.begins_with(GEN_PREFIXES[k]) and _gen_playbacks[k] != null:
				var fr: PackedVector2Array = _wav_frames(_streams[ev])
				if not fr.is_empty():
					_gen_frames[ev] = fr
					_gen_index[ev] = k


## Plays `event`; with a `position` (global) it uses a positional voice there.
func play(event: String, position: Vector3 = Vector3.INF) -> void:
	var s: AudioStream = _streams.get(event, null) as AudioStream
	if s == null:
		Log.warn("sfx", "unknown_event", {"event": event})
		return
	var semi: int = _semitones(event)
	var pitch_jitter: float = _pitch_jitter(event)
	var vol_jitter: float = _rng.randf_range(-VOLUME_JITTER_DB, VOLUME_JITTER_DB)
	var pitch: float = pow(2.0, float(semi) / float(SEMITONES)) * (1.0 + pitch_jitter)
	var vol: float = _db[event] + vol_jitter
	if position == Vector3.INF:
		var p: AudioStreamPlayer = _flat[_next_flat]
		_next_flat = (_next_flat + 1) % _flat.size()
		p.stream = s
		p.volume_db = vol
		p.pitch_scale = pitch
		p.play()
	else:
		var p3: AudioStreamPlayer3D
		if _gen_frames.has(event):
			var gi: int = _gen_index[event]
			p3 = _gen_voices[gi]
			p3.volume_db = vol
			p3.pitch_scale = pitch
			p3.global_position = position
			_gen_playbacks[gi].push_buffer(_gen_frames[event])
		else:
			p3 = _spatial[_next_spatial]
			_next_spatial = (_next_spatial + 1) % (_spatial.size() - GEN_PREFIXES.size())
			p3.stream = s
			p3.volume_db = vol
			p3.pitch_scale = pitch
		if BANK.tunings.has(event):
			p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
			p3.attenuation_filter_db = 0.0
		else:
			p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			p3.attenuation_filter_db = DEFAULT_FILTER_DB
		p3.global_position = position
		if not _gen_frames.has(event):
			p3.play()
	var data: Dictionary = {"positional": position != Vector3.INF, "pitch_scale": pitch,
		"pitch_jitter": pitch_jitter, "volume_db": vol, "volume_jitter_db": vol_jitter}
	if BANK.tunings.has(event):
		data["semitones"] = semi
	Log.event("sfx", event, data)


## True when `event` is mapped to a loaded sound (D-126: weapons fall back to hero_shot).
func has_event(event: String) -> bool:
	return _streams.has(event)


## 16-bit PCM WAV at GEN_MIX_RATE as stereo frames (empty for any other format).
static func _wav_frames(st: AudioStream) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var w: AudioStreamWAV = st as AudioStreamWAV
	if w == null or w.format != AudioStreamWAV.FORMAT_16_BITS or int(w.mix_rate) != int(GEN_MIX_RATE):
		return out
	var ch: int = 2 if w.stereo else 1
	var n: int = w.data.size() / (2 * ch)
	out.resize(n)
	for i: int in n:
		var l: float = float(w.data.decode_s16(i * 2 * ch)) / 32768.0
		var r: float = float(w.data.decode_s16(i * 2 * ch + 2 * (ch - 1))) / 32768.0
		out[i] = Vector2(l, r)
	return out


## D-087: seeds the per-play variation (same seed, same sequence; the global RNG is not used).
func seed_variation(value: int) -> void:
	_rng.seed = value


## Relative pitch variation for one play of `event`.
func _pitch_jitter(event: String) -> float:
	if STEADY_PITCH_EVENTS.has(event):
		return 0.0
	var amount: float = TUNED_PITCH_JITTER if BANK.tunings.has(event) else PITCH_JITTER
	return _rng.randf_range(-amount, amount)


## D-080: events tuned to the soundtrack.
func tuned_events() -> PackedStringArray:
	return PackedStringArray(BANK.tunings.keys())


## Semitones over the recording for `event`: its preferred shift snapped to the nearest
## note of the chord playing now (key root + chord tone); 0 for untuned events.
func _semitones(event: String) -> int:
	if not BANK.tunings.has(event):
		return 0
	var want: int = int(BANK.tunings[event])
	var params: MusicParams = MusicDirector.get_params()
	var tones: PackedInt32Array = MusicDirector.current_chord_tones()
	var best: int = 0
	var best_d: int = SEMITONES * 4
	for s: int in range(-MAX_SHIFT, MAX_SHIFT + 1):
		if not _in_chord(tones, s - params.key_root):
			continue
		var d: int = absi(s - want)
		if d < best_d:
			best_d = d
			best = s
	return best


## `rel` semitones over the key root is a chord tone (tones may sit above the octave).
static func _in_chord(tones: PackedInt32Array, rel: int) -> bool:
	for t: int in tones:
		if posmod(t, SEMITONES) == posmod(rel, SEMITONES):
			return true
	return false


func events() -> PackedStringArray:
	return PackedStringArray(_streams.keys())


func stream_path(event: String) -> String:
	return BANK.sounds.get(event, "")


func pool_size() -> int:
	return _flat.size() + _spatial.size()
