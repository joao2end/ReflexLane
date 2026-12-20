extends "res://tests/_support/contract_test.gd"
## D-105: dois monstros novos no Kiting.
##  Gosmento ("goo"): lanca uma gosma em arco telegrafada (marca no chao no ponto de queda);
##   ao cair vira uma poca; quem fica nela leva lentidao (~40%) e dano por tique enquanto
##   estiver nela e ~1 s depois de sair; a poca dura alguns segundos.
##  Atordoador ("stunner"): projetil mais lento e bem telegrafado; se acertar, a heroina
##   fica atordoada 1 s (nao anda, nao ataca, nao usa habilidades).
## Numeros por elo em dados (nunca mais facil subindo, D-010) e escapaveis com a reacao
## tipica do elo (D-055). Logs (D-021), sons, pools e pre-aquecimento (D-002).
## O escudo do E fica em tests/kit/test_escudo_e.gd; a composicao das fases em
## tests/submodos/test_composicao_d105.gd. Contrato: tests/CONTRATO_monstros_escudo.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const MELEE_SCRIPT: String = "res://src/modes/kiting/kiting_enemy.gd"
const ELO: String = "ouro"
const GOO: String = "goo"
const STUNNER: String = "stunner"
const KIND_ABILITY: String = "ability"
const GOO_FIELDS: PackedStringArray = [
	"goo_attack_range", "goo_windup", "goo_flight_seconds", "goo_attack_cooldown", "goo_puddle_radius",
	"goo_puddle_seconds", "goo_slow", "goo_tick_damage", "goo_tick_interval", "goo_linger_seconds",
]
const STUN_FIELDS: PackedStringArray = [
	"stun_attack_range", "stun_windup", "stun_projectile_speed", "stun_projectile_radius",
	"stun_attack_cooldown", "stun_seconds",
]
## Campos que nunca SOBEM subindo de elo (menos tempo para reagir / mais frequente) e que
## nunca DESCEM (mais area, mais tempo, mais forte).
const GOO_NOT_UP: PackedStringArray = ["goo_flight_seconds", "goo_windup", "goo_attack_cooldown", "goo_tick_interval"]
const GOO_NOT_DOWN: PackedStringArray = ["goo_puddle_radius", "goo_puddle_seconds", "goo_slow", "goo_tick_damage", "goo_linger_seconds"]
const STUN_NOT_UP: PackedStringArray = ["stun_windup", "stun_attack_cooldown"]
const STUN_NOT_DOWN: PackedStringArray = ["stun_projectile_speed", "stun_projectile_radius"]
const MODE_METHODS: PackedStringArray = [
	"get_player", "get_run", "get_enemies", "get_params", "get_projectiles", "fire_goo", "fire_stun",
	"spawn_puddle", "get_goo_throws", "get_puddles",
]
const PLAYER_METHODS: PackedStringArray = [
	"apply_stun", "is_stunned", "get_stun_left", "current_move_speed", "is_slowed", "command_move",
	"command_attack", "cooldown_remaining",
]
## Inimigo passivo longe (a fase nao acaba sozinha).
const FAR_ENEMY: Array = [-10, 0, -10]
const EPS_SPEED: float = 0.02
const SUBMODES_ESCAPE: PackedStringArray = ["misto", "range"]


# --- apoio ----------------------------------------------------------------------

func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _frames(seconds: float) -> int:
	return int(round(seconds * _tps()))


## Exatamente `n` quadros de fisica.
func _step(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _reaction(elo: String) -> float:
	return float(BalanceRunner.TYPICAL_REACTION_MS[elo]) / 1000.0


func _params(elo: String, sub: String = "misto") -> Object:
	var p: Object = KitingSubmodes.params(elo, sub)
	if p == null:
		fail_test("sem parametros para %s/%s" % [elo, sub])
	return p


func _has(p: Object, fields: PackedStringArray) -> bool:
	if p == null:
		return false
	for f: String in fields:
		if not need_prop(p, f):
			return false
	return true


func _f(p: Object, field: String) -> float:
	return num(p, field)


func _melee_range() -> float:
	var s: GDScript = need_script(MELEE_SCRIPT)
	if s == null:
		return NAN
	return float(s.get_script_constant_map().get("ATTACK_RANGE", NAN))


static func _g(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _data(e: Dictionary) -> Dictionary:
	return e.get("data", {}) as Dictionary


func _logs(ev: String) -> Array[Dictionary]:
	return Log.find("combat", ev)


func _sfx(ev: String) -> int:
	return Log.find("sfx", ev).size()


static func _has_visible_geometry(n: Node) -> bool:
	if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
		return true
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		if (g as GeometryInstance3D).is_visible_in_tree():
			return true
	return false


## Modo Kiting com um inimigo passivo longe e a API nova. `extra` sobrescreve.
func _mode(extra: Dictionary = {}, elo: String = ELO) -> Node:
	var cfg: Dictionary = {
		"elo": elo, "player_pos": [0, 0, 0], "enemies": [FAR_ENEMY], "enemies_passive": true, "pickups": false,
	}
	cfg.merge(extra, true)
	var m: Node = spawn_mode(SCENE, cfg)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in MODE_METHODS:
		if not need_method(m, meth):
			return null
	var p: Node = m.call(&"get_player") as Node
	for meth: String in PLAYER_METHODS:
		if not need_method(p, meth):
			return null
	return m


func _survivor(elo: String = ELO) -> Node:
	return await _ready_mode({"submode": "survivor", "enemies": []}, elo)


## _mode + 2 quadros de fisica (o modo pronto).
func _ready_mode(extra: Dictionary = {}, elo: String = ELO) -> Node:
	var m: Node = _mode(extra, elo)
	if m == null:
		return null
	await _step(2)
	return m


func _hero(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _mp(m: Node) -> Object:
	return m.call(&"get_params") as Object


## Acertos que a heroina leva: [{"amount", "kind", "frame"}].
func _record_hits(p: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	p.connect(&"hit_taken", func(amount: float, kind: String) -> void:
		out.append({"amount": amount, "kind": kind, "frame": Engine.get_physics_frames()}))
	return out


static func _of_kind(hits: Array[Dictionary], kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for h: Dictionary in hits:
		if str(h["kind"]) == kind:
			out.append(h)
	return out


func _stun_projectiles(m: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for v: Variant in m.call(&"get_projectiles") as Array:
		var n: Node3D = v as Node3D
		if n != null and "kind" in n and str(n.get("kind")) == "stun":
			out.append(n)
	return out


func _effects(m: Node, prefix: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var root: Node = m.get_node_or_null(^"Effects")
	if root == null:
		return out
	for c: Node in root.get_children():
		var n: Node3D = c as Node3D
		if n != null and str(n.name).begins_with(prefix) and n.is_visible_in_tree() and _has_visible_geometry(n):
			out.append(n)
	return out


func _effects_count(m: Node) -> int:
	var root: Node = m.get_node_or_null(^"Effects")
	return root.get_child_count() if root != null else -1


## Espera ate `cond` (quadro a quadro, no maximo `seconds`). Devolve se aconteceu.
func _until(cond: Callable, seconds: float) -> bool:
	for i: int in _frames(seconds):
		if cond.call():
			return true
		await _step(1)
	return bool(cond.call())


# === dados por elo (D-010, D-029, D-055) ===========================================

func test_dados_do_gosmento_existem_e_ficam_nas_faixas() -> void:
	var melee: float = _melee_range()
	for elo: String in Rules.ELOS:
		var p: Object = _params(elo)
		if not _has(p, GOO_FIELDS):
			return
		for f: String in GOO_FIELDS:
			assert_gt(_f(p, f), 0.0, "%s: %s > 0" % [elo, f])
		assert_between(_f(p, "goo_slow"), 0.30, 0.50, "%s: lentidao ~40%%" % elo)
		assert_between(_f(p, "goo_linger_seconds"), 0.7, 1.3, "%s: ~1 s depois de sair" % elo)
		assert_between(_f(p, "goo_puddle_seconds"), 2.0, 8.0, "%s: a poca dura alguns segundos" % elo)
		assert_between(_f(p, "goo_puddle_radius"), 0.8, 2.5, "%s: raio da poca" % elo)
		assert_between(_f(p, "goo_tick_interval"), 0.2, 1.0, "%s: intervalo dos tiques" % elo)
		assert_gt(_f(p, "goo_attack_range"), melee, "%s: o Gosmento ataca de longe" % elo)
		assert_lte(_f(p, "goo_attack_range"), _f(p, "vision_radius") - 3.0, "%s: lanca de dentro da visao" % elo)


func test_dados_do_atordoador_existem_e_ficam_nas_faixas() -> void:
	var melee: float = _melee_range()
	for elo: String in Rules.ELOS:
		var p: Object = _params(elo)
		if not _has(p, STUN_FIELDS):
			return
		for f: String in STUN_FIELDS:
			assert_gt(_f(p, f), 0.0, "%s: %s > 0" % [elo, f])
		assert_almost_eq(_f(p, "stun_seconds"), 1.0, 0.001, "%s: atordoa 1 s (D-105)" % elo)
		assert_lt(_f(p, "stun_projectile_speed"), _f(p, "ranged_projectile_speed"),
			"%s: projetil atordoante mais lento que o tiro do atirador" % elo)
		assert_gte(_f(p, "stun_windup"), maxf(0.4, _f(p, "ranged_windup")),
			"%s: telegrafia do Atordoador bem visivel (>= 0,4 s e >= a do atirador)" % elo)
		assert_gt(_f(p, "stun_attack_range"), melee, "%s: o Atordoador ataca de longe" % elo)
		assert_lte(_f(p, "stun_attack_range"), _f(p, "vision_radius") - 3.0, "%s: dispara de dentro da visao" % elo)


func _monotone(fields_not_up: PackedStringArray, fields_not_down: PackedStringArray, all: PackedStringArray) -> void:
	var prev: Object = null
	var prev_elo: String = ""
	for elo: String in Rules.ELOS:
		var p: Object = _params(elo)
		if not _has(p, all):
			return
		if prev != null:
			for f: String in fields_not_up:
				assert_lte(_f(p, f), _f(prev, f) + 1e-5, "%s -> %s: %s nao sobe (nunca mais facil)" % [prev_elo, elo, f])
			for f: String in fields_not_down:
				assert_gte(_f(p, f), _f(prev, f) - 1e-5, "%s -> %s: %s nao desce (nunca mais facil)" % [prev_elo, elo, f])
		prev = p
		prev_elo = elo


func test_gosmento_nunca_fica_mais_facil_subindo_de_elo() -> void:
	_monotone(GOO_NOT_UP, GOO_NOT_DOWN, GOO_FIELDS)


func test_atordoador_nunca_fica_mais_facil_subindo_de_elo() -> void:
	_monotone(STUN_NOT_UP, STUN_NOT_DOWN, STUN_FIELDS)


## D-055: vendo a marca, a reacao tipica do elo + sair andando da area cabem no voo.
func test_gosma_escapavel_com_a_reacao_do_elo() -> void:
	for sub: String in SUBMODES_ESCAPE:
		for elo: String in Rules.ELOS:
			var p: Object = _params(elo, sub)
			if not _has(p, GOO_FIELDS):
				return
			var need: float = _reaction(elo) + (_f(p, "goo_puddle_radius") + Player.BODY_RADIUS + 0.1) / _f(p, "player_move_speed")
			assert_gte(_f(p, "goo_flight_seconds"), need,
				"%s/%s: voo da gosma (%.2f s) >= reacao + sair da area (%.2f s)" % [sub, elo, _f(p, "goo_flight_seconds"), need])


## D-055: soltando do alcance maximo, depois da reacao do elo ela ainda sai da linha de lado.
func test_atordoante_escapavel_de_lado_com_a_reacao_do_elo() -> void:
	for sub: String in SUBMODES_ESCAPE:
		for elo: String in Rules.ELOS:
			var p: Object = _params(elo, sub)
			if not _has(p, STUN_FIELDS):
				return
			var flight: float = _f(p, "stun_attack_range") / _f(p, "stun_projectile_speed")
			var side: float = (flight - _reaction(elo)) * _f(p, "player_move_speed")
			var need: float = _f(p, "stun_projectile_radius") + Player.BODY_RADIUS + 0.1
			assert_gte(side, need, "%s/%s: da tempo de sair da linha de lado (%.2f m >= %.2f m)" % [sub, elo, side, need])


# === gosma e poca (API manual) =====================================================

func test_gosma_mostra_a_marca_voa_em_arco_e_cai_no_tempo() -> void:
	var m: Node = await _ready_mode()
	if m == null:
		return
	var mp: Object = _mp(m)
	if not _has(mp, GOO_FIELDS):
		return
	var r: float = _f(mp, "goo_puddle_radius")
	var flight: float = _f(mp, "goo_flight_seconds")
	var from: Vector3 = Vector3(9, 0, 0)
	var to: Vector3 = Vector3(5.5, 0, 0)
	Log.clear_buffer()
	var t: Node3D = m.call(&"fire_goo", from, to) as Node3D
	assert_not_null(t, "fire_goo devolve a gosma")
	# D-167: cada gosma tem raio proprio (x0,7 a x1,4 do raio do elo); marca e poca usam esse raio.
	if t != null and "radius" in t:
		var base_r: float = r
		r = float(t.get("radius"))
		assert_between(r, base_r * 0.7 - 0.001, base_r * 1.4 + 0.001, "D-167: raio da gosma dentro da faixa do elo")
	var throws: Array = m.call(&"get_goo_throws") as Array
	assert_eq(throws.size(), 1, "a gosma entra em get_goo_throws() no mesmo quadro")
	if t == null or not need_method(t, "get_mark") or not need_method(t, "get_landing_point") or not need_method(t, "get_time_left"):
		return
	var mark: Node3D = t.call(&"get_mark") as Node3D
	assert_true(mark != null and mark.is_visible_in_tree() and _has_visible_geometry(mark), "marca de queda visivel na soltura")
	if mark != null:
		assert_lt(_g(mark.global_position, to), 0.15, "a marca fica no ponto de queda")
		var width: float = 0.0
		var geos: Array = mark.find_children("*", "GeometryInstance3D", true, false)
		geos.append(mark)
		for g: Variant in geos:
			var gi: GeometryInstance3D = g as GeometryInstance3D
			if gi != null and gi.is_visible_in_tree():
				var sz: Vector3 = gi.get_aabb().size * gi.global_basis.get_scale()
				width = maxf(width, maxf(sz.x, sz.z))
		assert_between(width, 1.6 * r, 2.6 * r, "a marca mostra a area da poca (largura %.2f, raio %.2f)" % [width, r])
	assert_lt(_g(t.call(&"get_landing_point") as Vector3, to), 0.05, "get_landing_point() = to")
	assert_almost_eq(float(t.call(&"get_time_left")), flight, 2.0 / _tps(), "get_time_left() = goo_flight_seconds")
	var thrown: Array[Dictionary] = _logs("goo_thrown")
	assert_eq(thrown.size(), 1, "log combat/goo_thrown")
	if thrown.size() == 1:
		var d: Dictionary = _data(thrown[0])
		var at: Array = d.get("to", []) as Array
		assert_true(at.size() == 2 and absf(float(at[0]) - to.x) < 0.05 and absf(float(at[1]) - to.z) < 0.05, "goo_thrown leva to [x, z]")
	assert_eq(_sfx("goo_throw"), 1, "som goo_throw na soltura")
	var total: int = _frames(flight)
	await _step(total / 2)
	# D-117: altura sobre o chao no ponto (o chao tem relevo), nao y absoluto.
	var above: float = t.global_position.y - float(m.call(&"get_ground_height", t.global_position.x, t.global_position.z))
	assert_gte(above, 0.5, "no meio do voo a gosma esta no alto (arco), %.2f m acima do chao" % above)
	assert_lt(_g(t.global_position, (from + to) * 0.5), 1.0, "no meio do voo a gosma esta perto do ponto medio")
	assert_true(t.is_visible_in_tree() and _has_visible_geometry(t), "a gosma e visivel no voo")
	await _step(total - total / 2 - 2)
	assert_eq((m.call(&"get_puddles") as Array).size(), 0, "nao cai antes do tempo (2 quadros antes)")
	await _step(4)
	var puddles: Array = m.call(&"get_puddles") as Array
	assert_eq(puddles.size(), 1, "cai em goo_flight_seconds (+-2 quadros) e vira uma poca")
	assert_eq((m.call(&"get_goo_throws") as Array).size(), 0, "a gosma sai de get_goo_throws() ao cair")
	if mark != null:
		assert_false(mark.is_visible_in_tree(), "a marca some quando a gosma cai")
	if puddles.size() == 1:
		var pd: Node3D = puddles[0] as Node3D
		assert_lt(_g(pd.global_position, to), 0.15, "a poca nasce no ponto de queda")
		assert_almost_eq(num(pd, "radius"), r, 0.001, "poca com raio goo_puddle_radius")
		assert_true(pd.is_visible_in_tree() and _has_visible_geometry(pd), "poca visivel")
	assert_eq(_logs("goo_landed").size(), 1, "log combat/goo_landed")
	assert_eq(_sfx("goo_splat"), 1, "som goo_splat na queda")
	assert_false(bool(_hero(m).call(&"is_slowed")), "longe da poca ela nao fica lenta")


func test_poca_dura_goo_puddle_seconds_e_some() -> void:
	var m: Node = await _ready_mode()
	if m == null:
		return
	var mp: Object = _mp(m)
	if not _has(mp, GOO_FIELDS):
		return
	var secs: float = _f(mp, "goo_puddle_seconds")
	Log.clear_buffer()
	var pd: Node3D = m.call(&"spawn_puddle", Vector3(6, 0, 0)) as Node3D
	if pd == null or not need_method(pd, "get_time_left"):
		fail_test("spawn_puddle devolve a poca")
		return
	assert_almost_eq(float(pd.call(&"get_time_left")), secs, 2.0 / _tps(), "dura goo_puddle_seconds")
	await _step(_frames(secs) - 3)
	assert_eq((m.call(&"get_puddles") as Array).size(), 1, "ainda existe 3 quadros antes do fim")
	await _step(5)
	assert_eq((m.call(&"get_puddles") as Array).size(), 0, "some em goo_puddle_seconds (+-2 quadros)")
	assert_eq(_logs("puddle_end").size(), 1, "log combat/puddle_end")


## Misto: o 1o tique e um acerto (D-025) e reinicia a fase (D-023); o reinicio limpa a poca.
func test_misto_pisar_na_poca_deixa_lenta_e_o_primeiro_tique_reinicia_a_fase() -> void:
	var m: Node = await _ready_mode()
	if m == null:
		return
	var mp: Object = _mp(m)
	if not _has(mp, GOO_FIELDS):
		return
	var p: Node3D = _hero(m)
	var run: Object = m.call(&"get_run") as Object
	var base: float = float(p.call(&"current_move_speed"))
	var hits: Array[Dictionary] = _record_hits(p)
	Log.clear_buffer()
	var f0: int = Engine.get_physics_frames()
	m.call(&"spawn_puddle", p.global_position, 10.0)
	await _step(2)
	assert_true(bool(p.call(&"is_slowed")), "em cima da poca: lenta em ate 2 quadros")
	assert_almost_eq(float(p.call(&"current_move_speed")), base * (1.0 - _f(mp, "goo_slow")), EPS_SPEED,
		"velocidade x (1 - goo_slow)")
	var ok: bool = await _until(func() -> bool: return not hits.is_empty(), _f(mp, "goo_tick_interval") + 0.5)
	assert_true(ok, "o 1o tique acontece")
	if not ok:
		return
	var h: Dictionary = hits[0]
	assert_eq(str(h["kind"]), KIND_ABILITY, "tique = acerto 'ability' (D-025)")
	assert_almost_eq(float(h["amount"]), _f(mp, "goo_tick_damage"), 0.001, "tique de goo_tick_damage")
	assert_between(int(h["frame"]) - f0, _frames(_f(mp, "goo_tick_interval")) - 2, _frames(_f(mp, "goo_tick_interval")) + 3,
		"1o tique goo_tick_interval depois de tocar")
	assert_gte(_logs("goo_tick").size(), 1, "log combat/goo_tick")
	await _step(2)
	assert_eq(int(run.get("phase_restarts")), 1, "Misto: o tique reinicia a fase (D-023)")
	assert_eq((m.call(&"get_puddles") as Array).size(), 0, "o reinicio tira as pocas (D-037)")
	assert_false(bool(p.call(&"is_slowed")), "o reinicio tira a lentidao (D-037)")


## Survivor (tiques so tiram vida): tiques regulares; ao sair, lentidao e tiques duram
## goo_linger_seconds e acabam, mesmo com a poca ainda la.
func test_survivor_tiques_regulares_e_efeito_dura_um_pouco_depois_de_sair() -> void:
	var m: Node = await _survivor()
	if m == null:
		return
	var mp: Object = _mp(m)
	if not _has(mp, GOO_FIELDS):
		return
	var p: Node3D = _hero(m)
	var interval: float = _f(mp, "goo_tick_interval")
	var linger: float = _f(mp, "goo_linger_seconds")
	var r: float = _f(mp, "goo_puddle_radius")
	var base: float = float(p.call(&"current_move_speed"))
	var hits: Array[Dictionary] = _record_hits(p)
	var hp0: float = num(p, "hp")
	var f0: int = Engine.get_physics_frames()
	var pd: Node3D = m.call(&"spawn_puddle", p.global_position, 30.0) as Node3D
	# D-167: cada poca tem raio proprio (x0,7 a x1,4 do raio do elo); a saida se mede pelo raio da poca criada.
	var center: Vector3 = p.global_position
	if pd != null and "radius" in pd:
		r = float(pd.get("radius"))
		center = pd.global_position
	await _step(_frames(3.0 * interval) + 3)
	var ticks: Array[Dictionary] = _of_kind(hits, KIND_ABILITY)
	assert_eq(ticks.size(), 3, "3 tiques em 3 intervalos parada na poca")
	for i: int in ticks.size():
		assert_between(int(ticks[i]["frame"]) - f0, _frames((i + 1) * interval) - 2, _frames((i + 1) * interval) + 3,
			"tique %d no tempo" % (i + 1))
	assert_almost_eq(num(p, "hp"), hp0 - 3.0 * _f(mp, "goo_tick_damage"), 0.01, "Survivor: cada tique tira goo_tick_damage")
	assert_eq(int((m.call(&"get_run") as Object).get("phase_restarts")), 0, "Survivor nao reinicia")
	# Sai da poca andando (lenta enquanto dentro).
	var out: Vector3 = center + Vector3(r + Player.BODY_RADIUS + 3.0, 0, 0)
	p.call(&"command_move", out)
	await _step(1)
	var a: Vector3 = p.global_position
	await _step(6)
	var moved: float = _g(p.global_position, a) * _tps() / 6.0
	assert_almost_eq(moved, base * (1.0 - _f(mp, "goo_slow")), base * 0.1, "dentro da poca ela anda mais devagar de verdade")
	var ok: bool = await _until(func() -> bool: return _g(p.global_position, center) > r + Player.BODY_RADIUS, 3.0)
	assert_true(ok, "saiu da poca")
	var f_exit: int = Engine.get_physics_frames()
	var n_exit: int = _of_kind(hits, KIND_ABILITY).size()
	await _step(_frames(linger) - 3)
	assert_true(bool(p.call(&"is_slowed")), "continua lenta ate goo_linger_seconds depois de sair")
	await _step(6)
	assert_false(bool(p.call(&"is_slowed")), "a lentidao acaba goo_linger_seconds depois de sair")
	var n_end: int = _of_kind(hits, KIND_ABILITY).size()
	assert_lte(n_end - n_exit, int(ceil(linger / interval)) + 1, "depois de sair, so os tiques do resto (~1 s)")
	await _step(_frames(2.0 * interval) + 3)
	assert_eq(_of_kind(hits, KIND_ABILITY).size(), n_end, "acabou o efeito: sem tiques, mesmo com a poca ainda la")
	assert_eq((m.call(&"get_puddles") as Array).size(), 1, "a poca continua la (30 s)")
	for h: Dictionary in _of_kind(hits, KIND_ABILITY):
		assert_lte(int(h["frame"]) - f_exit, _frames(linger) + 3, "nenhum tique depois de goo_linger_seconds fora da poca")


## Lentidao multiplica com o W e nao acumula entre pocas sobrepostas.
func test_lentidao_multiplica_com_o_w_e_nao_acumula_entre_pocas() -> void:
	var m: Node = await _ready_mode()
	if m == null:
		return
	var mp: Object = _mp(m)
	if not _has(mp, GOO_FIELDS) or not need_method(_hero(m), "cast_w"):
		return
	var p: Node3D = _hero(m)
	p.call(&"cast_w")
	await _step(1)
	var with_w: float = float(p.call(&"current_move_speed"))
	m.call(&"spawn_puddle", p.global_position, 10.0)
	m.call(&"spawn_puddle", p.global_position + Vector3(0.3, 0, 0), 10.0)
	await _step(2)
	assert_almost_eq(float(p.call(&"current_move_speed")), with_w * (1.0 - _f(mp, "goo_slow")), EPS_SPEED,
		"(velocidade com W) x (1 - goo_slow): multiplica e nao acumula entre as duas pocas")


func test_duas_pocas_sobrepostas_nao_dobram_os_tiques() -> void:
	var m: Node = await _survivor()
	if m == null:
		return
	var mp: Object = _mp(m)
	if not _has(mp, GOO_FIELDS):
		return
	var p: Node3D = _hero(m)
	var hits: Array[Dictionary] = _record_hits(p)
	m.call(&"spawn_puddle", p.global_position, 30.0)
	m.call(&"spawn_puddle", p.global_position, 30.0)
	await _step(_frames(2.0 * _f(mp, "goo_tick_interval")) + 3)
	assert_eq(_of_kind(hits, KIND_ABILITY).size(), 2, "um so relogio de tiques com duas pocas (2 tiques em 2 intervalos)")


## Escape de verdade (D-055): reagindo no tempo tipico do elo depois da soltura, ela sai da area.
func test_reagindo_no_tempo_do_elo_escapa_da_gosma() -> void:
	for elo: String in ["ferro", "desafiante"]:
		var m: Node = await _ready_mode({}, elo)
		if m == null:
			return
		var mp: Object = _mp(m)
		if not _has(mp, GOO_FIELDS):
			return
		var p: Node3D = _hero(m)
		var hits: Array[Dictionary] = _record_hits(p)
		var r: float = _f(mp, "goo_puddle_radius")
		m.call(&"fire_goo", Vector3(_f(mp, "goo_attack_range"), 0, 0), p.global_position)
		await _step(_frames(_reaction(elo)))
		p.call(&"command_move", p.global_position + Vector3(0, 0, -(r + Player.BODY_RADIUS + 2.0)))
		await _step(_frames(_f(mp, "goo_flight_seconds") - _reaction(elo)) + 3)
		assert_eq((m.call(&"get_puddles") as Array).size(), 1, "%s: a gosma caiu (poca)" % elo)
		await _step(_frames(_f(mp, "goo_tick_interval")) + 10)
		assert_eq(_of_kind(hits, KIND_ABILITY).size(), 0, "%s: reagiu no tempo do elo e nao levou tique" % elo)
		assert_false(bool(p.call(&"is_slowed")), "%s: nao ficou lenta" % elo)
		assert_eq(int((m.call(&"get_run") as Object).get("phase_restarts")), 0, "%s: a fase nao reiniciou" % elo)
		m.queue_free()
		await _step(1)


# === projetil atordoante e atordoamento ============================================

func test_projetil_atordoante_parado_atordoa_1s_e_nao_conta_acerto() -> void:
	var m: Node = await _ready_mode()
	if m == null:
		return
	var mp: Object = _mp(m)
	if not _has(mp, STUN_FIELDS):
		return
	var p: Node3D = _hero(m)
	var run: Object = m.call(&"get_run") as Object
	var hits: Array[Dictionary] = _record_hits(p)
	var stunned_sig: Array[float] = []
	if p.has_signal(&"stunned"):
		p.connect(&"stunned", func(s: float) -> void: stunned_sig.append(s))
	else:
		fail_test("contrato: Player precisa do sinal stunned(seconds)")
	# D-117: disparo do chao no ponto (o chao tem relevo), nao de y = 0.
	var sx: float = _f(mp, "stun_attack_range")
	var from: Vector3 = Vector3(sx, float(m.call(&"get_ground_height", sx, 0.0)), 0)
	Log.clear_buffer()
	m.call(&"fire_stun", from, p.global_position)
	var shots: Array[Node3D] = _stun_projectiles(m)
	assert_eq(shots.size(), 1, "o projetil atordoante entra em get_projectiles() com kind 'stun'")
	if shots.is_empty():
		return
	var pr: Node3D = shots[0]
	assert_true(pr.is_visible_in_tree() and _has_visible_geometry(pr), "projetil atordoante visivel")
	assert_eq(_logs("stun_fired").size(), 1, "log combat/stun_fired")
	assert_eq(_sfx("stun_shot"), 1, "som stun_shot")
	var start: Vector3 = pr.global_position
	await _step(10)
	if is_instance_valid(pr) and pr.is_inside_tree():
		# D-117: direcao e distancia no plano (o voo segue o chao; a altura nao entra na conta).
		var flat_dir: Vector3 = Vector3(p.global_position.x - from.x, 0.0, p.global_position.z - from.z).normalized()
		var expect: Vector3 = from + flat_dir * _f(mp, "stun_projectile_speed") * 10.0 / _tps()
		assert_lt(_g(pr.global_position, expect), 0.2, "voa reto a stun_projectile_speed")
		assert_lt(_g(start, from), 0.6, "sai do ponto de disparo")
	var ok: bool = await _until(func() -> bool: return bool(p.call(&"is_stunned")), 3.0)
	assert_true(ok, "parada, o projetil acerta e atordoa")
	if not ok:
		return
	var f_stun: int = Engine.get_physics_frames()
	assert_eq(_stun_projectiles(m).size(), 0, "o projetil some ao acertar")
	assert_eq(hits.size(), 0, "atordoar nao e dano: sem hit_taken")
	assert_eq(int(run.get("hits_taken")), 0, "nao conta acerto")
	assert_eq(int(run.get("phase_restarts")), 0, "nao reinicia a fase")
	assert_eq(_logs("stun_hit").size(), 1, "log combat/stun_hit")
	var ps: Array[Dictionary] = _logs("player_stunned")
	assert_eq(ps.size(), 1, "log combat/player_stunned")
	if ps.size() == 1:
		assert_almost_eq(float(_data(ps[0]).get("seconds", -1.0)), 1.0, 0.001, "player_stunned seconds = 1")
	assert_eq(_sfx("player_stunned"), 1, "som player_stunned")
	assert_eq(stunned_sig.size(), 1, "sinal stunned uma vez")
	assert_almost_eq(float(p.call(&"get_stun_left")), 1.0, 2.0 / _tps(), "get_stun_left ~ 1 s")
	assert_eq(_effects(m, "StunFx").size(), 1, "visual Effects/StunFx* durante o atordoamento")
	var gone: bool = await _until(func() -> bool: return not bool(p.call(&"is_stunned")), 2.0)
	assert_true(gone, "o atordoamento acaba")
	assert_between(Engine.get_physics_frames() - f_stun, _frames(1.0) - 2, _frames(1.0) + 2, "dura 1 s (+-2 quadros)")
	await _step(1)
	assert_eq(_effects(m, "StunFx").size(), 0, "o visual some quando acaba")


func test_atordoada_nao_anda_nao_ataca_nao_usa_habilidade_e_ordem_retoma_depois() -> void:
	var m: Node = await _ready_mode({"enemies": [[3, 0, 0]]})
	if m == null:
		return
	var p: Node3D = _hero(m)
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	var dmg: Array[float] = []
	e.connect(&"damaged", func(a: float, by_player: bool) -> void:
		if by_player:
			dmg.append(a))
	var fx_before: int = _effects_count(m)
	p.call(&"apply_stun", 1.0)
	await _step(1)
	assert_true(bool(p.call(&"is_stunned")), "apply_stun atordoa")
	assert_eq(_effects_count(m), fx_before, "o visual do atordoamento vem do pool (Effects nao ganha nos)")
	var at: Vector3 = p.global_position
	p.call(&"command_attack", e)
	await _step(15)
	assert_eq(dmg.size(), 0, "atordoada nao ataca")
	Log.clear_buffer()
	for c: Array in [["cast_q", [Vector3(0, 0, 3)]], ["cast_w", []], ["cast_e", []], ["cast_r", []],
			["cast_flash", [Vector3(0, 0, 3)]], ["cast_heal", []]]:
		if p.has_method(StringName(c[0])):
			p.callv(StringName(c[0]), c[1] as Array)
	await _step(1)
	for slot: String in ["q", "w", "e", "r", "d", "f"]:
		assert_eq(float(p.call(&"cooldown_remaining", slot)), 0.0, "atordoada: %s nao sai (sem recarga)" % slot.to_upper())
	assert_eq(Log.find("combat", "ability").size(), 0, "atordoada: nenhuma habilidade sai")
	var goal: Vector3 = Vector3(0, 0, 4)
	p.call(&"command_move", goal)
	await _step(20)
	assert_lt(_g(p.global_position, at), 0.01, "atordoada nao anda (nem com ordem nova)")
	await _until(func() -> bool: return not bool(p.call(&"is_stunned")), 1.5)
	var d0: float = _g(p.global_position, goal)
	await _step(10)
	assert_lt(_g(p.global_position, goal), d0 - 0.3, "acabou o atordoamento: cumpre a ultima ordem (andar ate o ponto)")
	assert_eq(Log.find("combat", "ability").size(), 0, "as habilidades pedidas atordoada foram descartadas (nao saem depois)")
	assert_eq(float(p.call(&"cooldown_remaining", "q")), 0.0, "Q nao saiu depois")


func test_ordem_de_ataque_retoma_depois_do_atordoamento() -> void:
	var m: Node = await _ready_mode({"enemies": [[3, 0, 0]]})
	if m == null:
		return
	var p: Node3D = _hero(m)
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	var dmg: Array[float] = []
	e.connect(&"damaged", func(a: float, by_player: bool) -> void:
		if by_player:
			dmg.append(a))
	p.call(&"apply_stun", 1.0)
	p.call(&"command_attack", e)
	await _step(_frames(0.9))
	assert_eq(dmg.size(), 0, "sem dano durante o atordoamento")
	await _until(func() -> bool: return not dmg.is_empty(), 2.5)
	assert_gt(dmg.size(), 0, "depois do atordoamento o ataque pedido sai")


func test_reagindo_no_tempo_do_elo_desvia_do_atordoante_de_lado() -> void:
	for elo: String in ["ferro", "desafiante"]:
		var m: Node = await _ready_mode({}, elo)
		if m == null:
			return
		var mp: Object = _mp(m)
		if not _has(mp, STUN_FIELDS):
			return
		var p: Node3D = _hero(m)
		Log.clear_buffer()
		var range_m: float = _f(mp, "stun_attack_range")
		m.call(&"fire_stun", Vector3(range_m, 0, 0), p.global_position)
		await _step(_frames(_reaction(elo)))
		p.call(&"command_move", p.global_position + Vector3(0, 0, 4.0))
		var flight: float = 1.5 * range_m / _f(mp, "stun_projectile_speed")
		await _step(_frames(flight) + 10)
		assert_false(bool(p.call(&"is_stunned")), "%s: desviou de lado reagindo no tempo do elo" % elo)
		assert_eq(_logs("stun_hit").size(), 0, "%s: sem stun_hit" % elo)
		assert_eq(_logs("stun_missed").size(), 1, "%s: log combat/stun_missed" % elo)
		assert_eq(_stun_projectiles(m).size(), 0, "%s: o projetil some depois do alcance" % elo)
		m.queue_free()
		await _step(1)


# === IA dos monstros ===============================================================

func _first_of_type(m: Node, type: String) -> Node3D:
	for e: Variant in m.call(&"get_enemies") as Array:
		var n: Node3D = e as Node3D
		if n != null and str(n.get("enemy_type")) == type:
			return n
	fail_test("contrato: nenhum inimigo com enemy_type == '%s'" % type)
	return null


func test_setup_aceita_os_novos_tipos_e_o_reinicio_recria() -> void:
	var m: Node = await _ready_mode({"enemies": [{"pos": [8, 0, 0], "type": GOO}, {"pos": [-8, 0, 0], "type": STUNNER}, [0, 0, 8]]})
	if m == null:
		return
	var types: Array = []
	for e: Variant in m.call(&"get_enemies") as Array:
		types.append(str((e as Object).get("enemy_type")))
	assert_eq(types, [GOO, STUNNER, "melee"], "setup cria os tipos na ordem")
	for e: Variant in m.call(&"get_enemies") as Array:
		assert_true(e is KitingEnemy, "todo inimigo estende KitingEnemy")
		var tel: Node = (e as Node).get_node_or_null(^"Telegraph")
		if str((e as Object).get("enemy_type")) != "melee":
			# D-131: sem linha de trajeto; o filho Telegraph some ou nunca fica visivel.
			if tel != null:
				assert_false((tel as Node3D).visible, "Telegraph escondido fora da telegrafia")
	(m.call(&"get_run") as Object).call(&"on_player_hit", "auto")
	await _step(3)
	var again: Array = []
	for e: Variant in m.call(&"get_enemies") as Array:
		again.append(str((e as Object).get("enemy_type")))
	assert_eq(again, [GOO, STUNNER, "melee"], "o reinicio recria os mesmos tipos (D-037)")


func test_gosmento_anda_ate_o_alcance_telegrafa_e_lanca_onde_ela_esta() -> void:
	var p0: Object = _params("bronze")
	if not _has(p0, GOO_FIELDS):
		return
	var gr: float = _f(p0, "goo_attack_range")
	var m: Node = await _ready_mode({"enemies": [{"pos": [gr + 3.0, 0, 0], "type": GOO}], "enemies_passive": false}, "bronze")
	if m == null:
		return
	var p: Node3D = _hero(m)
	p.call(&"grant_invulnerability", 1.0e6)
	var g: Node3D = _first_of_type(m, GOO)
	if g == null or not need_method(g, "is_winding_up"):
		return
	Log.clear_buffer()
	var ok: bool = await _until(func() -> bool: return bool(g.call(&"is_winding_up")), 8.0)
	assert_true(ok, "o Gosmento comeca a telegrafar")
	if not ok:
		return
	var f0: int = Engine.get_physics_frames()
	var dist: float = _g(g.global_position, p.global_position)
	assert_between(dist, 0.75 * gr, gr + 0.1, "telegrafa no proprio alcance (%.2f m)" % dist)
	var tel: Node3D = g.get_node_or_null(^"Telegraph") as Node3D
	assert_true(tel == null or not tel.is_visible_in_tree(), "D-131: sem linha de trajeto na telegrafia")
	var thrown: bool = await _until(func() -> bool: return not _logs("goo_thrown").is_empty(), 3.0)
	assert_true(thrown, "depois da telegrafia, lanca a gosma")
	if not thrown:
		return
	assert_between(Engine.get_physics_frames() - f0, _frames(_f(p0, "goo_windup")) - 2, _frames(_f(p0, "goo_windup")) + 3,
		"telegrafia de goo_windup")
	var throws: Array = m.call(&"get_goo_throws") as Array
	assert_eq(throws.size(), 1, "uma gosma em voo")
	if throws.size() == 1:
		assert_lt(_g((throws[0] as Object).call(&"get_landing_point") as Vector3, p.global_position), 0.25,
			"mira onde ela estava na soltura")
	assert_true(tel == null or not tel.is_visible_in_tree(), "D-131: sem linha de trajeto ao lancar")


func test_atordoador_anda_ate_o_alcance_telegrafa_e_dispara_o_projetil_lento() -> void:
	var p0: Object = _params("bronze")
	if not _has(p0, STUN_FIELDS):
		return
	var sr: float = _f(p0, "stun_attack_range")
	var m: Node = await _ready_mode({"enemies": [{"pos": [sr + 3.0, 0, 0], "type": STUNNER}], "enemies_passive": false}, "bronze")
	if m == null:
		return
	var p: Node3D = _hero(m)
	var s: Node3D = _first_of_type(m, STUNNER)
	if s == null or not need_method(s, "is_winding_up"):
		return
	Log.clear_buffer()
	var ok: bool = await _until(func() -> bool: return bool(s.call(&"is_winding_up")), 8.0)
	assert_true(ok, "o Atordoador comeca a telegrafar")
	if not ok:
		return
	var f0: int = Engine.get_physics_frames()
	assert_between(_g(s.global_position, p.global_position), 0.75 * sr, sr + 0.1, "telegrafa no proprio alcance")
	var tel: Node3D = s.get_node_or_null(^"Telegraph") as Node3D
	assert_true(tel == null or not tel.is_visible_in_tree(), "D-131: sem linha de trajeto na telegrafia")
	var fired: bool = await _until(func() -> bool: return not _logs("stun_fired").is_empty(), 3.0)
	assert_true(fired, "depois da telegrafia, dispara")
	if not fired:
		return
	assert_between(Engine.get_physics_frames() - f0, _frames(_f(p0, "stun_windup")) - 2, _frames(_f(p0, "stun_windup")) + 3,
		"telegrafia de stun_windup")
	assert_eq(_stun_projectiles(m).size(), 1, "projetil atordoante em voo (kind 'stun')")
	var hit: bool = await _until(func() -> bool: return bool(p.call(&"is_stunned")), 3.0)
	assert_true(hit, "parada, o disparo do Atordoador atordoa")


func test_novos_monstros_passivos_nao_atacam() -> void:
	var m: Node = await _ready_mode({"enemies": [{"pos": [6, 0, 0], "type": GOO}, {"pos": [-6, 0, 0], "type": STUNNER}]})
	if m == null:
		return
	Log.clear_buffer()
	await _step(_frames(3.0))
	assert_eq(_logs("goo_thrown").size(), 0, "Gosmento passivo nao lanca")
	assert_eq(_logs("stun_fired").size(), 0, "Atordoador passivo nao dispara")
	for e: Variant in m.call(&"get_enemies") as Array:
		assert_false(bool((e as Object).call(&"is_winding_up")), "passivo nao telegrafa")


## Assinatura visual: malhas do modelo + cor do material_overlay. Os 4 tipos diferentes.
func _signature(e: Node) -> String:
	var meshes: PackedStringArray = PackedStringArray()
	var tint: String = ""
	for g: Node in e.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = g as MeshInstance3D
		if str(mi.name) == "Telegraph" or mi.get_parent().name == "Telegraph":
			continue
		# So malhas de arquivo (modelo): malhas criadas por instancia (barra de vida) nao contam.
		if mi.mesh != null and mi.mesh.resource_path != "" and not meshes.has(mi.mesh.resource_path):
			meshes.append(mi.mesh.resource_path)
		var ov: BaseMaterial3D = mi.material_overlay as BaseMaterial3D
		if ov != null and tint == "":
			tint = ov.albedo_color.to_html()
	meshes.sort()
	return "%s|%s" % [tint, ",".join(meshes)]


func test_os_quatro_tipos_tem_visual_distinto() -> void:
	var m: Node = await _ready_mode({"enemies": [[6, 0, 0], {"pos": [-6, 0, 0], "type": "ranged"},
		{"pos": [0, 0, 6], "type": GOO}, {"pos": [0, 0, -6], "type": STUNNER}]})
	if m == null:
		return
	var sigs: Dictionary = {}
	for e: Variant in m.call(&"get_enemies") as Array:
		sigs[str((e as Object).get("enemy_type"))] = _signature(e as Node)
	assert_eq(sigs.size(), 4, "4 tipos no setup")
	var keys: Array = sigs.keys()
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			assert_ne(sigs[keys[i]], sigs[keys[j]], "visual de %s diferente de %s" % [keys[i], keys[j]])


# === reinicio, pausa ===============================================================

func test_reinicio_de_fase_limpa_gosmas_pocas_atordoantes_e_efeitos() -> void:
	var m: Node = await _ready_mode()
	if m == null:
		return
	var p: Node3D = _hero(m)
	m.call(&"fire_goo", Vector3(9, 0, 0), Vector3(6, 0, 6))
	m.call(&"spawn_puddle", Vector3(6, 0, -6), 20.0)
	m.call(&"spawn_puddle", p.global_position, 20.0)
	m.call(&"fire_stun", Vector3(-9, 0, 0), Vector3(-9, 0, 9))
	p.call(&"apply_stun", 1.0)
	await _step(2)
	assert_true(bool(p.call(&"is_slowed")), "pre-condicao: lenta")
	(m.call(&"get_run") as Object).call(&"on_player_hit", "auto")
	await _step(2)
	assert_eq((m.call(&"get_goo_throws") as Array).size(), 0, "reinicio tira as gosmas em voo")
	assert_eq((m.call(&"get_puddles") as Array).size(), 0, "reinicio tira as pocas")
	assert_eq(_stun_projectiles(m).size(), 0, "reinicio tira os atordoantes")
	assert_false(bool(p.call(&"is_stunned")), "reinicio tira o atordoamento")
	assert_false(bool(p.call(&"is_slowed")), "reinicio tira a lentidao")


func test_pausa_congela_gosma_poca_e_atordoamento() -> void:
	var m: Node = await _ready_mode()
	if m == null or not need_method(m, "pause") or not need_method(m, "resume"):
		return
	var p: Node3D = _hero(m)
	var t: Node3D = m.call(&"fire_goo", Vector3(9, 0, 0), Vector3(6, 0, 6)) as Node3D
	var pd: Node3D = m.call(&"spawn_puddle", Vector3(6, 0, -6), 5.0) as Node3D
	p.call(&"apply_stun", 1.0)
	await _step(2)
	if t == null or pd == null:
		fail_test("fire_goo/spawn_puddle devolvem os nos")
		return
	m.call(&"pause")
	await _step(1)
	var tl: float = float(t.call(&"get_time_left"))
	var pl: float = float(pd.call(&"get_time_left"))
	var sl: float = float(p.call(&"get_stun_left"))
	await _step(30)
	assert_almost_eq(float(t.call(&"get_time_left")), tl, 0.0001, "pausado: a gosma nao anda")
	assert_almost_eq(float(pd.call(&"get_time_left")), pl, 0.0001, "pausado: a poca nao gasta")
	assert_almost_eq(float(p.call(&"get_stun_left")), sl, 0.0001, "pausado: o atordoamento nao gasta")
	m.call(&"resume")
	await _step(5)
	assert_lt(float(t.call(&"get_time_left")), tl, "continuou: a gosma voltou a andar")


# === pools (D-002) =================================================================

func test_gosmas_pocas_e_atordoantes_em_pool() -> void:
	var m: Node = await _ready_mode()
	if m == null:
		return
	var mp: Object = _mp(m)
	if not _has(mp, GOO_FIELDS) or not _has(mp, STUN_FIELDS):
		return
	# Pocas curtas, uma depois da outra: o pool devolve os mesmos nos.
	var short_ids: Dictionary = {}
	for i: int in 5:
		var pd: Node3D = m.call(&"spawn_puddle", Vector3(-6, 0, 6), 0.1) as Node3D
		if pd != null:
			short_ids[pd.get_instance_id()] = true
		await _step(_frames(0.1) + 3)
	assert_eq((m.call(&"get_puddles") as Array).size(), 0, "as pocas curtas acabaram")
	assert_lte(short_ids.size(), 2, "5 pocas seguidas reusam os nos (%d distintas)" % short_ids.size())
	var throw_ids: Dictionary = {}
	for i: int in 4:
		var t: Node3D = m.call(&"fire_goo", Vector3(9, 0, 0), Vector3(6, 0, 6)) as Node3D
		if t != null:
			throw_ids[t.get_instance_id()] = true
		await _step(_frames(_f(mp, "goo_flight_seconds")) + 3)
	assert_lte(throw_ids.size(), 2, "4 gosmas seguidas reusam os nos (%d distintos)" % throw_ids.size())
	var stun_ids: Dictionary = {}
	for i: int in 4:
		m.call(&"fire_stun", Vector3(-9, 0, 0), Vector3(-9, 0, 9))
		for s: Node3D in _stun_projectiles(m):
			stun_ids[s.get_instance_id()] = true
		await _until(func() -> bool: return _stun_projectiles(m).is_empty(), 4.0)
	assert_lte(stun_ids.size(), 2, "4 atordoantes seguidos reusam os nos (%d distintos)" % stun_ids.size())


## Materiais dos visuais novos: pre-aquecidos (get_prewarm_list do modo, Player.get_prewarmed_materials)
## ou ja visiveis no primeiro quadro (D-002, CONTRATO_preaquecimento.md).
func test_visuais_novos_pre_aquecidos() -> void:
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return
	var m: Node = packed.instantiate()
	m.set("auto_navigate", false)
	var p0: Object = _params("bronze")
	if not _has(p0, GOO_FIELDS) or not _has(p0, STUN_FIELDS):
		m.free()
		return
	m.call(&"scenario_setup", {"elo": "bronze", "player_pos": [0, 0, 0], "pickups": false, "enemies": [
		{"pos": [_f(p0, "goo_attack_range") + 1.0, 0, 0], "type": GOO},
		{"pos": [-_f(p0, "stun_attack_range") - 1.0, 0, 0], "type": STUNNER}]})
	add_child_autofree(m)
	for meth: String in MODE_METHODS:
		if not need_method(m, meth):
			return
	var known: Dictionary = {}
	for n: Node in m.find_children("*", "GeometryInstance3D", true, false):
		if (n as GeometryInstance3D).is_visible_in_tree():
			_mats_of(n as GeometryInstance3D, known)
	if m.has_method(&"get_prewarm_list"):
		for item: Variant in m.call(&"get_prewarm_list") as Array:
			if item is Material:
				known[item] = true
	var hero: Node = m.call(&"get_player") as Node
	if hero.has_method(&"get_prewarmed_materials"):
		for mat: Variant in hero.call(&"get_prewarmed_materials") as Array:
			if mat is Material:
				known[mat] = true
	var seen: Dictionary = {}
	(hero as Node3D).call(&"grant_invulnerability", 1.0e6)
	m.call(&"fire_goo", Vector3(4, 0, 4), Vector3(2, 0, 2))
	m.call(&"spawn_puddle", Vector3(3, 0, -3), 3.0)
	if hero.has_method(&"cast_e"):
		hero.call(&"cast_e")
	for i: int in _frames(4.0):
		await _step(1)
		if not is_instance_valid(m):
			return
		if i == 30:
			hero.call(&"apply_stun", 1.0)
		var roots: Array = []
		roots.append_array(m.call(&"get_goo_throws") as Array)
		roots.append_array(m.call(&"get_puddles") as Array)
		roots.append_array(m.call(&"get_projectiles") as Array)
		for t: Node3D in m.call(&"get_goo_throws") as Array:
			if t.has_method(&"get_mark"):
				roots.append(t.call(&"get_mark"))
		for e: Variant in m.call(&"get_enemies") as Array:
			var tel: Node = (e as Node).get_node_or_null(^"Telegraph")
			if tel != null:
				roots.append(tel)
		roots.append_array(_effects(m, "StunFx"))
		roots.append_array(_effects(m, "EShield"))
		for r: Variant in roots:
			var rn: Node = r as Node
			if rn == null:
				continue
			var all: Array[Node] = rn.find_children("*", "GeometryInstance3D", true, false)
			if rn is GeometryInstance3D:
				all.append(rn)
			for g: Node in all:
				if (g as GeometryInstance3D).is_visible_in_tree():
					_mats_of(g as GeometryInstance3D, seen)
	assert_gt(seen.size(), 0, "algum visual novo apareceu (gosma, marca, poca, telegrafia, escudo, atordoamento)")
	var missing: PackedStringArray = PackedStringArray()
	for mat: Material in seen:
		if not known.has(mat):
			var b: BaseMaterial3D = mat as BaseMaterial3D
			missing.append("%s %s" % [mat.get_class(), b.albedo_color.to_html() if b != null else ""])
	assert_eq(missing.size(), 0, "materiais novos sem pre-aquecimento:\n  %s" % "\n  ".join(missing))


func _mats_of(g: GeometryInstance3D, into: Dictionary) -> void:
	for mat: Material in [g.material_override, g.material_overlay]:
		if mat != null:
			into[mat] = true
	var mi: MeshInstance3D = g as MeshInstance3D
	if mi != null and mi.mesh != null:
		for s: int in mi.mesh.get_surface_count():
			var o: Material = mi.get_surface_override_material(s)
			if o != null:
				into[o] = true
			var sm: Material = mi.mesh.surface_get_material(s)
			if sm != null:
				into[sm] = true
		if mi.mesh is PrimitiveMesh and (mi.mesh as PrimitiveMesh).material != null:
			into[(mi.mesh as PrimitiveMesh).material] = true


# === sons e dados de som ===========================================================

func test_eventos_de_som_novos_estao_no_mapa() -> void:
	var sfx: Node = get_tree().root.get_node_or_null(^"Sfx")
	if sfx == null or not need_method(sfx, "events"):
		fail_test("contrato: autoload Sfx com events()")
		return
	var evs: PackedStringArray = sfx.call(&"events") as PackedStringArray
	for ev: String in ["goo_throw", "goo_splat", "stun_shot", "player_stunned", "e_shield_block", "ability_e"]:
		assert_true(evs.has(ev), "som '%s' mapeado em res://data/sons.tres" % ev)
