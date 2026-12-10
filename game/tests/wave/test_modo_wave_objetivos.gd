extends "res://tests/_support/contract_test.gd"
## Modo Controle de Wave: funcoes puras (D-012, D-050, D-027, D-009).
## Contrato: tests/CONTRATO_modo_wave.md. Scripts novos carregados por caminho
## para que a falta deles falhe com "contrato:" em vez de erro de parse.

const OBJECTIVES_PATH: String = "res://src/modes/wave/wave_objectives.gd"
const TRACKER_PATH: String = "res://src/modes/wave/objective_tracker.gd"
const PARAMS_PATH: String = "res://src/modes/wave/wave_params.gd"
const DATA_PATH: String = "res://data/wave_mode.tres"
const ELO_SCORE_PATH: String = "res://src/core/elo_score.gd"
const MATCH_RESULT_PATH: String = "res://src/core/match_result.gd"

## Geometria fixa dos casos puros: torre aliada em x=-10, inimiga em x=+10,
## alcance 4 => alcance aliado cobre x em [-14, -6], inimigo [6, 14]. Meio = 0.
const A: Vector3 = Vector3(-10.0, 0.0, 0.0)
const E: Vector3 = Vector3(10.0, 0.0, 0.0)
const R: float = 4.0


# --- helpers -----------------------------------------------------------------

func need_static(script: GDScript, method: String) -> bool:
	if script == null:
		return false
	for m: Dictionary in script.get_script_method_list():
		if str(m.get("name")) == method:
			return true
	fail_test("contrato: %s nao tem a funcao estatica %s()" % [script.resource_path, method])
	return false


func _objectives() -> GDScript:
	var s: GDScript = need_script(OBJECTIVES_PATH)
	if s != null and not need_static(s, "condition"):
		return null
	return s


## WaveParams com valores explicitos (independe do balanceamento em .tres).
func _params() -> Resource:
	var s: GDScript = need_script(PARAMS_PATH)
	if s == null:
		return null
	var p: Resource = s.new() as Resource
	var vals: Dictionary = {
		"freeze_zone_depth": 3.0,
		"fight_zone_half_width": 3.0,
		"fight_min_advantage": 2,
		"protect_radius": 3.0,
		"deny_radius": 2.0,
		"recall_min_minions": 4,
	}
	for k: String in vals:
		if not need_prop(p, k):
			return null
		p.set(k, vals[k])
	return p


func _snap(allied: Array, enemy: Array, player: Vector3 = Vector3(-8.0, 0.0, 0.0), laner: Variant = null) -> Dictionary:
	return {
		"allied_tower": A, "enemy_tower": E,
		"allied_tower_range": R, "enemy_tower_range": R,
		"player": player, "allied": allied, "enemy": enemy, "laner": laner,
	}


func _x(xs: Array) -> Array:
	var out: Array = []
	for x: Variant in xs:
		out.append(Vector3(float(x), 0.0, 0.0))
	return out


func _cond(obj: String, snap: Dictionary) -> Variant:
	var s: GDScript = _objectives()
	var p: Resource = _params()
	if s == null or p == null:
		return null
	return s.call(&"condition", obj, snap, p)


func _check(obj: String, cases: Array) -> void:
	for c: Array in cases:
		var got: Variant = _cond(obj, c[1] as Dictionary)
		if got == null:
			return
		assert_eq(bool(got), bool(c[2]), "%s: %s" % [obj, c[0]])


# --- constantes ---------------------------------------------------------------

func test_lista_e_nomes_dos_objetivos() -> void:
	var s: GDScript = need_script(OBJECTIVES_PATH)
	if s == null:
		return
	var consts: Dictionary = s.get_script_constant_map()
	assert_true(consts.has("OBJECTIVES"), "contrato: falta const OBJECTIVES")
	assert_true(consts.has("DISPLAY_NAMES"), "contrato: falta const DISPLAY_NAMES")
	if not consts.has("OBJECTIVES") or not consts.has("DISPLAY_NAMES"):
		return
	var objs: Array = Array(consts["OBJECTIVES"])
	assert_eq(objs, ["freeze", "fight", "protect", "deny", "recall"], "D-012: os 5 objetivos")
	var names: Dictionary = consts["DISPLAY_NAMES"]
	for o: Variant in objs:
		assert_true(names.has(o) and str(names[o]).length() > 0, "nome de exibicao de %s" % o)


func test_objetivo_desconhecido_e_falso() -> void:
	var snap: Dictionary = _snap(_x([0, 0, 0, 0, 7, 7, 7, 7]), _x([-4]))
	var got: Variant = _cond("combo", snap)
	if got != null:
		assert_false(bool(got))


# --- freeze -------------------------------------------------------------------

func test_freeze() -> void:
	# Faixa valida da frente inimiga: dist a A em (4, 7] => x em (-6, -3].
	_check("freeze", [
		["frente parada logo fora do alcance", _snap([], _x([-4.5, -3.5, -1.0])), true],
		["frente no limite externo da faixa (dist 7)", _snap([], _x([-3.0, 0.0])), true],
		["frente exatamente na borda do alcance (dist 4) = dentro", _snap([], _x([-6.0, -4.0])), false],
		["um inimigo dentro do alcance da torre aliada", _snap([], _x([-7.0, -4.0])), false],
		["wave inimiga longe demais (dist 8)", _snap([], _x([-2.0, 0.0])), false],
		["sem minion inimigo", _snap(_x([-4.0]), []), false],
		["aliados nao importam", _snap(_x([-5.0, -4.0, -3.0]), _x([-4.0])), true],
	])


# --- fight --------------------------------------------------------------------

func test_fight() -> void:
	# Zona do meio: |x| <= 3. Vantagem minima 2.
	_check("fight", [
		["3 aliados x 1 inimigo no meio", _snap(_x([-1, 0, 1]), _x([0.5])), true],
		["2 aliados x 0 inimigo no meio", _snap(_x([0, 1]), []), true],
		["2 aliados x 1 inimigo: vantagem 1 < 2", _snap(_x([0, 1]), _x([0])), false],
		["empate", _snap(_x([0, 1, 2]), _x([0, 1, 2])), false],
		["aliados fora da zona do meio nao contam", _snap(_x([5, 6, 7, 8]), _x([0])), false],
		["inimigos fora da zona nao contam", _snap(_x([-1, 1]), _x([8, 8, 8, 8])), true],
		["borda da zona (|x| = 3) conta", _snap(_x([-3, 3]), []), true],
		["lane vazia", _snap([], []), false],
	])


# --- protect ------------------------------------------------------------------

func test_protect() -> void:
	_check("protect", [
		["atras da wave e perto dela", _snap(_x([0, 1]), _x([8]), Vector3(-1, 0, 0)), true],
		["no limite do raio (dist 3) atras da wave", _snap(_x([0]), [], Vector3(-3, 0, 0)), true],
		["na frente da propria wave", _snap(_x([0, 1]), _x([8]), Vector3(2, 0, 0)), false],
		["longe da wave (dist 5)", _snap(_x([0, 1]), _x([8]), Vector3(-5, 0, 0)), false],
		["inimigo dentro do alcance da torre aliada", _snap(_x([0, 1]), _x([-7]), Vector3(-1, 0, 0)), false],
		["sem aliados vivos", _snap([], _x([8]), Vector3(-1, 0, 0)), false],
		["lado a lado com o aliado mais avancado vale", _snap(_x([0, 1]), [], Vector3(1, 0, 1)), true],
	])


# --- deny ---------------------------------------------------------------------

func test_deny() -> void:
	# Laner inimigo em x=5; deny_radius 2.
	var laner: Vector3 = Vector3(5, 0, 0)
	_check("deny", [
		["nenhum aliado ao alcance do laner", _snap(_x([0, 1, 2]), [], Vector3(-1, 0, 0), laner), true],
		["aliado a dist 2 (borda) = farmavel", _snap(_x([0, 3]), [], Vector3(-1, 0, 0), laner), false],
		["aliado colado no laner", _snap(_x([0, 4.5]), [], Vector3(-1, 0, 0), laner), false],
		["sem laner", _snap(_x([0, 1]), [], Vector3(-1, 0, 0), null), false],
		["sem aliados para negar", _snap([], _x([3]), Vector3(-1, 0, 0), laner), false],
		["inimigos perto do laner nao importam", _snap(_x([0]), _x([5, 5.5]), Vector3(-1, 0, 0), laner), true],
	])


# --- recall -------------------------------------------------------------------

func test_recall() -> void:
	# Alcance da torre inimiga: x em [6, 14]. Minimo 4 aliados.
	_check("recall", [
		["4 aliados no alcance da torre inimiga", _snap(_x([7, 7.5, 8, 9]), []), true],
		["6 aliados, 2 fora", _snap(_x([3, 4, 6, 7, 8, 9]), []), true],
		["borda do alcance (x = 6) conta", _snap(_x([6, 6, 7, 8]), []), true],
		["so 3 no alcance", _snap(_x([5, 7, 8, 9]), []), false],
		["wave grande mas parada no meio", _snap(_x([0, 1, 2, 3, 4, 5]), []), false],
		["inimigos no alcance nao contam", _snap(_x([7, 8]), _x([7, 8, 9])), false],
	])


# --- tempo sustentado (D-050) -------------------------------------------------

func _tracker(hold: float) -> Object:
	var s: GDScript = need_script(TRACKER_PATH)
	if s == null:
		return null
	var t: Object = s.new(hold)
	for m: String in ["tick", "progress", "is_met"]:
		if not need_method(t, m):
			return null
	if not t.has_signal(&"met"):
		fail_test("contrato: ObjectiveTracker nao tem o sinal met")
		return null
	return t


func test_tracker_soma_o_tempo_com_a_condicao() -> void:
	var t: Object = _tracker(2.0)
	if t == null:
		return
	assert_almost_eq(float(t.call(&"progress")), 0.0, 0.0001)
	for i: int in 3:
		t.call(&"tick", 0.5, true)
	assert_almost_eq(float(t.call(&"progress")), 0.75, 0.0001)
	assert_almost_eq(num(t, "held"), 1.5, 0.0001)
	assert_false(bool(t.call(&"is_met")), "1,5 s de 2 s ainda nao cumpre")


func test_tracker_quebrar_a_condicao_zera() -> void:
	var t: Object = _tracker(2.0)
	if t == null:
		return
	for i: int in 3:
		t.call(&"tick", 0.5, true)
	t.call(&"tick", 0.016, false)
	assert_almost_eq(float(t.call(&"progress")), 0.0, 0.0001, "D-050: precisa ser continuo; quebrou, zera")
	assert_almost_eq(num(t, "held"), 0.0, 0.0001)
	for i: int in 3:
		t.call(&"tick", 0.5, true)
	assert_false(bool(t.call(&"is_met")), "o tempo de antes da quebra nao vale")
	t.call(&"tick", 0.5, true)
	assert_true(bool(t.call(&"is_met")), "2 s seguidos cumprem")


func test_tracker_cumprido_fica_travado_e_sinal_uma_vez() -> void:
	var t: Object = _tracker(1.0)
	if t == null:
		return
	watch_signals(t)
	for i: int in 5:
		t.call(&"tick", 0.25, true)
	assert_true(bool(t.call(&"is_met")))
	assert_almost_eq(float(t.call(&"progress")), 1.0, 0.0001, "progresso limitado a 1")
	t.call(&"tick", 0.25, false)
	assert_true(bool(t.call(&"is_met")), "depois de cumprido nao volta atras")
	assert_almost_eq(float(t.call(&"progress")), 1.0, 0.0001)
	t.call(&"tick", 0.25, true)
	assert_signal_emit_count(t, "met", 1)


func test_tracker_delta_zero_nao_cumpre() -> void:
	var t: Object = _tracker(1.0)
	if t == null:
		return
	for i: int in 10:
		t.call(&"tick", 0.0, true)
	assert_false(bool(t.call(&"is_met")))
	assert_almost_eq(float(t.call(&"progress")), 0.0, 0.0001)


# --- dados --------------------------------------------------------------------

func test_dados_wave_mode_tres() -> void:
	if not ResourceLoader.exists(DATA_PATH):
		fail_test("contrato: falta %s" % DATA_PATH)
		return
	var p: Resource = load(DATA_PATH) as Resource
	assert_not_null(p)
	if p == null:
		return
	assert_eq((p.get_script() as Script).resource_path if p.get_script() != null else "", PARAMS_PATH,
		"wave_mode.tres usa o script WaveParams")
	assert_eq(int(num(p, "wave_size")), 6, "D-027: 6 minions por wave")
	assert_almost_eq(num(p, "wave_interval"), 30.0, 0.0001, "D-027: a cada 30 s")
	for k: String in ["tower_range", "tower_attack_interval", "tower_damage_minion", "tower_damage_player",
			"freeze_zone_depth", "fight_zone_half_width", "protect_radius", "deny_radius"]:
		assert_gt(num(p, k), 0.0, "%s > 0" % k)
	assert_gte(int(num(p, "fight_min_advantage")), 1)
	assert_gte(int(num(p, "recall_min_minions")), 1)
	if not need_method(p, "hold_seconds_for"):
		return
	for o: String in ["freeze", "fight", "protect", "deny", "recall"]:
		var h: float = float(p.call(&"hold_seconds_for", o))
		assert_eq(h, num(p, "%s_hold_seconds" % o), "hold_seconds_for(%s) = %s_hold_seconds" % [o, o])
		assert_gt(h, 0.0, "tempo de %s > 0" % o)
		assert_lt(h, Rules.MAX_MATCH_SECONDS, "D-008: tempo de %s cabe nos 5 min" % o)


# --- pontuacao ----------------------------------------------------------------

func _rate(met: int, total: int, seconds: float) -> String:
	var s: GDScript = need_script(ELO_SCORE_PATH)
	if s == null or not need_static(s, "rate_wave"):
		return ""
	return str(s.call(&"rate_wave", met, total, seconds))


func test_rate_wave_extremos() -> void:
	if _rate(0, 1, 60.0) == "":
		return
	for t: float in [1.0, 60.0, 180.0, 300.0]:
		assert_eq(_rate(0, 1, t), "ferro", "nada cumprido = ferro (t=%s)" % t)
		assert_eq(_rate(0, 5, t), "ferro")
	assert_eq(_rate(1, 1, 0.0), "desafiante", "tudo cumprido na hora = desafiante")
	assert_eq(_rate(5, 5, 0.0), "desafiante")
	assert_ne(_rate(1, 1, Rules.MAX_MATCH_SECONDS), "ferro", "cumprir no ultimo segundo e melhor que nada")
	assert_eq(_rate(0, 0, 10.0), "ferro", "total 0 = ferro")


func test_rate_wave_monotonica() -> void:
	if _rate(0, 1, 60.0) == "":
		return
	var times: Array[float] = [0.0, 15.0, 30.0, 45.0, 60.0, 90.0, 120.0, 150.0, 180.0, 240.0, 299.0, 300.0]
	for total: int in [1, 3, 5]:
		for met: int in range(0, total + 1):
			var prev: int = Rules.ELOS.size()
			for t: float in times:
				var idx: int = Rules.ELOS.find(_rate(met, total, t))
				assert_gte(idx, 0, "rate_wave devolve um elo de Rules.ELOS")
				assert_lte(idx, prev, "menos tempo nunca e pior (met=%d/%d t=%s)" % [met, total, t])
				prev = idx
				if met < total:
					var better: int = Rules.ELOS.find(_rate(met + 1, total, t))
					assert_gte(better, idx, "mais objetivos nunca e pior (%d->%d/%d t=%s)" % [met, met + 1, total, t])


func test_rate_wave_entradas_fora_do_dominio() -> void:
	if _rate(0, 1, 60.0) == "":
		return
	assert_eq(_rate(3, 1, 60.0), _rate(1, 1, 60.0), "met > total conta como total")
	assert_eq(_rate(1, 1, -5.0), _rate(1, 1, 0.0), "tempo negativo conta como 0")
	assert_eq(_rate(-2, 1, 60.0), "ferro", "met negativo = ferro")


func test_match_result_wave() -> void:
	var s: GDScript = need_script(MATCH_RESULT_PATH)
	if s == null or not need_static(s, "wave") or _rate(1, 1, 75.0) == "":
		return
	var r: Dictionary = s.call(&"wave", "ouro", "freeze", true, 75.0) as Dictionary
	assert_eq(str(r.get("mode")), "wave")
	assert_eq(str(r.get("elo_played")), "ouro")
	assert_eq(str(r.get("objective")), "freeze")
	assert_eq(bool(r.get("met", false)), true)
	assert_almost_eq(float(r.get("seconds", -1.0)), 75.0, 0.0001)
	assert_eq(str(r.get("rating")), _rate(1, 1, 75.0))
	var f: Dictionary = s.call(&"wave", "ouro", "recall", false, 300.0) as Dictionary
	assert_eq(bool(f.get("met", true)), false)
	assert_eq(str(f.get("rating")), "ferro", "objetivo nao cumprido = ferro")
