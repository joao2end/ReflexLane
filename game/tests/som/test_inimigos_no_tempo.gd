extends "res://tests/_support/playlist.gd"
## D-080: os disparos inimigos ficam no tempo da batida. Kiting: o inicio do ataque do corpo a
## corpo e do atirador cai na grade (60 / bpm / attack_subdivision, contada do tempo 0 da partida),
## com tolerancia de 1 frame de fisica; cada disparo do atirador vira um elemento ritmico da
## musica. A intensidade da partida chega a musica.
## Contrato: tests/CONTRATO_musica.md (secao 5).

const ELO: String = "ouro"
const DIFFICULTY: String = "res://src/core/difficulty.gd"
const MELEE_SECONDS: float = 4.0
const SHOOTER_SECONDS: float = 6.0
const RATE_SLACK: float = 1.5
const INTENSITY_FRAMES: int = 10
## D-124: a grade e a da faixa tocando. O teste fixa a faixa e injeta o relogio de audio como
## "tempo da partida + PIN_SHIFT"; _shift = PIN_SHIFT - deslocamento da 1a batida da faixa.
const PIN_TRACK: String = "subspace"
const PIN_SHIFT: float = 0.37

var _shift: float = 0.0



func after_each() -> void:
	super.after_each()
	var d: Node = get_tree().root.get_node_or_null(^"MusicDirector")
	if d != null and d.has_method(&"set_intensity"):
		d.call(&"set_intensity", 0.0)


func _ranged_windup() -> float:
	var s: GDScript = need_script(DIFFICULTY)
	if s == null:
		return NAN
	var p: Object = s.call(&"params", ELO) as Object
	return num(p, "ranged_windup")


func _ranged_range() -> float:
	var s: GDScript = need_script(DIFFICULTY)
	if s == null:
		return NAN
	var p: Object = s.call(&"params", ELO) as Object
	return num(p, "ranged_attack_range")


func _kiting(enemies: Array, passive: bool = false) -> Node:
	Log.clear_buffer()
	var m: Node = spawn_music_mode(KITING, {"elo": ELO, "player_pos": [0, 0, 0], "enemies": enemies,
		"enemies_passive": passive})
	if m == null:
		return null
	for meth: String in ["get_enemies", "get_run", "get_projectiles"]:
		if not need_method(m, meth):
			return null
	if not _pin(m):
		return null
	return m


## D-124: fixa a faixa e o relogio de audio (tempo da partida + PIN_SHIFT) antes do primeiro ataque.
func _pin(m: Node) -> bool:
	var d: Node = dj()
	if d == null:
		return false
	var t: Object = track_of(PIN_TRACK)
	if t == null:
		return false
	d.call(&"play_track", PIN_TRACK)
	_shift = PIN_SHIFT - float(t.get("first_beat_offset"))
	d.call(&"set_track_time_provider", func() -> float: return (_kiting_time(m) + PIN_SHIFT) if is_instance_valid(m) else 0.0)
	return true


func _kiting_time(m: Node) -> float:
	var run: Object = m.call(&"get_run") as Object
	var clock: Object = run.get("clock") as Object
	return float(clock.get("elapsed"))


## Roda `seconds` de partida e devolve os tempos (tempo da partida) em que algum inimigo
## comecou um windup (is_winding_up passou de false para true).
## Amostra a cada passo de fisica (sonda depois de todos os nos), entao o tempo e o do frame
## em que o windup comecou.
func _watch_attack_starts(m: Node, seconds: float) -> PackedFloat32Array:
	var starts: Array[float] = []
	var winding: Dictionary = {}
	var mismatch: Array[float] = []
	var pr: FrameProbe = probe(func() -> void:
		if not is_instance_valid(m) or not m.is_inside_tree():
			return
		var t: float = _kiting_time(m)
		if absf(float(m.call(&"get_music_time")) - t) > 1e-9:
			mismatch.append(t)
		for e: Variant in m.call(&"get_enemies") as Array:
			var n: Node = e as Node
			if n == null or not n.has_method(&"is_winding_up"):
				continue
			var w: bool = bool(n.call(&"is_winding_up"))
			var id: int = n.get_instance_id()
			if w and not bool(winding.get(id, false)):
				starts.append(t)
			winding[id] = w
	)
	await run_frames(pr, int(seconds * _tps()))
	pr.on_frame = Callable()
	assert_eq(mismatch.size(), 0, "Kiting: get_music_time() = run.clock.elapsed em todo frame")
	return PackedFloat32Array(starts)


func _assert_on_grid(times: PackedFloat32Array, grid: float, what: String) -> void:
	var tol: float = frame_s() + 1e-4
	for t: float in times:
		assert_lte(grid_distance(t + _shift, grid), tol,
			"%s em t=%.4f s fora da grade de %.4f s (distancia %.4f > 1 frame)" % [what, t, grid, grid_distance(t + _shift, grid)])


func _logged_times(cat: String, ev: String, field: String = "t") -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for e: Dictionary in Log.find(cat, ev):
		var data: Dictionary = e["data"] as Dictionary
		if not data.has(field):
			fail_test("contrato: %s/%s precisa do campo '%s'" % [cat, ev, field])
			return out
		out.append(float(data[field]))
	return out


# --- Kiting -------------------------------------------------------------------

func test_kiting_expoe_o_relogio_de_batidas() -> void:
	var m: Node = _kiting([[-8, 0, -8]], true)
	if m == null:
		return
	await wait_physics_frames(5)
	mode_grid(m)
	assert_almost_eq(float(m.call(&"get_music_time")), _kiting_time(m), 1e-9, "get_music_time() = tempo da partida")


func test_corpo_a_corpo_comeca_o_ataque_na_grade() -> void:
	var m: Node = _kiting([[1.2, 0, 0]])
	if m == null:
		return
	var grid: float = mode_grid(m)
	if is_nan(grid):
		return
	var starts: PackedFloat32Array = await _watch_attack_starts(m, MELEE_SECONDS)
	assert_gte(starts.size(), 2, "pre-condicao: o corpo a corpo colado ataca mais de uma vez em %d s" % int(MELEE_SECONDS))
	_assert_on_grid(starts, grid, "inicio do ataque do corpo a corpo")
	if starts.size() > 0:
		assert_lte(starts[0], grid + 2.0 * frame_s() + 1e-4,
			"no alcance e pronto, o primeiro ataque sai no proximo ponto da grade (sem atraso grande)")
	var logged: PackedFloat32Array = _logged_times("combat", "enemy_attack_start")
	assert_gte(logged.size(), 2, "cada inicio de ataque loga combat/enemy_attack_start {by, type, t}")
	assert_lte(absi(logged.size() - starts.size()), 1, "um log por inicio de ataque observado")
	_assert_on_grid(logged, grid, "combat/enemy_attack_start (t)")
	for e: Dictionary in Log.find("combat", "enemy_attack_start"):
		assert_eq(str((e["data"] as Dictionary).get("type", "")), "melee", "type do corpo a corpo = melee")


func test_atirador_comeca_a_telegrafia_na_grade() -> void:
	var r: float = _ranged_range()
	if is_nan(r):
		return
	var m: Node = _kiting([{"pos": [r * 0.6, 0, 0], "type": "ranged"}])
	if m == null:
		return
	var grid: float = mode_grid(m)
	if is_nan(grid):
		return
	var starts: PackedFloat32Array = await _watch_attack_starts(m, SHOOTER_SECONDS)
	assert_gte(starts.size(), 2, "pre-condicao: o atirador no alcance ataca mais de uma vez em %d s" % int(SHOOTER_SECONDS))
	_assert_on_grid(starts, grid, "inicio da telegrafia do atirador")
	var logged: PackedFloat32Array = _logged_times("combat", "enemy_attack_start")
	_assert_on_grid(logged, grid, "combat/enemy_attack_start (t) do atirador")
	for e: Dictionary in Log.find("combat", "enemy_attack_start"):
		assert_eq(str((e["data"] as Dictionary).get("type", "")), "ranged", "type do atirador = ranged")


func test_cada_disparo_do_atirador_e_um_elemento_ritmico() -> void:
	var r: float = _ranged_range()
	var windup: float = _ranged_windup()
	var p: Resource = music_params()
	if is_nan(r) or is_nan(windup) or p == null:
		return
	var d: Node = director()
	if d == null:
		return
	var m: Node = _kiting([{"pos": [r * 0.6, 0, 0], "type": "ranged"}])
	if m == null:
		return
	var grid: float = mode_grid(m)
	if is_nan(grid):
		return
	var hits_before: int = int(d.call(&"get_enemy_hit_count"))
	await wait_physics_frames(int(SHOOTER_SECONDS * _tps()))
	var fired: int = Log.find("combat", "projectile_fired").size()
	assert_gte(fired, 2, "pre-condicao: o atirador disparou")
	var hits: Array[Dictionary] = Log.find("music", "enemy_hit")
	assert_eq(hits.size(), fired, "um music/enemy_hit por combat/projectile_fired")
	assert_eq(int(d.call(&"get_enemy_hit_count")) - hits_before, fired, "o sintetizador contou cada disparo")
	var voices: PackedStringArray = p.get("enemy_voices") as PackedStringArray
	for e: Dictionary in hits:
		var data: Dictionary = e["data"] as Dictionary
		var g: float = float(data.get("grid_t", NAN))
		var t: float = float(data.get("t", NAN))
		assert_has(voices, str(data.get("voice", "")), "voz do disparo e uma das enemy_voices")
		assert_lte(grid_distance(g + _shift, grid), 1e-4, "grid_t=%.4f e ponto da grade da faixa" % g)
		assert_between(g, t - windup - 2.0 * frame_s() - 1e-4, t + grid + frame_s() + 1e-4,
			"a batida do disparo (grid_t) fica junto do disparo (t=%.4f)" % t)


func test_intensidade_sobe_com_mais_inimigos_vivos() -> void:
	var d: Node = director()
	if d == null:
		return
	var one: Node = _kiting([[-8, 0, -8]], true)
	if one == null:
		return
	await wait_physics_frames(INTENSITY_FRAMES)
	var low: float = float(d.call(&"get_intensity"))
	var low_layers: int = (d.call(&"get_active_layers") as PackedStringArray).size()
	remove_child(one)
	one.free()
	await wait_physics_frames(2)
	var five: Node = _kiting([[-8, 0, -8], [8, 0, -8], [-8, 0, 8], [8, 0, 8], [0, 0, 9]], true)
	if five == null:
		return
	await wait_physics_frames(INTENSITY_FRAMES)
	var high: float = float(d.call(&"get_intensity"))
	assert_gt(high, low, "5 inimigos vivos = musica mais intensa que 1")
	assert_gte((d.call(&"get_active_layers") as PackedStringArray).size(), low_layers)
	assert_almost_eq(float(d.call(&"get_match_time")), float(five.call(&"get_music_time")), frame_s() + 1e-6,
		"o modo passa o tempo da partida para o MusicDirector (follow_match_time)")
