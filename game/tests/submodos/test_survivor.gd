extends "res://tests/_support/progress_test.gd"
## D-096: submodo Survivor do Kiting. Inimigos surgem sem parar fora da visao da heroina,
## em pontos andaveis; a dificuldade (intervalo, velocidade, proporcao de atiradores,
## limite de vivos) sobe com o tempo por uma curva em dados (data/survivor.tres) ate um
## teto, sem depender do elo; a partida so acaba quando a heroina morre; pontuacao =
## tempo sobrevivido e abates, com recorde salvo e mostrado no resultado e no historico.
## Contrato: tests/CONTRATO_submodos_kiting.md.

const RUN: String = "res://src/modes/kiting/kiting_run.gd"
const PARAMS_SCRIPT: String = "res://src/core/survivor_params.gd"
const PARAMS_DATA: String = "res://data/survivor.tres"
const LEVEL_KEYS: PackedStringArray = ["spawn_interval_s", "enemy_speed_mult", "shooter_share", "max_alive"]
const CURVE_FIELDS: PackedStringArray = ["times", "spawn_interval_s", "enemy_speed_mult", "shooter_share", "max_alive"]
const MODE_METHODS: PackedStringArray = [
	"get_submode", "get_run", "get_enemies", "get_player", "get_result", "get_result_screen", "get_fog",
	"is_walkable", "get_map_bounds", "get_kills", "get_survivor_params", "get_survivor_level",
]
## Teto da curva (s): a dificuldade para de subir ate la.
const CAP_MIN_S: float = 60.0
const CAP_MAX_S: float = 900.0
const CAP_SHOOTER_SHARE_MIN: float = 0.25
## Folga (m) para o inimigo que andou um quadro desde que surgiu.
const SPAWN_SLACK: float = 0.25
const TPS: float = 60.0


# --- apoio ----------------------------------------------------------------------

func _params() -> Resource:
	if need_script(PARAMS_SCRIPT) == null:
		return null
	if not ResourceLoader.exists(PARAMS_DATA):
		fail_test("contrato: falta o recurso %s" % PARAMS_DATA)
		return null
	var p: Resource = load(PARAMS_DATA)
	if p == null or p.get_script() != load(PARAMS_SCRIPT):
		fail_test("contrato: %s usa o script %s (SurvivorParams)" % [PARAMS_DATA, PARAMS_SCRIPT])
		return null
	for f: String in CURVE_FIELDS:
		if not need_prop(p, f):
			return null
	if not need_prop(p, "base_level") or not need_method(p, "at"):
		return null
	return p


func _level(p: Object, t: float) -> Dictionary:
	var v: Variant = p.call(&"at", t)
	if not (v is Dictionary):
		fail_test("contrato: SurvivorParams.at(t) devolve Dictionary")
		return {}
	var d: Dictionary = v
	for k: String in LEVEL_KEYS:
		if not d.has(k):
			fail_test("contrato: at(t) sem a chave %s (%s)" % [k, d])
			return {}
	return d


func _cap_time(p: Object) -> float:
	var times: PackedFloat32Array = p.get("times")
	return times[times.size() - 1] if times.size() > 0 else 0.0


func _survivor(elo: String = "bronze", extra: Dictionary = {}) -> Node:
	var cfg: Dictionary = {"elo": elo, "submode": "survivor"}
	cfg.merge(extra, true)
	var m: Node = spawn_nav(KITING, cfg)
	if m == null:
		return null
	for meth: String in MODE_METHODS:
		if not need_method(m, meth):
			return null
	return m


func _ground_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Espera ate `n` inimigos novos surgirem (no maximo `max_frames` quadros) e anota cada um
## no quadro em que aparece: posicao, posicao da heroina, tipo, velocidade, nivel e vivos.
## `kill` = mata cada um logo depois de anotar (o limite de vivos nao segura os proximos).
func _collect_spawns(m: Node, n: int, max_frames: int, kill: bool) -> Array[Dictionary]:
	var seen: Dictionary = {}
	for e: Variant in (m.call(&"get_enemies") as Array):
		seen[(e as Object).get_instance_id()] = true
	var out: Array[Dictionary] = []
	var player: Node3D = m.call(&"get_player") as Node3D
	var frames: int = 0
	while out.size() < n and frames < max_frames:
		await wait_physics_frames(1)
		frames += 1
		var alive: Array = (m.call(&"get_enemies") as Array).duplicate()
		for e: Variant in alive:
			var o: Node3D = e as Node3D
			# D-134: o chefe (a cada 2 min) nao e um surgimento da curva; tests/submodos/test_chefe_survivor_d134.gd.
			if seen.has(o.get_instance_id()) or CHEFE.is_boss(o):
				continue
			seen[o.get_instance_id()] = true
			out.append({
				"pos": o.global_position, "player": player.global_position,
				"type": str(o.get("enemy_type")), "speed": float(o.get("move_speed")),
				"level": m.call(&"get_survivor_level") as Dictionary, "alive": alive.size(),
				"frame": frames,
			})
			if kill:
				o.call(&"take_damage", 1.0e6, true)
	return out


# --- dados: data/survivor.tres ----------------------------------------------------

func test_dados_da_curva_existem_e_sao_coerentes() -> void:
	var p: Resource = _params()
	if p == null:
		return
	assert_true(Difficulty.has_level(str(p.get("base_level"))), "base_level e um nivel do jogo: %s" % p.get("base_level"))
	var times: PackedFloat32Array = p.get("times")
	assert_gte(times.size(), 2, "a curva tem pelo menos 2 pontos")
	if times.size() < 2:
		return
	assert_almost_eq(times[0], 0.0, 0.0001, "a curva comeca em 0 s")
	for i: int in range(1, times.size()):
		assert_gt(times[i], times[i - 1], "times estritamente crescente")
	assert_between(_cap_time(p), CAP_MIN_S, CAP_MAX_S, "teto da curva entre %d e %d s" % [CAP_MIN_S, CAP_MAX_S])
	for f: String in ["spawn_interval_s", "enemy_speed_mult", "shooter_share", "max_alive"]:
		var arr: Variant = p.get(f)
		assert_eq(int(arr.size()) if arr != null else -1, times.size(), "%s do tamanho de times" % f)


func test_curva_so_fica_mais_dificil_ate_o_teto() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var cap: float = _cap_time(p)
	var prev: Dictionary = {}
	var t: float = 0.0
	while t <= cap + 30.0:
		var l: Dictionary = _level(p, t)
		if l.is_empty():
			return
		assert_gt(float(l["spawn_interval_s"]), 0.0, "intervalo > 0 em %.0f s" % t)
		assert_gte(float(l["enemy_speed_mult"]), 1.0, "multiplicador >= 1 em %.0f s" % t)
		assert_between(float(l["shooter_share"]), 0.0, 1.0, "proporcao em [0, 1] em %.0f s" % t)
		assert_gte(int(l["max_alive"]), 1, "max_alive >= 1 em %.0f s" % t)
		if not prev.is_empty():
			assert_lte(float(l["spawn_interval_s"]), float(prev["spawn_interval_s"]) + 1e-5, "intervalo nao cresce (%.0f s)" % t)
			assert_gte(float(l["enemy_speed_mult"]), float(prev["enemy_speed_mult"]) - 1e-5, "velocidade nao cai (%.0f s)" % t)
			assert_gte(float(l["shooter_share"]), float(prev["shooter_share"]) - 1e-5, "atiradores nao caem (%.0f s)" % t)
			assert_gte(int(l["max_alive"]), int(prev["max_alive"]), "vivos nao caem (%.0f s)" % t)
		prev = l
		t += cap / 40.0


func test_teto_e_mais_dificil_que_o_inicio_e_depois_para() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var cap: float = _cap_time(p)
	var a: Dictionary = _level(p, 0.0)
	var c: Dictionary = _level(p, cap)
	if a.is_empty() or c.is_empty():
		return
	assert_lt(float(c["spawn_interval_s"]), float(a["spawn_interval_s"]), "surgem mais rapido no teto")
	assert_gt(float(c["enemy_speed_mult"]), float(a["enemy_speed_mult"]), "inimigos mais rapidos no teto")
	assert_gt(float(c["shooter_share"]), float(a["shooter_share"]), "mais atiradores no teto")
	assert_gt(int(c["max_alive"]), int(a["max_alive"]), "mais inimigos vivos no teto")
	assert_gte(float(c["shooter_share"]), CAP_SHOOTER_SHARE_MIN, "proporcao de atiradores no teto")
	for later: float in [cap + 1.0, cap + 600.0, 100000.0]:
		var l: Dictionary = _level(p, later)
		for k: String in LEVEL_KEYS:
			assert_almost_eq(float(l[k]), float(c[k]), 1e-5, "%s para no teto (t = %.0f)" % [k, later])
	var neg: Dictionary = _level(p, -5.0)
	for k: String in LEVEL_KEYS:
		assert_almost_eq(float(neg[k]), float(a[k]), 1e-5, "antes de 0 = primeiro ponto (%s)" % k)


func test_at_interpola_entre_os_pontos() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var times: PackedFloat32Array = p.get("times")
	for i: int in times.size():
		var l: Dictionary = _level(p, times[i])
		for f: String in ["spawn_interval_s", "enemy_speed_mult", "shooter_share"]:
			assert_almost_eq(float(l[f]), float((p.get(f) as PackedFloat32Array)[i]), 1e-4, "%s no ponto %d" % [f, i])
		assert_eq(int(l["max_alive"]), int((p.get("max_alive") as PackedInt32Array)[i]), "max_alive no ponto %d" % i)
	if times.size() >= 2:
		var mid: float = (times[0] + times[1]) * 0.5
		var l: Dictionary = _level(p, mid)
		for f: String in ["spawn_interval_s", "enemy_speed_mult", "shooter_share"]:
			var arr: PackedFloat32Array = p.get(f)
			assert_almost_eq(float(l[f]), (arr[0] + arr[1]) * 0.5, 1e-4, "%s interpolado no meio" % f)
		var ma: PackedInt32Array = p.get("max_alive")
		assert_eq(int(l["max_alive"]), int(floor((float(ma[0]) + float(ma[1])) * 0.5)), "max_alive = floor da interpolacao")


func test_corpo_a_corpo_no_teto_continua_mais_lento_que_a_heroina() -> void:
	var p: Resource = _params()
	if p == null:
		return
	var base: EloParams = Difficulty.level_params(str(p.get("base_level")))
	if base == null:
		fail_test("base_level sem parametros em dificuldades.tres")
		return
	var c: Dictionary = _level(p, _cap_time(p))
	assert_lt(base.enemy_move_speed * float(c["enemy_speed_mult"]), base.player_move_speed,
		"no teto o corpo a corpo (%.2f m/s) ainda e mais lento que a heroina (%.2f m/s)" % [
		base.enemy_move_speed * float(c["enemy_speed_mult"]), base.player_move_speed])


# --- KitingRun do Survivor -------------------------------------------------------

func test_kiting_run_survivor_sem_fim_por_tempo_e_sem_reinicio() -> void:
	var s: GDScript = need_script(RUN)
	if s == null:
		return
	var r: Object = s.new("bronze", 1, 300.0, "survivor")
	if not need_method(r, "on_player_died"):
		return
	var restarted: Array = []
	var ended: Array = []
	r.connect(&"phase_restarted", func(ph: int) -> void: restarted.append(ph))
	r.connect(&"ended", func(st: String) -> void: ended.append(st))
	r.call(&"tick", 5000.0)
	assert_eq(str(r.get("state")), "running", "Survivor nao acaba por tempo")
	assert_almost_eq(float(r.get("clock").get("elapsed")), 5000.0, 0.01, "o relogio conta o tempo sobrevivido")
	r.call(&"on_player_hit", "auto")
	assert_eq(int(r.get("hits_taken")), 1, "o acerto conta")
	assert_eq(int(r.get("phase_restarts")), 0, "sem reinicio de fase")
	assert_eq(restarted.size(), 0, "sem phase_restarted")
	assert_eq(str(r.get("state")), "running", "um acerto nao encerra")
	r.call(&"on_player_died")
	r.call(&"on_player_died")
	assert_eq(str(r.get("state")), "dead")
	assert_eq(ended, ["dead"], "ended('dead') uma vez")
	var cm: Dictionary = s.get_script_constant_map()
	assert_eq(str(cm.get("STATE_DEAD", "")), "dead", "KitingRun.STATE_DEAD")


func test_on_player_died_nao_faz_nada_fora_do_survivor() -> void:
	var s: GDScript = need_script(RUN)
	if s == null:
		return
	var r: Object = s.new("bronze")
	if not need_method(r, "on_player_died"):
		return
	r.call(&"on_player_died")
	assert_eq(str(r.get("state")), "running", "Misto: morrer nao existe (D-023, o acerto reinicia a fase)")


# --- modo Survivor ---------------------------------------------------------------

func test_modo_survivor_comeca_sem_fases_e_expoe_a_curva() -> void:
	use_tmp_default()
	var m: Node = _survivor()
	if m == null:
		return
	await wait_physics_frames(2)
	assert_eq(str(m.call(&"get_submode")), "survivor")
	var run: Object = m.call(&"get_run") as Object
	assert_eq(str(run.get("submode")), "survivor")
	assert_eq(str(run.get("state")), "running")
	var p: Object = m.call(&"get_survivor_params") as Object
	assert_not_null(p, "get_survivor_params()")
	if p != null:
		assert_eq(p.resource_path, PARAMS_DATA, "a curva vem de %s" % PARAMS_DATA)
	var l: Dictionary = m.call(&"get_survivor_level") as Dictionary
	for k: String in LEVEL_KEYS:
		assert_true(l.has(k), "get_survivor_level() tem %s" % k)
	assert_eq(int(m.call(&"get_kills")), 0)


func test_survivor_independe_do_elo() -> void:
	use_tmp_default()
	var p: Resource = _params()
	if p == null:
		return
	var base: EloParams = Difficulty.level_params(str(p.get("base_level")))
	var hp: Array = []
	var rng: Array = []
	for elo: String in ["ferro", "desafiante"]:
		var m: Node = _survivor(elo)
		if m == null:
			return
		await wait_physics_frames(2)
		var pl: Object = m.call(&"get_player") as Object
		hp.append(float(pl.get("max_hp")))
		rng.append(float(pl.get("attack_range")))
	assert_almost_eq(float(hp[0]), float(hp[1]), 0.001, "mesma vida em Ferro e Desafiante")
	assert_almost_eq(float(rng[0]), float(rng[1]), 0.001, "mesmo alcance em Ferro e Desafiante")
	if base != null:
		assert_almost_eq(float(hp[0]), base.player_max_hp, 0.001, "heroina do base_level (%s)" % p.get("base_level"))


func test_primeiro_inimigo_surge_fora_da_visao_em_ponto_andavel() -> void:
	use_tmp_default()
	var m: Node = _survivor()
	if m == null:
		return
	await wait_physics_frames(1)
	(m.call(&"get_player") as Object).call(&"grant_invulnerability", 1.0e6)
	var l0: Dictionary = m.call(&"get_survivor_level") as Dictionary
	var frames: int = int(ceil((float(l0.get("spawn_interval_s", 5.0)) + 1.0) * TPS))
	var spawns: Array[Dictionary] = await _collect_spawns(m, 3, frames * 3, true)
	assert_gte(spawns.size(), 1, "nenhum inimigo surgiu em %d quadros" % (frames * 3))
	if spawns.is_empty():
		return
	assert_lte(int(spawns[0]["frame"]), frames, "o primeiro surge ate spawn_interval_s(0) (+1 s)")
	_check_spawn_places(m, spawns)


func _check_spawn_places(m: Node, spawns: Array[Dictionary]) -> void:
	var vision: float = float((m.call(&"get_fog") as Object).get("vision_radius"))
	var bounds: Rect2 = m.call(&"get_map_bounds") as Rect2
	for s: Dictionary in spawns:
		var pos: Vector3 = s["pos"]
		var d: float = _ground_d(pos, s["player"])
		assert_gt(d, vision - SPAWN_SLACK, "surgiu a %.1f m da heroina, dentro da visao (%.1f m)" % [d, vision])
		assert_true(bool(m.call(&"is_walkable", pos.x, pos.z)), "surgiu em ponto nao andavel %s" % pos)
		assert_true(bounds.grow(0.01).has_point(Vector2(pos.x, pos.z)), "surgiu fora do mapa %s" % pos)


func test_no_teto_surgem_sem_parar_rapidos_e_com_atiradores() -> void:
	use_tmp_default()
	var p: Resource = _params()
	if p == null:
		return
	var m: Node = _survivor("ouro")
	if m == null:
		return
	await wait_physics_frames(1)
	var player: Object = m.call(&"get_player") as Object
	player.call(&"grant_invulnerability", 1.0e6)
	var run: Object = m.call(&"get_run") as Object
	run.call(&"tick", _cap_time(p) + 10.0)
	assert_eq(str(run.get("state")), "running", "Survivor nao acaba por tempo")
	var cap: Dictionary = _level(p, _cap_time(p))
	var lv: Dictionary = m.call(&"get_survivor_level") as Dictionary
	assert_almost_eq(float(lv.get("enemy_speed_mult", -1.0)), float(cap["enemy_speed_mult"]), 1e-4,
		"get_survivor_level() segue o relogio da partida")
	var n: int = 8
	var frames: int = int(ceil(float(n + 1) * float(cap["spawn_interval_s"]) * TPS)) + 120
	var spawns: Array[Dictionary] = await _collect_spawns(m, n, frames, true)
	assert_eq(spawns.size(), n, "%d inimigos em %d quadros no teto (sem parar)" % [n, frames])
	var base: EloParams = Difficulty.level_params(str(p.get("base_level")))
	var shooters: int = 0
	var share_sum: float = 0.0
	for s: Dictionary in spawns:
		if str(s["type"]) == "ranged":
			shooters += 1
		share_sum += float((s["level"] as Dictionary).get("shooter_share", 0.0))
		if base != null:
			assert_almost_eq(float(s["speed"]), base.enemy_move_speed * float(cap["enemy_speed_mult"]), 0.02,
				"velocidade do inimigo no teto (%s)" % s["type"])
	assert_between(shooters, int(floor(share_sum)) - 1, int(ceil(share_sum)) + 1,
		"%d atiradores em %d (proporcao %.2f)" % [shooters, n, float(cap["shooter_share"])])
	assert_gt(shooters, 0, "no teto surgem atiradores")
	_check_spawn_places(m, spawns)
	assert_eq(int(m.call(&"get_kills")), n, "cada inimigo morto pela heroina e um abate")


func test_respeita_o_limite_de_vivos() -> void:
	use_tmp_default()
	var p: Resource = _params()
	if p == null:
		return
	var m: Node = _survivor()
	if m == null:
		return
	await wait_physics_frames(1)
	(m.call(&"get_player") as Object).call(&"grant_invulnerability", 1.0e6)
	var run: Object = m.call(&"get_run") as Object
	run.call(&"tick", _cap_time(p) + 1.0)
	var cap: Dictionary = _level(p, _cap_time(p))
	var limit: int = int(cap["max_alive"])
	var frames: int = int(ceil(float(limit + 2) * float(cap["spawn_interval_s"]) * TPS)) + 120
	var most: int = 0
	for i: int in frames:
		await wait_physics_frames(1)
		# D-134: o chefe surge junto do fluxo normal e nao ocupa vaga do limite.
		most = maxi(most, CHEFE.regulars(m.call(&"get_enemies") as Array).size())
	assert_eq(most, limit, "chega ao limite de vivos do teto (%d) e nao passa" % limit)


func test_acerto_nao_reinicia_nada_e_morrer_encerra() -> void:
	var path: String = use_tmp_default()
	if path == "":
		return
	var m: Node = _survivor()
	if m == null:
		return
	await wait_physics_frames(1)
	var player: Node3D = m.call(&"get_player") as Node3D
	var l0: Dictionary = m.call(&"get_survivor_level") as Dictionary
	var frames: int = int(ceil((float(l0.get("spawn_interval_s", 5.0)) + 1.0) * TPS)) * 2
	var spawns: Array[Dictionary] = await _collect_spawns(m, 1, frames, false)
	if spawns.is_empty():
		fail_test("nenhum inimigo surgiu em %d quadros" % frames)
		return
	# acerto comum (o inimigo acabou de surgir longe): perde vida, nada volta ao inicio
	var hp0: float = float(player.get("hp"))
	var pos0: Vector3 = player.global_position
	var alive0: Array = (m.call(&"get_enemies") as Array).duplicate()
	var epos0: Vector3 = (alive0[0] as Node3D).global_position if not alive0.is_empty() else Vector3.ZERO
	player.call(&"take_hit", 10.0, "teste", "auto")
	await wait_physics_frames(3)
	var run: Object = m.call(&"get_run") as Object
	assert_almost_eq(float(player.get("hp")), hp0 - 10.0, 0.001, "o acerto tira vida")
	assert_eq(int(run.get("phase_restarts")), 0, "Survivor nao reinicia fase")
	assert_eq(str(run.get("state")), "running")
	assert_lt(_ground_d(player.global_position, pos0), 0.5, "a heroina nao volta para o inicio")
	assert_gte((m.call(&"get_enemies") as Array).size(), alive0.size(), "os inimigos continuam la")
	if not alive0.is_empty():
		assert_lt(_ground_d((alive0[0] as Node3D).global_position, epos0), 1.0, "o inimigo nao volta para o inicio")
		(alive0[0] as Node).call(&"take_damage", 1.0e6, true)
	await wait_physics_frames(2)
	assert_eq(int(m.call(&"get_kills")), 1, "abate contado")
	# uma eventual protecao curta depois do acerto (opcional) precisa acabar antes do golpe fatal
	await wait_until(func() -> bool: return not bool(player.call(&"is_invulnerable")), 5.0)
	# acerto fatal
	var t_before: float = float(run.get("clock").get("elapsed"))
	player.call(&"take_hit", 1.0e6, "teste", "auto")
	await wait_until(func() -> bool: return str(run.get("state")) == "dead", 3.0)
	await wait_physics_frames(3)
	assert_eq(str(run.get("state")), "dead", "a partida acaba quando a heroina morre")
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("mode", "")), "kiting")
	assert_eq(str(r.get("submode", "")), "survivor")
	assert_eq(str(r.get("state", "")), "dead")
	assert_false(r.has("rating"), "Survivor nao tem nota")
	assert_false(r.has("level_played"), "Survivor nao tem nivel")
	assert_eq(int(r.get("kills", -1)), 1, "abates")
	assert_almost_eq(float(r.get("seconds", -1.0)), t_before, 0.5, "segundos sobrevividos")
	assert_not_null(m.call(&"get_result_screen"), "abre a tela de resultado")
	var st: Object = new_store(path)
	var hist: Array = st.call(&"history", "kiting") as Array
	assert_eq(hist.size(), 1, "a partida vai para o historico")
	if need_method(st, "survivor_best"):
		var best: Dictionary = st.call(&"survivor_best") as Dictionary
		assert_almost_eq(float(best.get("seconds", -1.0)), float(r.get("seconds", -2.0)), 0.001, "vira o recorde")
		assert_eq(int(best.get("kills", -1)), 1)


func test_kiting_misto_continua_reiniciando_a_fase() -> void:
	# guarda: o fim por morte e so do Survivor
	use_tmp_default()
	var m: Node = kiting_mode("facil")
	if m == null:
		return
	await wait_physics_frames(3)
	var player: Object = m.call(&"get_player") as Object
	player.call(&"take_hit", 1.0e6, "teste", "auto")
	await wait_physics_frames(3)
	var run: Object = m.call(&"get_run") as Object
	assert_eq(str(run.get("state")), "running", "Misto: o acerto reinicia a fase (D-023)")
	assert_eq(int(run.get("phase_restarts")), 1)


# --- MatchResult / ProgressStore ------------------------------------------------

func _survivor_result(seconds: float, kills: int) -> Dictionary:
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return {}
	if not _has_static(mr, "survivor"):
		fail_test("contrato: MatchResult.survivor(seconds, kills)")
		return {}
	return mr.call(&"survivor", seconds, kills) as Dictionary


func test_match_result_survivor() -> void:
	var r: Dictionary = _survivor_result(125.5, 9)
	if r.is_empty():
		return
	assert_eq(str(r.get("mode")), "kiting")
	assert_eq(str(r.get("submode")), "survivor")
	assert_eq(str(r.get("state")), "dead")
	assert_almost_eq(float(r.get("seconds", -1.0)), 125.5, 0.001)
	assert_eq(int(r.get("kills", -1)), 9)
	for k: String in ["rating", "elo_played", "level_played", "duration_s"]:
		assert_false(r.has(k), "Survivor nao tem %s" % k)


func test_store_grava_registro_sem_elo_e_fora_do_grafico() -> void:
	var st: Object = new_store(tmp_path())
	if st == null:
		return
	st.call(&"append", kiting_result("facil", "time_up", 2, 0, 300.0))
	var rec: Dictionary = st.call(&"append", _survivor_result(90.0, 4)) as Dictionary
	assert_false(rec.is_empty(), "registro do Survivor e aceito sem rating")
	assert_true(not rec.has("rating") or str(rec["rating"]) == "", "registro sem elo: %s" % rec)
	var stats: Dictionary = rec.get("stats", {}) as Dictionary
	assert_eq(str(stats.get("submode", "")), "survivor")
	assert_eq(int(stats.get("kills", -1)), 4)
	assert_almost_eq(float(stats.get("seconds", -1.0)), 90.0, 0.001)
	assert_eq((st.call(&"history", "kiting") as Array).size(), 2)
	assert_eq(str(st.call(&"level_of", rec)), "", "Survivor nao tem nivel (independe da dificuldade)")
	assert_eq((st.call(&"append", {"mode": "kiting"}) as Dictionary).size(), 0, "sem rating e sem Survivor continua recusado")


func test_store_recorde_do_survivor() -> void:
	var p: String = tmp_path()
	var st: Object = new_store(p)
	if st == null or not need_method(st, "survivor_best"):
		return
	var b: Dictionary = st.call(&"survivor_best") as Dictionary
	assert_almost_eq(float(b.get("seconds", -1.0)), 0.0, 0.001, "sem recorde: 0 s")
	assert_eq(int(b.get("kills", -1)), 0)
	var steps: Array = [[100.0, 5, 100.0, 5], [80.0, 50, 100.0, 5], [100.0, 7, 100.0, 7], [100.0, 6, 100.0, 7],
		[150.0, 1, 150.0, 1]]
	for s: Array in steps:
		st.call(&"append", _survivor_result(float(s[0]), int(s[1])))
		b = st.call(&"survivor_best") as Dictionary
		assert_almost_eq(float(b.get("seconds", -1.0)), float(s[2]), 0.001, "recorde depois de %s" % [s])
		assert_eq(int(b.get("kills", -1)), int(s[3]), "abates do recorde depois de %s" % [s])
	st.call(&"append", kiting_result("facil", "won", 5, 0, 170.0))
	var again: Object = new_store(p)
	b = again.call(&"survivor_best") as Dictionary
	assert_almost_eq(float(b.get("seconds", -1.0)), 150.0, 0.001, "o recorde sobrevive ao recarregar e a outros saves")
	assert_eq(int(b.get("kills", -1)), 1)
	var data: Variant = JSON.parse_string(read_raw(p))
	assert_true(data is Dictionary and (data as Dictionary).get("survivor_best", null) is Dictionary,
		"chave survivor_best no JSON: %s" % read_raw(p))
	write_raw(p, "{lixo")
	var bad: Dictionary = new_store(p).call(&"survivor_best") as Dictionary
	assert_almost_eq(float(bad.get("seconds", -1.0)), 0.0, 0.001, "save corrompido: sem recorde")


func test_survivor_grava_so_no_historico() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	ProgressStore.record_match(_survivor_result(400.0, 80))
	var st: Object = new_store(p)
	assert_eq((st.call(&"history", "kiting") as Array).size(), 1, "mas vai para o historico")


# --- telas -----------------------------------------------------------------------

func _seed_best(seconds: float, kills: int) -> bool:
	var p: String = use_tmp_default()
	if p == "":
		return false
	var st: Object = new_store(p)
	if st == null:
		return false
	st.call(&"append", _survivor_result(seconds, kills))
	return true


func test_resultado_survivor_mostra_tempo_abates_e_recorde_sem_elo() -> void:
	if not _seed_best(200.0, 30):
		return
	var scr: Node = spawn_nav(RESULT, null, _survivor_result(100.0, 12))
	if scr == null:
		return
	var text: String = visible_text(scr)
	assert_true(has_re(text, "1:40"), "tempo sobrevivido 1:40\n" + text)
	assert_true(has_re(text, "sobreviv"), "legenda do tempo sobrevivido")
	assert_true(has_re(text, "(^|[^0-9])12($|[^0-9])"), "12 abates")
	assert_true(has_re(text, "abates"), "legenda Abates")
	assert_true(has_re(text, "recorde"), "legenda Recorde")
	assert_true(has_re(text, "3:20"), "recorde salvo 3:20")
	assert_false(has_re(text, "novo recorde"), "100 s nao bate 200 s")
	assert_false(has_re(text, "seu elo"), "Survivor nao mostra elo")
	assert_false(has_re(text, "jogado no elo"), "Survivor nao mostra o elo jogado")
	assert_false(is_active(find_button(scr, ["Próximo elo", "Proximo elo"])), "sem Proximo elo")
	assert_true(has_re(text, "survivor"), "mostra o submodo")


func test_resultado_survivor_novo_recorde() -> void:
	if not _seed_best(200.0, 30):
		return
	var scr: Node = spawn_nav(RESULT, null, _survivor_result(250.0, 3))
	if scr == null:
		return
	var text: String = visible_text(scr)
	assert_true(has_re(text, "novo recorde"), "250 s bate 200 s\n" + text)
	assert_true(has_re(text, "4:10"), "o recorde mostrado e o desta partida")


func test_jogar_de_novo_abre_o_survivor() -> void:
	use_tmp_default()
	var scr: Node = spawn_nav(RESULT, null, _survivor_result(50.0, 2))
	if scr == null:
		return
	var got: Array[Node] = capture(scr)
	scr.call(&"play_again")
	adopt(got, true)
	assert_eq(got.size(), 1)
	if got.size() == 1 and got[0] != null and need_method(got[0], "get_submode"):
		assert_eq(str(got[0].call(&"get_submode")), "survivor")


func test_historico_mostra_survivor_e_recorde() -> void:
	var p: String = use_tmp_default()
	if p == "":
		return
	write_raw(p, JSON.stringify({"version": 1, "highest_elo": "", "survivor_best": {"seconds": 125.0, "kills": 7},
		"history": [
		{"date": "2026-12-01T10:00:00", "mode": "kiting", "elo_played": "prata", "rating": "prata",
			"stats": {"state": "time_up", "phases_cleared": 1, "restarts": 0, "seconds": 300.0}},
		{"date": "2026-12-02T10:00:00", "mode": "kiting", "elo_played": "",
			"stats": {"state": "dead", "submode": "survivor", "seconds": 125.0, "kills": 7}},
		{"date": "2026-12-03T10:00:00", "mode": "kiting", "elo_played": "",
			"stats": {"state": "dead", "submode": "survivor", "seconds": 61.0, "kills": 2}},
	]}))
	var st: Object = new_store(p)
	if st == null:
		return
	assert_eq((st.call(&"history", "kiting") as Array).size(), 3, "registros do Survivor sem rating sao lidos do arquivo")
	var h: Node = spawn_nav(HISTORY)
	if h == null:
		return
	var text: String = visible_text(h)
	assert_true(has_re(text, "survivor"), "linha do Survivor\n" + text)
	assert_true(has_re(text, "1:01"), "tempo da partida de 61 s")
	assert_true(has_re(text, "2 abates"), "abates da partida")
	assert_true(has_re(text, "recorde"), "mostra o recorde")
	assert_true(has_re(text, "2:05"), "recorde 2:05")
	assert_eq((h.call(&"get_entries") as Array).size(), 3, "D-136: as 3 linhas aparecem (sem grafico de nota)")


# --- coletaveis (D-093) ------------------------------------------------------------

func test_coletaveis_d093_em_todos_os_submodos() -> void:
	pending("D-093 ainda sem contrato travado no main: escrever contra a API dos coletaveis quando ela for travada (CONTRATO_submodos_kiting.md, Pendente)")
