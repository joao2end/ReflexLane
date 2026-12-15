extends Node
## D-080: generated electronic soundtrack (autoload "MusicDirector"). A small real-time
## synthesizer feeds an AudioStreamGenerator on the "Music" bus: nothing downloaded, no
## music file. Every sound (kick, hats, bass and arp plucks, the side-chained pad, the
## enemy percussion) is rendered once into a table in _ready; render_block only mixes
## table voices into buffers created once (D-002: no allocation on the audio path).
## Data: res://data/musica.tres (MusicParams). Contract: tests/CONTRATO_musica.md.
##
## Music time = match time: the modes call follow_match_time(t) every physics step and
## the director keeps the beat heard at the speakers on that clock (resync on drift).
## Intensity (0..1, set by the modes from the threats on the field) brings layers in
## by their thresholds, with a short fade.
##
## D-124: the music of the game is a playlist of tracks (res://data/playlist.tres) played
## shuffled (PlaylistOrder) on two streaming players with a crossfade; the synthesizer is
## the fallback when the playlist is empty. The beat clock follows the track playing
## (its bpm, first beat and bar), read from the player position plus the mix latency.
## Contract: tests/CONTRATO_playlist_d124.md.

const DATA: MusicParams = preload("res://data/musica.tres")
## D-124: the playlist data (track paths only: the OGGs are streamed on demand).
const PLAYLIST_DATA: Playlist = preload("res://data/playlist.tres")
const TRACK_PLAYERS: int = 2
## Fade gains never go below this (linear): -80 dB.
const MIN_FADE_GAIN: float = 1e-4
## The crossfade swaps the grid to the incoming track at this progress.
const FLIP_PROGRESS: float = 0.5
## The next track starts loading (in a thread) this long before its crossfade.
const PREFETCH_SECONDS: float = 15.0
## The attack grid time follows the match clock and resyncs to the audio past this drift (s).
const GRID_RESYNC_SECONDS: float = 0.03
const BUS: StringName = &"Music"
const MAX_BLOCK_FRAMES: int = 1024
## Voices mixed at once (oldest stolen when full) and pending enemy hits.
const MAX_VOICES: int = 32
const MAX_HITS: int = 16
const STEPS_PER_BEAT: int = 4
const STEPS_PER_BAR: int = 16
## Half-time groove: each chord lasts two bars, the pad swells every half bar and the
## kick plays beats 1 and 3 (a calm pulse even at a fast grid tempo).
const BARS_PER_CHORD: int = 2
const PAD_STEPS: int = 8
const KICK_PATTERN: PackedFloat32Array = [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0.4, 0, 0, 0, 0]
const HAT_OPEN_PATTERN: PackedFloat32Array = [0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0]
const HAT_CLOSED_PATTERN: PackedFloat32Array = [0, 0, 0, 0, 0.5, 0, 0, 0.3, 0, 0, 0, 0, 0.5, 0, 0, 0.3]
const BASS_PATTERN: PackedFloat32Array = [0, 0, 1, 0, 0, 0, 1, 0.5, 0, 0, 1, 0, 0, 0, 1, 0]
const LAYER_FADE_SECONDS: float = 1.5
## Resync when the beat heard drifts this far from the match time (s).
const RESYNC_SECONDS: float = 0.06
## follow_match_time counts as "following" for this many physics frames.
const FOLLOW_FRAMES: int = 3
const NOISE_SEED: int = 80
const A4_HZ: float = 440.0
const A4_MIDI: int = 69
const SEMITONES: int = 12
## Registers (MIDI) of the instruments: lowest note of the octave each one plays in.
const BASS_REGISTER: int = 40
const PAD_REGISTER: int = 48
const ARP_REGISTER: int = 60
const PERC_REGISTER: int = 72
## Wavetable of the soft saw used by the pad (one cycle).
const WAVETABLE_SIZE: int = 2048
const SAW_HARMONICS: int = 6
const SAW_ROLLOFF: float = 1.5
const PAD_DETUNE_CENTS: float = 7.0
const PAD_CUTOFF_HZ: float = 2200.0
## Pad side-chain shape (fractions of its half bar): quick fade in to a floor, swell, tail fade.
const PAD_FLOOR: float = 0.45
const PAD_ATTACK: float = 0.03
const PAD_SWELL: float = 0.35
const PAD_TAIL: float = 0.02
const KICK_SECONDS: float = 0.32
const KICK_BASE_HZ: float = 54.0
const KICK_SWEEP_HZ: float = 80.0
const KICK_SWEEP_TAU: float = 0.035
const KICK_DECAY_TAU: float = 0.085
const HAT_CLOSED_SECONDS: float = 0.05
const HAT_CLOSED_TAU: float = 0.012
const HAT_OPEN_SECONDS: float = 0.16
const HAT_OPEN_TAU: float = 0.045
const BASS_LENGTH_STEPS: float = 1.8
const BASS_HARMONICS: int = 5
const BASS_BRIGHT_TAU: float = 0.06
const BASS_DECAY_TAU: float = 0.35
const ARP_SECONDS: float = 0.26
const ARP_TAU: float = 0.08
## Chord tone (0 root, 1 third, 2 fifth, 3 octave) of each eighth note of the bar.
const ARP_PATTERN: PackedInt32Array = [0, 1, 2, 3, 2, 1, 2, 3]
const ARP_ACCENT: float = 1.0
const ARP_SOFT: float = 0.7
const CLAP_SECONDS: float = 0.22
const CLAP_BURSTS: PackedFloat32Array = [0.0, 0.011, 0.022]
const CLAP_BURST_TAU: float = 0.004
const CLAP_TAIL_TAU: float = 0.06
const PERC_SECONDS: float = 0.12
const PERC_TAU: float = 0.03
const PERC_OVERTONE: float = 2.76
const ATTACK_SECONDS: float = 0.004
const RELEASE_SECONDS: float = 0.015
## Stereo placement (left, right gains) of each instrument.
const PAN_CENTER: Vector2 = Vector2(1.0, 1.0)
const PAN_HAT: Vector2 = Vector2(0.75, 1.0)
const PAN_PERC: Vector2 = Vector2(1.0, 0.75)
const PAN_ARP_A: Vector2 = Vector2(1.0, 0.65)
const PAN_ARP_B: Vector2 = Vector2(0.65, 1.0)
## Enemy percussion voices by name (MusicParams.enemy_voices).
const VOICE_CLAP: String = "clap"
const VOICE_SNARE: String = "snare"
const VOICE_PERC: String = "perc"

var _params: MusicParams = DATA
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _rate: int = 22050
var _buffer_frames: int = 0

## Sound tables (mono, peak 1). Ids below index into it.
var _tables: Array[PackedFloat32Array] = []
var _t_kick: int = -1
var _t_hat_closed: int = -1
var _t_hat_open: int = -1
var _t_clap: int = -1
var _t_perc: int = -1
## Per chord of the progression: pad (left, right), bass, arp tones (4 per chord).
var _t_pad_l: PackedInt32Array = PackedInt32Array()
var _t_pad_r: PackedInt32Array = PackedInt32Array()
var _t_bass: PackedInt32Array = PackedInt32Array()
var _t_arp: PackedInt32Array = PackedInt32Array()
## Semitones above the key root of each chord's root, third and fifth.
var _chord_tones: Array[PackedInt32Array] = []

## Layer index of each instrument in params.layers (-1 = not in the track).
var _li_pad: int = -1
var _li_kick: int = -1
var _li_hat: int = -1
var _li_bass: int = -1
var _li_arp: int = -1
var _level: PackedFloat32Array = PackedFloat32Array()
var _target: PackedFloat32Array = PackedFloat32Array()
var _snap_levels: bool = true

## Voice pool (pos -1 = free).
var _v_pos: PackedInt32Array = PackedInt32Array()
var _v_off: PackedInt32Array = PackedInt32Array()
var _v_tab_l: PackedInt32Array = PackedInt32Array()
var _v_tab_r: PackedInt32Array = PackedInt32Array()
var _v_gl: PackedFloat32Array = PackedFloat32Array()
var _v_gr: PackedFloat32Array = PackedFloat32Array()
var _next_voice: int = 0
## Pending enemy hits (table -1 = free slot).
var _h_frame: PackedInt32Array = PackedInt32Array()
var _h_tab: PackedInt32Array = PackedInt32Array()

var _mix_l: PackedFloat32Array = PackedFloat32Array()
var _mix_r: PackedFloat32Array = PackedFloat32Array()
var _out: PackedVector2Array = PackedVector2Array()

var _frame: int = 0
var _step: int = 0
var _step_frames: float = 1.0
var _intensity: float = 0.0
var _enemy_hits: int = 0
var _match_time: float = 0.0
var _follow_frame: int = -1000

## D-124 playlist state. `_track` owns the grid (it becomes the incoming one halfway
## through a crossfade); `_cur` is the index of its player.
var _playlist: Playlist = PLAYLIST_DATA
var _order: PlaylistOrder
var _shuffle_seed: int = 0
var _shuffling: bool = false
var _track_players: Array[AudioStreamPlayer] = []
var _cur: int = 0
var _track: PlaylistTrack = null
var _length: float = 0.0
var _next_idx: int = -1
var _prefetch_path: String = ""
var _fading: bool = false
var _flipped: bool = false
var _fade_t: float = 0.0
var _fade_in: int = 1
var _outgoing: PlaylistTrack = null
var _incoming: PlaylistTrack = null
var _duck: float = 0.0
var _time_provider: Callable = Callable()
## The one beat clock of the game (modes and enemies keep a reference), reconfigured in place.
var _clock: BeatClock = BeatClock.new()
## Attack grid time: track time carried by the match clock (see follow_match_time).
var _grid_time: float = 0.0
var _grid_anchor_track: float = 0.0
var _grid_anchor_match: float = 0.0
var _grid_owner: PlaylistTrack = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rate = _params.mix_rate
	_step_frames = 60.0 / _params.bpm / float(STEPS_PER_BEAT) * float(_rate)
	_allocate()
	_find_layers()
	_build_tables()
	reset()
	_player = AudioStreamPlayer.new()
	_player.name = "MusicPlayer"
	_player.bus = BUS
	_player.volume_db = _params.volume_db
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = float(_rate)
	gen.buffer_length = _params.buffer_seconds
	_player.stream = gen
	add_child(_player)
	for i: int in TRACK_PLAYERS:
		var tp: AudioStreamPlayer = AudioStreamPlayer.new()
		tp.name = "TrackPlayer%d" % i
		tp.bus = BUS
		tp.finished.connect(_on_track_finished.bind(i))
		add_child(tp)
		_track_players.append(tp)
	_shuffle_seed = randi()
	_order = PlaylistOrder.new(_playlist.tracks.size(), _shuffle_seed)
	_configure_clock()
	AudioSettings.shared().apply()
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func get_params() -> MusicParams:
	return _params


func get_player() -> AudioStreamPlayer:
	return _player


## Back to music time 0, no voices or hits pending (same calls = same samples).
func reset() -> void:
	_frame = 0
	_step = 0
	_next_voice = 0
	_v_pos.fill(-1)
	_v_off.fill(0)
	_h_tab.fill(-1)
	_snap_levels = true


func get_song_time() -> float:
	return float(_frame) / float(_rate)


func set_intensity(x: float) -> void:
	_intensity = clampf(x, 0.0, 1.0)
	for i: int in _target.size():
		_target[i] = 1.0 if _layer_on(i) else 0.0


func get_intensity() -> float:
	return _intensity


## Intensity for `threats` enemies/hazards on the field (data: MusicParams).
func intensity_for(threats: int) -> float:
	return clampf(_params.intensity_base + _params.intensity_per_threat * float(threats), 0.0, 1.0)


func get_active_layers() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for i: int in _params.layers.size():
		if _layer_on(i):
			out.append(_params.layers[i])
	return out


## Schedules the percussion `voice` at music time `grid_t` (now if it already passed).
func enemy_hit(voice: String, grid_t: float) -> void:
	var tab: int = _t_perc
	if voice == VOICE_CLAP or voice == VOICE_SNARE:
		tab = _t_clap
	var slot: int = _h_tab.find(-1)
	if slot < 0:
		slot = _enemy_hits % MAX_HITS
	_h_tab[slot] = tab
	_h_frame[slot] = roundi(grid_t * float(_rate))
	_enemy_hits += 1
	Log.event("music", "enemy_hit", {"voice": voice, "grid_t": grid_t, "t": _match_time})


## The i-th enemy percussion voice of the data (wraps): Kiting shots use 0.
func enemy_voice(i: int) -> String:
	var v: PackedStringArray = _params.enemy_voices
	return v[i % v.size()] if not v.is_empty() else VOICE_PERC


func get_enemy_hit_count() -> int:
	return _enemy_hits


func follow_match_time(t: float) -> void:
	_match_time = t
	_follow_frame = Engine.get_physics_frames()
	if _time_provider.is_valid():
		advance(get_physics_process_delta_time())
	_update_grid_time()


func get_match_time() -> float:
	return _match_time


# --- D-124 playlist ----------------------------------------------------------------

func get_playlist() -> Playlist:
	return _playlist


## Swaps the playlist (an empty one leaves the synthesizer as the music) and stops it.
func set_playlist(p: Playlist) -> void:
	stop_playlist()
	_playlist = p if p != null else Playlist.new()
	_order = PlaylistOrder.new(_playlist.tracks.size(), _shuffle_seed)


func set_shuffle_seed(seed: int) -> void:
	_shuffle_seed = seed
	_order.reset(seed)
	if _track != null and not _fading:
		_order.avoid(_playlist.index_of(_track.id))
		_next_idx = _order.next()


## Plays the playlist shuffled: the first pick when stopped, a crossfade to it from the
## menu track; nothing to play (empty playlist) leaves the synthesizer.
func play_playlist() -> void:
	if _playlist.tracks.is_empty():
		stop_playlist()
		return
	if _track == null:
		_play_now(_order.next())
	elif not _shuffling:
		_start_crossfade(_next_idx)
	_shuffling = true


## The menu track (crossfade when another one plays); it counts as the last pick.
func play_menu_track() -> void:
	var idx: int = _playlist.index_of(_playlist.menu_track_id)
	if idx < 0:
		return
	_shuffling = false
	var menu: PlaylistTrack = _playlist.tracks[idx]
	if _track == null:
		_play_now(idx)
	elif (_fading and _incoming != menu) or (not _fading and _track != menu):
		_start_crossfade(idx)
		_order.avoid(idx)


## Plays track `id` at once (no crossfade); unknown ids change nothing.
func play_track(id: String) -> void:
	var idx: int = _playlist.index_of(id)
	if idx >= 0:
		_play_now(idx)


func stop_playlist() -> void:
	for tp: AudioStreamPlayer in _track_players:
		tp.stop()
		tp.stream = null
	_track = null
	_outgoing = null
	_incoming = null
	_fading = false
	_shuffling = false
	_next_idx = -1
	_length = 0.0
	_prefetch_path = ""
	_configure_clock()
	_apply_volumes()
	if _player != null:
		_player.stream_paused = false


func is_playlist_active() -> bool:
	return _track != null


func is_synth_audible() -> bool:
	return _track == null


func get_current_track() -> PlaylistTrack:
	return _track


func get_current_track_id() -> String:
	return _track.id if _track != null else ""


func get_incoming_track_id() -> String:
	return _incoming.id if _fading and _incoming != null else ""


func get_playlist_players() -> Array[AudioStreamPlayer]:
	return _track_players


func get_current_player() -> AudioStreamPlayer:
	return _track_players[_cur] if not _track_players.is_empty() else null


func get_track_length() -> float:
	return _length


func is_crossfading() -> bool:
	return _fading


func get_crossfade_progress() -> float:
	return clampf(_fade_t / maxf(_playlist.crossfade_seconds, 0.001), 0.0, 1.0)


## Ducks every music player by `db` (D-102 pause); 0 undoes it.
func set_duck_db(db: float) -> void:
	_duck = db
	_apply_volumes()


func get_duck_db() -> float:
	return _duck


## Injects the track clock (func() -> float, time of the current track) for tests;
## an empty Callable goes back to the player position.
func set_track_time_provider(c: Callable) -> void:
	_time_provider = c


## Attack grid time (track time carried by the match clock, resynced to the audio).
func get_grid_time() -> float:
	return _grid_time


## One step of the playlist: starts the crossfade near the end of the track, moves the
## fade (volume only), swaps the grid halfway and stops the outgoing track at the end.
func advance(delta: float) -> void:
	if _track == null:
		return
	var cf: float = _playlist.crossfade_seconds
	if not _fading:
		var t: float = get_track_time()
		if _prefetch_path == "" and t >= _length - cf - PREFETCH_SECONDS:
			_prefetch_next()
		if t >= _length - cf:
			_start_crossfade(_next_idx)
		return
	_fade_t = minf(_fade_t + delta, cf)
	if not _flipped and get_crossfade_progress() >= FLIP_PROGRESS:
		_flip()
	if _fade_t >= cf:
		_end_fade()
	else:
		_apply_volumes()


## Seconds inside the current track: player position plus the time since the last mix,
## minus the output latency (the synthesizer fallback runs on the match time).
func get_track_time() -> float:
	if _track == null:
		return _match_time
	if _time_provider.is_valid():
		return float(_time_provider.call())
	var p: AudioStreamPlayer = _track_players[_cur]
	return maxf(p.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency(), 0.0)


## The attack grid: the current track's (or musica.tres without a playlist).
func get_beat_clock() -> BeatClock:
	return _clock


## Level (dB, before the bus) of the music heard, with the duck.
func get_music_db() -> float:
	if _track == null:
		return _params.volume_db - _duck
	return _playlist.volume_db + _track.gain_db - _duck


## Plays track `idx` on the current player at once (cancels a crossfade).
func _play_now(idx: int) -> void:
	if idx < 0 or idx >= _playlist.tracks.size():
		return
	_cancel_fade()
	_track = _playlist.tracks[idx]
	_start_on(_cur, _track)
	var s: AudioStream = _track_players[_cur].stream
	_length = s.get_length() if s != null else 0.0
	_configure_clock()
	_order.avoid(idx)
	_next_idx = _order.next()
	_prefetch_path = ""
	_player.stream_paused = true
	_apply_volumes()


func _start_crossfade(idx: int) -> void:
	if idx < 0 or idx >= _playlist.tracks.size():
		return
	if _fading:
		if not _flipped:
			_flip()
		_end_fade()
	_outgoing = _track
	_incoming = _playlist.tracks[idx]
	_fade_in = 1 - _cur
	_start_on(_fade_in, _incoming)
	_fading = true
	_flipped = false
	_fade_t = 0.0
	_apply_volumes()


## Halfway: the incoming track owns the grid (and picks the one after it).
func _flip() -> void:
	_flipped = true
	_track = _incoming
	_cur = _fade_in
	var s: AudioStream = _track_players[_cur].stream
	_length = s.get_length() if s != null else 0.0
	_configure_clock()
	_next_idx = _order.next()
	_prefetch_path = ""


func _end_fade() -> void:
	_fading = false
	var out: AudioStreamPlayer = _track_players[1 - _cur]
	out.stop()
	out.stream = null
	_outgoing = null
	_incoming = null
	_apply_volumes()


func _cancel_fade() -> void:
	_fading = false
	_outgoing = null
	_incoming = null
	var other: AudioStreamPlayer = _track_players[1 - _cur]
	other.stop()
	other.stream = null


func _start_on(pi: int, t: PlaylistTrack) -> void:
	var p: AudioStreamPlayer = _track_players[pi]
	p.stop()
	p.stream = _stream_for(t.file)
	p.play()


## The stream of `path`: the prefetched one when loaded in a thread, else loaded now.
func _stream_for(path: String) -> AudioStream:
	var s: AudioStream = null
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		s = ResourceLoader.load_threaded_get(path) as AudioStream
	if s == null:
		s = load(path) as AudioStream
	return s


## Starts loading the next track in a thread (once per track).
func _prefetch_next() -> void:
	if _next_idx < 0 or _next_idx >= _playlist.tracks.size():
		_prefetch_path = "-"
		return
	_prefetch_path = _playlist.tracks[_next_idx].file
	if ResourceLoader.load_threaded_get_status(_prefetch_path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(_prefetch_path)


func _configure_clock() -> void:
	if _track != null:
		_clock.configure(_track.bpm, _params.attack_subdivision, _track.first_beat_offset, _track.beats_per_bar)
	else:
		_clock.configure(_params.bpm, _params.attack_subdivision, 0.0, 4)


func _apply_volumes() -> void:
	if _player != null:
		_player.volume_db = _params.volume_db - _duck
	if _track_players.is_empty():
		return
	if _fading:
		var a: float = get_crossfade_progress() * PI * 0.5
		_track_players[1 - _fade_in].volume_db = _level_db(_outgoing) + linear_to_db(maxf(cos(a), MIN_FADE_GAIN))
		_track_players[_fade_in].volume_db = _level_db(_incoming) + linear_to_db(maxf(sin(a), MIN_FADE_GAIN))
	elif _track != null:
		_track_players[_cur].volume_db = _level_db(_track)


func _level_db(t: PlaylistTrack) -> float:
	return _playlist.volume_db + (t.gain_db if t != null else 0.0) - _duck


## The grid time follows the match clock (smooth, one value per physics step) and snaps
## back to the track time on a new track or when they drift apart (pause, audio jitter).
func _update_grid_time() -> void:
	var raw: float = get_track_time()
	var carried: float = _grid_anchor_track + (_match_time - _grid_anchor_match)
	if _grid_owner != _track or absf(raw - carried) > GRID_RESYNC_SECONDS:
		_grid_owner = _track
		_grid_anchor_track = raw
		_grid_anchor_match = _match_time
		carried = raw
	_grid_time = carried


## A track that ends without its crossfade goes straight to the next pick.
func _on_track_finished(i: int) -> void:
	if i == _cur and _track != null and not _fading and _shuffling:
		_play_now(_next_idx)


## Semitones above the key root of the chord playing now (root, third, fifth).
func current_chord_tones() -> PackedInt32Array:
	return _chord_tones[_chord_at(_step)]


## Generates the next `frames` stereo frames into the buffer made once and returns it.
func render_block(frames: int) -> PackedVector2Array:
	var n: int = clampi(frames, 1, MAX_BLOCK_FRAMES)
	if _snap_levels:
		_snap_levels = false
		for i: int in _level.size():
			_level[i] = _target[i]
	_fade_levels(n)
	_mix_l.fill(0.0)
	_mix_r.fill(0.0)
	_sequence(n)
	_mix_voices(n)
	for i: int in n:
		_out[i] = Vector2(clampf(_mix_l[i], -1.0, 1.0), clampf(_mix_r[i], -1.0, 1.0))
	_frame += n
	return _out


func _process(delta: float) -> void:
	# An injected track clock (tests) belongs to the mode following it: then the playlist
	# advances from follow_match_time instead (never after that mode is gone).
	if not _time_provider.is_valid():
		advance(delta)
	if _playback == null or _track != null:
		return
	var avail: int = _playback.get_frames_available()
	_buffer_frames = maxi(_buffer_frames, avail)
	_follow(avail)
	while avail > 0:
		var n: int = mini(avail, MAX_BLOCK_FRAMES)
		# Read _out directly: holding the returned array in a local would make the next
		# block copy it (copy on write) instead of reusing it.
		render_block(n)
		if n == MAX_BLOCK_FRAMES:
			_playback.push_buffer(_out)
		else:
			for i: int in n:
				_playback.push_frame(_out[i])
		avail -= n


## Keeps the beat at the speakers on the match clock while a mode follows it.
func _follow(avail: int) -> void:
	if Engine.get_physics_frames() - _follow_frame > FOLLOW_FRAMES:
		return
	var queued: float = float(_buffer_frames - avail) / float(_rate)
	var heard: float = get_song_time() - queued
	if absf(heard - _match_time) > RESYNC_SECONDS:
		_frame = maxi(roundi((_match_time + queued) * float(_rate)), 0)
		_step = ceili(float(_frame) / _step_frames)


func _layer_on(i: int) -> bool:
	return i < _params.layer_thresholds.size() and _params.layer_thresholds[i] <= _intensity + 1e-6


func _fade_levels(n: int) -> void:
	var step: float = float(n) / (LAYER_FADE_SECONDS * float(_rate))
	for i: int in _level.size():
		_level[i] = move_toward(_level[i], _target[i], step)


## Triggers the sequencer steps and enemy hits that start inside this block.
func _sequence(n: int) -> void:
	var end: int = _frame + n
	while true:
		var sf: int = roundi(float(_step) * _step_frames)
		if sf >= end:
			break
		_play_step(_step, maxi(sf - _frame, 0))
		_step += 1
	for j: int in MAX_HITS:
		if _h_tab[j] >= 0 and _h_frame[j] < end:
			var g: float = _params.enemy_gain
			var pan: Vector2 = PAN_CENTER if _h_tab[j] == _t_clap else PAN_PERC
			_trigger(_h_tab[j], _h_tab[j], g * pan.x, g * pan.y, maxi(_h_frame[j] - _frame, 0))
			_h_tab[j] = -1


## One sixteenth step: each instrument plays its bar pattern (gain per step, 0 = rest).
func _play_step(k: int, off: int) -> void:
	var chord: int = _chord_at(k)
	var s: int = k % STEPS_PER_BAR
	var gp: float = _gain(_li_pad)
	if gp > 0.0 and s % PAD_STEPS == 0:
		_trigger(_t_pad_l[chord], _t_pad_r[chord], gp, gp, off)
	var gk: float = _gain(_li_kick) * KICK_PATTERN[s]
	if gk > 0.0:
		_trigger(_t_kick, _t_kick, gk, gk, off)
	var gh: float = _gain(_li_hat)
	if gh > 0.0 and HAT_OPEN_PATTERN[s] > 0.0:
		gh *= HAT_OPEN_PATTERN[s]
		_trigger(_t_hat_open, _t_hat_open, gh * PAN_HAT.x, gh * PAN_HAT.y, off)
	elif gh > 0.0 and HAT_CLOSED_PATTERN[s] > 0.0:
		gh *= HAT_CLOSED_PATTERN[s]
		_trigger(_t_hat_closed, _t_hat_closed, gh * PAN_HAT.y, gh * PAN_HAT.x, off)
	var gb: float = _gain(_li_bass) * BASS_PATTERN[s]
	if gb > 0.0:
		_trigger(_t_bass[chord], _t_bass[chord], gb, gb, off)
	var ga: float = _gain(_li_arp)
	if ga > 0.0 and s % 2 == 0:
		ga *= ARP_ACCENT if s % STEPS_PER_BEAT == 0 else ARP_SOFT
		var pan: Vector2 = PAN_ARP_A if s % 8 < 4 else PAN_ARP_B
		var t: int = _t_arp[chord * 4 + ARP_PATTERN[s / 2]]
		_trigger(t, t, ga * pan.x, ga * pan.y, off)


func _gain(layer: int) -> float:
	if layer < 0:
		return 0.0
	return _level[layer] * _params.layer_gains[layer]


func _chord_at(step: int) -> int:
	return (step / (STEPS_PER_BAR * BARS_PER_CHORD)) % _chord_tones.size()


func _trigger(tab_l: int, tab_r: int, gl: float, gr: float, off: int) -> void:
	var v: int = _next_voice
	_next_voice = (_next_voice + 1) % MAX_VOICES
	_v_pos[v] = 0
	_v_off[v] = off
	_v_tab_l[v] = tab_l
	_v_tab_r[v] = tab_r
	_v_gl[v] = gl
	_v_gr[v] = gr


func _mix_voices(n: int) -> void:
	for v: int in MAX_VOICES:
		var pos: int = _v_pos[v]
		if pos < 0:
			continue
		var off: int = _v_off[v]
		var tl: PackedFloat32Array = _tables[_v_tab_l[v]]
		var tr: PackedFloat32Array = _tables[_v_tab_r[v]]
		var size: int = tl.size()
		var count: int = mini(n - off, size - pos)
		var gl: float = _v_gl[v]
		var gr: float = _v_gr[v]
		var src: int = pos - off
		for i: int in range(off, off + count):
			_mix_l[i] += tl[src + i] * gl
			_mix_r[i] += tr[src + i] * gr
		pos += count
		_v_pos[v] = pos if pos < size else -1
		_v_off[v] = 0


# --- setup (runs once) --------------------------------------------------------------

func _allocate() -> void:
	_mix_l.resize(MAX_BLOCK_FRAMES)
	_mix_r.resize(MAX_BLOCK_FRAMES)
	_out.resize(MAX_BLOCK_FRAMES)
	_v_pos.resize(MAX_VOICES)
	_v_off.resize(MAX_VOICES)
	_v_tab_l.resize(MAX_VOICES)
	_v_tab_r.resize(MAX_VOICES)
	_v_gl.resize(MAX_VOICES)
	_v_gr.resize(MAX_VOICES)
	_h_frame.resize(MAX_HITS)
	_h_tab.resize(MAX_HITS)
	_level.resize(_params.layers.size())
	_target.resize(_params.layers.size())
	set_intensity(0.0)


func _find_layers() -> void:
	var l: PackedStringArray = _params.layers
	_li_pad = l.find("pad")
	_li_kick = l.find("kick")
	_li_hat = l.find("hat")
	_li_bass = l.find("bass")
	_li_arp = l.find("arp")


func _add(t: PackedFloat32Array) -> int:
	_normalize(t)
	_tables.append(t)
	return _tables.size() - 1


func _build_tables() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = NOISE_SEED
	_t_kick = _add(_kick())
	_t_hat_closed = _add(_hat(HAT_CLOSED_SECONDS, HAT_CLOSED_TAU, rng))
	_t_hat_open = _add(_hat(HAT_OPEN_SECONDS, HAT_OPEN_TAU, rng))
	_t_clap = _add(_clap(rng))
	_t_perc = _add(_perc(PERC_REGISTER + posmod(_params.key_root, SEMITONES)))
	var wave: PackedFloat32Array = _soft_saw()
	var pad_frames: int = roundi(_step_frames * float(PAD_STEPS))
	var arp_cache: Dictionary = {}
	for degree: int in _params.progression:
		var tones: PackedInt32Array = PackedInt32Array([_semi(degree), _semi(degree + 2), _semi(degree + 4)])
		_chord_tones.append(tones)
		var root: int = posmod(_params.key_root + tones[0], SEMITONES)
		var pad_notes: PackedInt32Array = PackedInt32Array()
		for t: int in tones:
			pad_notes.append(PAD_REGISTER + root + t - tones[0])
		pad_notes.append(PAD_REGISTER + root + SEMITONES)
		_t_pad_l.append(_add(_pad(pad_notes, pad_frames, wave, -1.0)))
		_t_pad_r.append(_add(_pad(pad_notes, pad_frames, wave, 1.0)))
		_t_bass.append(_add(_bass(BASS_REGISTER + posmod(root - BASS_REGISTER, SEMITONES))))
		var arp_notes: PackedInt32Array = PackedInt32Array()
		for t: int in tones:
			arp_notes.append(ARP_REGISTER + root + t - tones[0])
		arp_notes.append(ARP_REGISTER + root + SEMITONES)
		for m: int in arp_notes:
			if not arp_cache.has(m):
				arp_cache[m] = _add(_pluck(m))
			_t_arp.append(int(arp_cache[m]))


## Semitones above the key root of scale degree `idx` (wraps up an octave).
func _semi(idx: int) -> int:
	var n: int = _params.scale.size()
	return _params.scale[idx % n] + SEMITONES * (idx / n)


static func _hz(midi: int) -> float:
	return A4_HZ * pow(2.0, float(midi - A4_MIDI) / float(SEMITONES))


func _frames(seconds: float) -> int:
	return maxi(roundi(seconds * float(_rate)), 1)


## Short fade in/out so no table starts or ends with a click.
func _edges(t: PackedFloat32Array, attack: float, release: float) -> void:
	var a: int = _frames(attack)
	var r: int = _frames(release)
	var n: int = t.size()
	for i: int in mini(a, n):
		t[i] *= float(i) / float(a)
	for i: int in mini(r, n):
		t[n - 1 - i] *= float(i) / float(r)


static func _normalize(t: PackedFloat32Array) -> void:
	var peak: float = 0.0
	for v: float in t:
		peak = maxf(peak, absf(v))
	if peak <= 0.0:
		return
	for i: int in t.size():
		t[i] /= peak


func _kick() -> PackedFloat32Array:
	var n: int = _frames(KICK_SECONDS)
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(n)
	var ph: float = 0.0
	for i: int in n:
		var s: float = float(i) / float(_rate)
		ph += TAU * (KICK_BASE_HZ + KICK_SWEEP_HZ * exp(-s / KICK_SWEEP_TAU)) / float(_rate)
		t[i] = sin(ph) * exp(-s / KICK_DECAY_TAU)
	_edges(t, ATTACK_SECONDS * 0.5, RELEASE_SECONDS)
	return t


## High-passed noise with an exponential decay.
func _hat(seconds: float, tau: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n: int = _frames(seconds)
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(n)
	var lp: float = 0.0
	var smooth: float = 0.0
	for i: int in n:
		var x: float = rng.randf_range(-1.0, 1.0)
		lp += 0.45 * (x - lp)
		var hp: float = x - lp
		smooth += 0.6 * (hp - smooth)  # takes the harshest top off
		t[i] = smooth * exp(-float(i) / float(_rate) / tau)
	_edges(t, 0.001, RELEASE_SECONDS * 0.5)
	return t


func _clap(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n: int = _frames(CLAP_SECONDS)
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(n)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i: int in n:
		var s: float = float(i) / float(_rate)
		var x: float = rng.randf_range(-1.0, 1.0)
		lp1 += 0.5 * (x - lp1)
		lp2 += 0.25 * ((x - lp1) - lp2)  # band around 1-2 kHz
		var env: float = 0.6 * exp(-s / CLAP_TAIL_TAU)
		for b: float in CLAP_BURSTS:
			if s >= b:
				env += exp(-(s - b) / CLAP_BURST_TAU)
		t[i] = lp2 * env
	_edges(t, 0.001, RELEASE_SECONDS)
	return t


## Tuned wood/rim hit on the key root.
func _perc(midi: int) -> PackedFloat32Array:
	var n: int = _frames(PERC_SECONDS)
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(n)
	var f: float = _hz(midi)
	for i: int in n:
		var s: float = float(i) / float(_rate)
		var w: float = TAU * f * s
		t[i] = (sin(w) + 0.35 * sin(w * PERC_OVERTONE) * exp(-s / (PERC_TAU * 0.4))) * exp(-s / PERC_TAU)
	_edges(t, 0.001, RELEASE_SECONDS * 0.5)
	return t


## One cycle of a soft saw (few harmonics, rolled off).
func _soft_saw() -> PackedFloat32Array:
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(WAVETABLE_SIZE)
	for i: int in WAVETABLE_SIZE:
		var x: float = TAU * float(i) / float(WAVETABLE_SIZE)
		var v: float = 0.0
		for h: int in range(1, SAW_HARMONICS + 1):
			v += sin(x * float(h)) / pow(float(h), SAW_ROLLOFF)
		t[i] = v
	_normalize(t)
	return t


## Half a bar of the chord: detuned soft saws, low-passed, with the side-chain swell.
func _pad(notes: PackedInt32Array, n: int, wave: PackedFloat32Array, side: float) -> PackedFloat32Array:
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(n)
	var mask: int = WAVETABLE_SIZE - 1
	for k: int in notes.size():
		for det: float in [-PAD_DETUNE_CENTS, PAD_DETUNE_CENTS * 0.6]:
			var f: float = _hz(notes[k]) * pow(2.0, det * side / 1200.0)
			var inc: float = f * float(WAVETABLE_SIZE) / float(_rate)
			var ph: float = float(WAVETABLE_SIZE) * fmod(0.37 * float(k) + 0.21 * side + 0.5, 1.0)
			for i: int in n:
				t[i] += wave[int(ph) & mask]
				ph += inc
	var a: float = 1.0 - exp(-TAU * PAD_CUTOFF_HZ / float(_rate))
	var y1: float = 0.0
	var y2: float = 0.0
	for i: int in n:
		y1 += a * (t[i] - y1)
		y2 += a * (y1 - y2)
		var x: float = float(i) / float(n)
		var env: float = PAD_FLOOR * minf(x / PAD_ATTACK, 1.0) + (1.0 - PAD_FLOOR) * smoothstep(0.0, PAD_SWELL, x)
		env *= minf((1.0 - x) / PAD_TAIL, 1.0)
		t[i] = y2 * env
	return t


## An eighth-note bass pluck: harmonics that darken quickly over a soft decay.
func _bass(midi: int) -> PackedFloat32Array:
	var n: int = roundi(_step_frames * BASS_LENGTH_STEPS)
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(n)
	var f: float = _hz(midi)
	for i: int in n:
		var s: float = float(i) / float(_rate)
		var w: float = TAU * f * s
		var v: float = sin(w)
		for h: int in range(2, BASS_HARMONICS + 1):
			v += sin(w * float(h)) / float(h) * exp(-s * float(h) / BASS_BRIGHT_TAU)
		t[i] = v * exp(-s / BASS_DECAY_TAU)
	_edges(t, ATTACK_SECONDS, RELEASE_SECONDS)
	return t


## A soft bell-like pluck for the arpeggio.
func _pluck(midi: int) -> PackedFloat32Array:
	var n: int = _frames(ARP_SECONDS)
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(n)
	var f: float = _hz(midi)
	for i: int in n:
		var s: float = float(i) / float(_rate)
		var w: float = TAU * f * s
		t[i] = (sin(w) + 0.4 * sin(2.0 * w) * exp(-s / (ARP_TAU * 0.5)) \
			+ 0.15 * sin(3.0 * w) * exp(-s / (ARP_TAU * 0.3))) * exp(-s / ARP_TAU)
	_edges(t, ATTACK_SECONDS * 0.5, RELEASE_SECONDS)
	return t
