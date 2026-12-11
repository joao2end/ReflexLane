extends "res://tests/_support/contract_test.gd"
## D-051: modo Reflexo. Habilidades inimigas (skillshot linear, circulo com aviso,
## avanco) sao lancadas no jogador, que desvia andando (clique direito) ou com
## Flash (D-032). Mede desvios, acertos (D-025) e o tempo de reacao desde o aviso.
## Numeros por elo vem de res://data/reflexo.tres (D-010, D-029): os testes leem os
## dados, nunca fixam balanceamento. Fim aos 5 min (D-008) ou apos max_hits.
## Contrato completo: tests/CONTRATO_modo_reflexo.md.

const Rastro = preload("res://tests/_support/rastro_jogador.gd")
const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const DATA: String = "res://data/reflexo.tres"
const ELOS_DATA: String = "res://data/elos.tres"
const KIT: String = "res://data/kit_jogavel.tres"
const FLOW: String = "res://src/ui/flow.gd"
const MENU: String = "res://src/ui/menu.tscn"
const RESULT: String = "res://src/ui/resultado.tscn"
const MATCH_RESULT: String = "res://src/core/match_result.gd"
const TYPES: PackedStringArray = ["skillshot", "circle", "dash"]
## D-025: o tipo de acerto que cada habilidade registra no jogador.
const KIND: Dictionary = {"skillshot": "projectile", "circle": "ability", "dash": "ability"}
const PARAM_FIELDS: PackedStringArray = [
	"spawn_interval",
	"skillshot_warn", "skillshot_speed", "skillshot_width",
	"circle_warn", "circle_radius",
	"dash_warn", "dash_speed", "dash_width",
	"max_hits",
]
## Campos que ficam MENORES com o elo (mais dificil) e os que ficam MAIORES.
const HARDER_IS_LOWER: PackedStringArray = ["spawn_interval", "skillshot_warn", "circle_warn", "dash_warn"]
const HARDER_IS_HIGHER: PackedStringArray = ["skillshot_speed", "dash_speed"]
const MODE_METHODS: PackedStringArray = [
	"get_player", "get_params", "fire_skill", "get_active_skills", "get_stats",
	"get_clock", "get_state", "get_elo", "get_result", "get_result_screen", "back_to_menu",
]
const ELO_NAMES: Dictionary = {
	"ferro": "Ferro", "bronze": "Bronze", "prata": "Prata", "ouro": "Ouro",
	"platina": "Platina", "esmeralda": "Esmeralda", "diamante": "Diamante",
	"mestre": "Mestre", "grao_mestre": "Grão-Mestre", "desafiante": "Desafiante",
}
## Margem (s) somada ao tempo calculado de resolucao de uma habilidade.
const RESOLVE_MARGIN: float = 2.0


func before_each() -> void:
	super()
	Log.clear_buffer()


# --- helpers: dados ------------------------------------------------------------

func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _frame_ms() -> float:
	return 1000.0 / _tps()


func _entries(path: String) -> Array:
	if not ResourceLoader.exists(path):
		fail_test("contrato: falta %s" % path)
		return []
	var r: Resource = load(path)
	if r == null or not need_prop(r, "entries"):
		return []
	return r.get("entries") as Array


func _entry(path: String, elo: String) -> Resource:
	for e: Variant in _entries(path):
		var res: Resource = e as Resource
		if res != null and str(res.get("elo")) == elo:
			return res
	fail_test("contrato: %s nao tem entrada para o elo %s" % [path, elo])
	return null


## Campo de reflexo.tres para o elo.
func _p(elo: String, field: String) -> float:
	var e: Resource = _entry(DATA, elo)
	if e == null:
		return NAN
	return num(e, field)


func _player_speed(elo: String) -> float:
	var e: Resource = _entry(ELOS_DATA, elo)
	if e == null:
		return NAN
	return num(e, "player_move_speed")


func _flash_distance() -> float:
	if not ResourceLoader.exists(KIT):
		fail_test("contrato: falta %s" % KIT)
		return NAN
	return num(load(KIT), "flash_distance")


func _body() -> float:
	return Player.BODY_RADIUS


## Segundos ate um skillshot/avanco de `from` a `to` terminar o trajeto.
func _travel_time(elo: String, type: String, from: Vector3, to: Vector3) -> float:
	if type == "circle":
		return _p(elo, "circle_warn")
	return _p(elo, type + "_warn") + from.distance_to(to) / _p(elo, type + "_speed")


# --- helpers: modo -----------------------------------------------------------

## Modo Reflexo com auto_navigate = false. Padrao: spawn manual, jogador na origem.
func _mode(cfg: Dictionary) -> Node:
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	for meth: String in ["scenario_setup"]:
		if not need_method(root, meth):
			root.free()
			return null
	if not need_prop(root, "auto_navigate"):
		root.free()
		return null
	root.set("auto_navigate", false)
	## D-060: sem oferta de aprimoramentos (ela pausa o modo); coberta em test_aprimoramentos.gd.
	var full: Dictionary = {"spawn": "manual", "player_pos": [0, 0, 0], "augments": "off"}
	full.merge(cfg, true)
	root.call(&"scenario_setup", full)
	add_child_autofree(root)
	for meth: String in MODE_METHODS:
		if not need_method(root, meth):
			return null
	await wait_physics_frames(2)
	return root


func _player(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in ["command_move", "cast_flash", "current_move_speed", "take_hit"]:
		if not need_method(p, meth):
			return null
	if not p.has_signal(&"hit_taken"):
		fail_test("contrato: o jogador precisa do sinal hit_taken(amount, kind)")
		return null
	return p


func _stats(m: Node) -> Dictionary:
	return m.call(&"get_stats") as Dictionary


func _resolved(m: Node) -> int:
	var s: Dictionary = _stats(m)
	return int(s.get("dodged", 0)) + int(s.get("hit", 0))


func _fire(m: Node, type: String, from: Vector3, to: Vector3) -> int:
	return int(m.call(&"fire_skill", type, from, to))


## Espera ate `count` habilidades estarem resolvidas (tempo de jogo).
func _wait_resolved(m: Node, count: int, seconds: float) -> void:
	await wait_until(func() -> bool: return _resolved(m) >= count, seconds + RESOLVE_MARGIN)
	await wait_physics_frames(2)


## Grava os tipos de acerto que o jogador recebe.
func _record_hits(p: Node) -> Array[String]:
	var kinds: Array[String] = []
	p.connect(&"hit_taken", func(_amount: float, kind: String) -> void: kinds.append(kind))
	return kinds


func _events(name: String) -> Array[Dictionary]:
	return Log.find("reflexo", name)


## Evento reflexo/<name> da habilidade `id` (ou {} se nao houver).
func _event_for(name: String, id: int) -> Dictionary:
	for e: Dictionary in _events(name):
		var d: Dictionary = e.get("data", {}) as Dictionary
		if int(d.get("id", -999)) == id:
			return d
	return {}


func _v(a: Variant) -> Vector2:
	var arr: Array = a as Array
	if arr == null or arr.size() < 2:
		return Vector2(INF, INF)
	return Vector2(float(arr[0]), float(arr[1]))


func _dist_point_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	if ab.length_squared() < 1e-9:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _count_nodes(n: Node) -> int:
	var c: int = 1
	for ch: Node in n.get_children():
		c += _count_nodes(ch)
	return c


# --- dados ----------------------------------------------------------------------

func test_dados_por_elo_para_os_10_elos() -> void:
	var entries: Array = _entries(DATA)
	assert_eq(entries.size(), Rules.ELOS.size(), "uma entrada por elo de Rules.ELOS")
	for elo: String in Rules.ELOS:
		var e: Resource = _entry(DATA, elo)
		if e == null:
			continue
		for f: String in PARAM_FIELDS:
			if need_prop(e, f):
				assert_gt(float(e.get(f)), 0.0, "%s.%s deveria ser > 0" % [elo, f])
		if need_prop(e, "max_hits"):
			assert_eq(typeof(e.get("max_hits")), TYPE_INT, "max_hits e inteiro")


func test_dados_ficam_mais_dificeis_com_o_elo() -> void:
	## D-010: elo mais alto = habilidades mais frequentes, mais rapidas, avisos mais curtos.
	if _entries(DATA).is_empty():
		return
	for i: int in range(1, Rules.ELOS.size()):
		var lo: String = Rules.ELOS[i - 1]
		var hi: String = Rules.ELOS[i]
		for f: String in HARDER_IS_LOWER:
			assert_true(_p(hi, f) <= _p(lo, f), "%s: nao pode subir de %s para %s" % [f, lo, hi])
		for f: String in HARDER_IS_HIGHER:
			assert_true(_p(hi, f) >= _p(lo, f), "%s: nao pode descer de %s para %s" % [f, lo, hi])
	for f: String in HARDER_IS_LOWER:
		assert_lt(_p("desafiante", f), _p("ferro", f), "%s: desafiante estritamente mais dificil que ferro" % f)
	for f: String in HARDER_IS_HIGHER:
		assert_gt(_p("desafiante", f), _p("ferro", f), "%s: desafiante estritamente mais dificil que ferro" % f)


func test_toda_habilidade_e_desviavel_reagindo_na_hora() -> void:
	## D-051 e modo de desviar: com reacao imediata, andar sempre escapa; Flash sempre tira do circulo.
	if _entries(DATA).is_empty():
		return
	var flash: float = _flash_distance()
	for elo: String in Rules.ELOS:
		var speed: float = _player_speed(elo)
		assert_true(speed * _p(elo, "skillshot_warn") >= _p(elo, "skillshot_width") * 0.5 + _body(),
			"%s: da para sair da linha do skillshot durante o aviso" % elo)
		assert_true(speed * _p(elo, "dash_warn") >= _p(elo, "dash_width") * 0.5 + _body(),
			"%s: da para sair da linha do avanco durante o aviso" % elo)
		assert_true(speed * _p(elo, "circle_warn") >= _p(elo, "circle_radius") + _body(),
			"%s: da para sair do circulo andando, partindo do centro" % elo)
		assert_gt(flash, _p(elo, "circle_radius") + _body(), "%s: Flash do centro sai do circulo" % elo)


# --- cena e API -------------------------------------------------------------------

func test_cena_usa_o_elo_e_os_dados() -> void:
	var m: Node = await _mode({"elo": "platina"})
	if m == null:
		return
	assert_eq(str(m.call(&"get_elo")), "platina")
	var p: Node3D = _player(m)
	if p == null:
		return
	assert_almost_eq(p.global_position, Vector3.ZERO, Vector3(0.01, 0.01, 0.01), "player_pos")
	assert_almost_eq(float(p.call(&"current_move_speed")), _player_speed("platina"), 0.001,
		"jogador configurado com elos.tres do elo")
	var params: Resource = m.call(&"get_params") as Resource
	assert_not_null(params, "get_params devolve a entrada de reflexo.tres")
	if params == null:
		return
	for f: String in PARAM_FIELDS:
		if need_prop(params, f):
			assert_almost_eq(float(params.get(f)), _p("platina", f), 0.0001, "get_params().%s" % f)
	assert_eq(str(m.call(&"get_state")), "running")
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("fired", -1)), 0)
	assert_eq(int(s.get("dodged", -1)), 0)
	assert_eq(int(s.get("hit", -1)), 0)
	assert_almost_eq(float(s.get("dodge_rate", -1.0)), 0.0, 0.0001)
	assert_almost_eq(float(s.get("avg_reaction_ms", 0.0)), -1.0, 0.0001, "sem reacao registrada = -1")


func test_fire_skill_mostra_aviso_e_loga_warn() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	for type: String in TYPES:
		var from: Vector3 = Vector3(-8, 0, 3)
		var to: Vector3 = Vector3(8, 0, 3)
		var id: int = _fire(m, type, from, to)
		assert_true(id >= 0, "%s: fire_skill devolve um id" % type)
		var w: Dictionary = _event_for("warn", id)
		assert_false(w.is_empty(), "%s: log reflexo/warn no aviso" % type)
		if w.is_empty():
			continue
		assert_eq(str(w.get("type")), type)
		assert_almost_eq(_v(w.get("from")), Vector2(-8, 3), Vector2(0.01, 0.01), "%s: warn.from [x, z]" % type)
		assert_almost_eq(_v(w.get("to")), Vector2(8, 3), Vector2(0.01, 0.01), "%s: warn.to [x, z]" % type)
		assert_almost_eq(float(w.get("warn_s", -1.0)), _p("ouro", type + "_warn"), 0.0001, "%s: warn_s do dado" % type)
	assert_eq(int(_stats(m).get("fired", -1)), 3)
	var active: Array = m.call(&"get_active_skills") as Array
	assert_eq(active.size(), 3, "as 3 habilidades estao em andamento")
	for n: Variant in active:
		var n3: Node3D = n as Node3D
		assert_not_null(n3, "habilidade ativa e Node3D")
		if n3 != null:
			assert_true(n3.is_visible_in_tree(), "o aviso aparece na tela")
	assert_eq(_fire(m, "meteoro", Vector3.ZERO, Vector3.ONE), -1, "tipo desconhecido e ignorado")
	assert_eq(int(_stats(m).get("fired", -1)), 3)


# --- skillshot --------------------------------------------------------------------

func test_parado_na_linha_do_skillshot_toma_acerto() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = _record_hits(p)
	var from: Vector3 = Vector3(-12, 0, 0)
	var to: Vector3 = Vector3(12, 0, 0)
	var id: int = _fire(m, "skillshot", from, to)
	await _wait_resolved(m, 1, _travel_time("ouro", "skillshot", from, to))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("hit", -1)), 1, "ficou parado na linha: acerto")
	assert_eq(int(s.get("dodged", -1)), 0)
	assert_eq(kinds, ["projectile"] as Array[String], "D-025: skillshot conta como projetil")
	var h: Dictionary = _event_for("hit", id)
	assert_false(h.is_empty(), "log reflexo/hit")
	assert_eq(str(h.get("kind")), "projectile")
	assert_eq(str(h.get("type")), "skillshot")
	assert_true(_event_for("dodge", id).is_empty(), "acerto nao gera reflexo/dodge")
	assert_eq((m.call(&"get_active_skills") as Array).size(), 0, "resolvida sai da lista")


func test_mover_perpendicular_logo_apos_o_aviso_desvia_skillshot() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = _record_hits(p)
	var escape: float = _p(elo, "skillshot_width") * 0.5 + _body()
	var from: Vector3 = Vector3(-12, 0, 0)
	var to: Vector3 = Vector3(12, 0, 0)
	var id: int = _fire(m, "skillshot", from, to)
	await wait_physics_frames(1)
	p.call(&"command_move", Vector3(0, 0, escape + 3.0))
	await _wait_resolved(m, 1, _travel_time(elo, "skillshot", from, to))
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 1, "andou para o lado logo apos o aviso: desviou")
	assert_eq(int(s.get("hit", -1)), 0)
	assert_eq(kinds.size(), 0, "nenhum hit_taken")
	var d: Dictionary = _event_for("dodge", id)
	assert_false(d.is_empty(), "log reflexo/dodge")
	assert_eq(str(d.get("type")), "skillshot")
	assert_gt(float(d.get("reaction_ms", -1.0)), 0.0, "reacao registrada")


func test_skillshot_que_passa_longe_e_desvio_sem_reacao() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	var off: float = _p("ouro", "skillshot_width") * 0.5 + _body() + 2.0
	var from: Vector3 = Vector3(-12, 0, off)
	var to: Vector3 = Vector3(12, 0, off)
	var id: int = _fire(m, "skillshot", from, to)
	await _wait_resolved(m, 1, _travel_time("ouro", "skillshot", from, to))
	assert_eq(int(_stats(m).get("dodged", -1)), 1)
	assert_almost_eq(float(_event_for("dodge", id).get("reaction_ms", 0.0)), -1.0, 0.0001,
		"sem comando depois do aviso: reaction_ms = -1")
	assert_almost_eq(float(_stats(m).get("avg_reaction_ms", 0.0)), -1.0, 0.0001, "fica fora da media")


# --- avanco (dash) ------------------------------------------------------------------

func test_parado_no_caminho_do_avanco_rapido_toma_acerto() -> void:
	## Desafiante = avanco mais rapido: o acerto nao pode "atravessar" o jogador entre frames.
	var elo: String = "desafiante"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = _record_hits(p)
	var from: Vector3 = Vector3(0, 0, -14)
	var to: Vector3 = Vector3(0, 0, 14)
	var id: int = _fire(m, "dash", from, to)
	await _wait_resolved(m, 1, _travel_time(elo, "dash", from, to))
	assert_eq(int(_stats(m).get("hit", -1)), 1, "parado no caminho do avanco: acerto")
	assert_eq(kinds, ["ability"] as Array[String], "D-025: avanco conta como habilidade")
	assert_eq(str(_event_for("hit", id).get("kind")), "ability")


func test_mover_perpendicular_desvia_do_avanco() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var escape: float = _p(elo, "dash_width") * 0.5 + _body()
	var from: Vector3 = Vector3(0, 0, -14)
	var to: Vector3 = Vector3(0, 0, 14)
	var id: int = _fire(m, "dash", from, to)
	await wait_physics_frames(1)
	p.call(&"command_move", Vector3(-(escape + 3.0), 0, 0))
	await _wait_resolved(m, 1, _travel_time(elo, "dash", from, to))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "saiu da linha do avanco: desviou")
	assert_eq(int(_stats(m).get("hit", -1)), 0)
	assert_false(_event_for("dodge", id).is_empty())


# --- circulo ------------------------------------------------------------------------

func test_fora_do_circulo_de_aviso_e_seguro() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = _record_hits(p)
	var center: Vector3 = Vector3(_p(elo, "circle_radius") + _body() + 1.0, 0, 0)
	var id: int = _fire(m, "circle", Vector3(10, 0, 10), center)
	await _wait_resolved(m, 1, _p(elo, "circle_warn"))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "fora do circulo: desvio")
	assert_eq(int(_stats(m).get("hit", -1)), 0)
	assert_eq(kinds.size(), 0)
	assert_false(_event_for("dodge", id).is_empty())


func test_dentro_do_circulo_parado_toma_acerto() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = _record_hits(p)
	## A borda do jogador encosta no circulo: ainda e acerto.
	var center: Vector3 = Vector3(_p(elo, "circle_radius") + _body() * 0.5, 0, 0)
	var id: int = _fire(m, "circle", Vector3(10, 0, 10), center)
	## Nao detona antes da hora: no meio do aviso ainda nao resolveu.
	await wait_physics_frames(maxi(1, int(_p(elo, "circle_warn") * _tps() * 0.5)))
	assert_eq(_resolved(m), 0, "o circulo so detona depois de circle_warn")
	await _wait_resolved(m, 1, _p(elo, "circle_warn"))
	assert_eq(int(_stats(m).get("hit", -1)), 1, "dentro do circulo na detonacao: acerto")
	assert_eq(kinds, ["ability"] as Array[String], "D-025: area conta como habilidade")
	assert_eq(str(_event_for("hit", id).get("kind")), "ability")


func test_andar_no_ultimo_instante_nao_escapa_do_circulo() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var late: int = 3
	assert_lt(_player_speed(elo) * float(late + 2) / _tps(), _p(elo, "circle_radius") + _body(),
		"pre-condicao: andar %d frames nao tira do circulo" % late)
	var warn_frames: int = int(ceil(_p(elo, "circle_warn") * _tps()))
	_fire(m, "circle", Vector3(10, 0, 0), Vector3.ZERO)
	await wait_physics_frames(warn_frames - late)
	p.call(&"command_move", Vector3(30, 0, 0))
	await _wait_resolved(m, 1, _p(elo, "circle_warn"))
	assert_eq(int(_stats(m).get("hit", -1)), 1, "andar tarde demais: acerto")


func test_flash_no_ultimo_instante_escapa_do_circulo() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var kinds: Array[String] = _record_hits(p)
	var late: int = 3
	var warn_frames: int = int(ceil(_p(elo, "circle_warn") * _tps()))
	var id: int = _fire(m, "circle", Vector3(10, 0, 0), Vector3.ZERO)
	var f0: int = Engine.get_physics_frames()
	await wait_physics_frames(warn_frames - late)
	var f1: int = Engine.get_physics_frames()
	p.call(&"cast_flash", Vector3(_flash_distance(), 0, 0))
	await _wait_resolved(m, 1, _p(elo, "circle_warn"))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "Flash no ultimo instante: desviou")
	assert_eq(kinds.size(), 0)
	var d: Dictionary = _event_for("dodge", id)
	assert_almost_eq(float(d.get("reaction_ms", -1.0)), float(f1 - f0) * _frame_ms(), _frame_ms() + 0.5,
		"reacao = aviso ate o Flash (tolerancia 1 frame)")


# --- tempo de reacao ---------------------------------------------------------------

## Frames que da para esperar antes de andar e ainda escapar do circulo (com folga).
func _safe_wait_frames(elo: String, want: int) -> int:
	var need_s: float = (_p(elo, "circle_radius") + _body() + 0.3) / _player_speed(elo)
	var slack: int = int((_p(elo, "circle_warn") - need_s) * _tps()) - 2
	var k: int = mini(want, slack)
	assert_true(k >= 2, "pre-condicao (%s): o aviso do circulo deixa folga para reagir" % elo)
	return maxi(k, 1)


func test_tempo_de_reacao_dentro_de_um_frame() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var k: int = _safe_wait_frames(elo, 12)
	var id: int = _fire(m, "circle", Vector3(-10, 0, 0), Vector3.ZERO)
	var f0: int = Engine.get_physics_frames()
	await wait_physics_frames(k)
	var f1: int = Engine.get_physics_frames()
	p.call(&"command_move", Vector3(_p(elo, "circle_radius") + 4.0, 0, 0))
	## Um segundo comando nao muda a reacao: vale o primeiro depois do aviso.
	await wait_physics_frames(2)
	p.call(&"command_move", Vector3(_p(elo, "circle_radius") + 5.0, 0, 0))
	await _wait_resolved(m, 1, _p(elo, "circle_warn"))
	assert_eq(int(_stats(m).get("dodged", -1)), 1, "reagiu a tempo: desviou")
	var expected: float = float(f1 - f0) * _frame_ms()
	var d: Dictionary = _event_for("dodge", id)
	assert_almost_eq(float(d.get("reaction_ms", -1.0)), expected, _frame_ms() + 0.5,
		"reaction_ms = do aviso ao primeiro comando (tempo de jogo, 1 frame de tolerancia)")
	assert_almost_eq(float(_stats(m).get("avg_reaction_ms", -1.0)), expected, _frame_ms() + 0.5,
		"media com uma amostra = a propria reacao")


func test_media_de_reacao_de_dois_desvios() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var r: float = _p(elo, "circle_radius")
	var reactions: Array[float] = []
	var spots: Array[Vector3] = [Vector3(r + 4.0, 0, 0), Vector3.ZERO]
	var waits: Array[int] = [_safe_wait_frames(elo, 12), _safe_wait_frames(elo, 4)]
	for i: int in 2:
		var here: Vector3 = p.global_position
		_fire(m, "circle", here + Vector3(0, 0, 10), here)
		var f0: int = Engine.get_physics_frames()
		await wait_physics_frames(waits[i])
		reactions.append(float(Engine.get_physics_frames() - f0) * _frame_ms())
		p.call(&"command_move", spots[i])
		await _wait_resolved(m, i + 1, _p(elo, "circle_warn"))
		await wait_until(func() -> bool: return p.global_position.distance_to(spots[i]) < 0.1, 5.0)
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 2)
	assert_almost_eq(float(s.get("avg_reaction_ms", -1.0)), (reactions[0] + reactions[1]) * 0.5, _frame_ms() + 0.5,
		"avg_reaction_ms = media das reacoes")
	assert_almost_eq(float(s.get("dodge_rate", -1.0)), 1.0, 0.0001)


# --- knobs determinísticos -----------------------------------------------------

func test_knob_skills_dispara_habilidade_programada() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "skills": [
		{"type": "circle", "from": [6, 0, 0], "to": [0, 0, 0], "at": 0.3},
	]})
	if m == null:
		return
	assert_eq(_events("warn").size(), 0, "ainda nao chegou a hora")
	await wait_until(func() -> bool: return _events("warn").size() >= 1, 0.3 + RESOLVE_MARGIN)
	assert_eq(_events("warn").size(), 1, "a habilidade programada e lancada")
	await _wait_resolved(m, 1, _p(elo, "circle_warn"))
	assert_eq(int(_stats(m).get("hit", -1)), 1, "jogador parado no centro: acerto")


# --- lancamento automatico ----------------------------------------------------------

func test_manual_nao_lanca_nada_sozinho() -> void:
	var m: Node = await _mode({"elo": "desafiante", "spawn": "manual"})
	if m == null:
		return
	await wait_physics_frames(int(_p("desafiante", "spawn_interval") * 3.0 * _tps()) + 10)
	assert_eq(int(_stats(m).get("fired", -1)), 0)
	assert_eq(_events("warn").size(), 0)


func _auto_count(elo: String) -> void:
	var interval: float = _p(elo, "spawn_interval")
	var m: Node = await _mode({"elo": elo, "spawn": "auto", "max_hits": 100000})
	if m == null:
		return
	await wait_physics_frames(int(round(interval * 4.0 * _tps())))
	var fired: int = int(_stats(m).get("fired", -1))
	assert_between(fired, 3, 5, "%s: ~4 habilidades em 4 x spawn_interval (%.2f s)" % [elo, interval])
	assert_eq(_events("warn").size(), fired, "um reflexo/warn por habilidade")


func test_auto_lanca_no_ritmo_do_elo_ferro() -> void:
	await _auto_count("ferro")


func test_auto_lanca_no_ritmo_do_elo_desafiante() -> void:
	await _auto_count("desafiante")


func test_auto_mira_no_jogador_e_varia_os_tipos() -> void:
	var elo: String = "diamante"
	var m: Node = await _mode({"elo": elo, "spawn": "auto", "spawn_interval": 0.2, "max_hits": 100000})
	if m == null:
		return
	## D-064: o orbe empurra o jogador; a mira e medida contra a posicao dele em cada aviso.
	var rastro: Rastro = Rastro.new(get_tree(), m.call(&"get_player") as Node3D, Vector2.ZERO)
	await wait_physics_frames(int(8.0 * _tps()))
	rastro.stop()
	var warns: Array[Dictionary] = _events("warn")
	assert_true(warns.size() >= 20, "spawn_interval sobrescrito: muitas habilidades (%d)" % warns.size())
	var seen: Dictionary = {}
	var dirs: Dictionary = {}
	for e: Dictionary in warns:
		var d: Dictionary = e.get("data", {}) as Dictionary
		var me: Vector2 = rastro.at(int(e.get("frame", -1)))  ## jogador (parado) no aviso
		var type: String = str(d.get("type"))
		seen[type] = true
		var from: Vector2 = _v(d.get("from"))
		var to: Vector2 = _v(d.get("to"))
		if from.distance_to(me) > 0.5:
			dirs[int(round(rad_to_deg((from - me).angle()) / 45.0))] = true
		match type:
			"circle":
				assert_true(to.distance_to(me) <= _p(elo, "circle_radius") + 0.01,
					"circulo automatico cobre o jogador no aviso")
			"skillshot", "dash":
				assert_true(_dist_point_segment(me, from, to) <= _p(elo, type + "_width") * 0.5 + 0.01,
					"%s automatico passa pelo jogador no aviso" % type)
			"bolha":
				## D-064: perigo novo (tests/CONTRATO_perigos_reflexo.md); a bolha cruza o jogador.
				assert_true(_dist_point_segment(me, from, to) <= _p(elo, "bolha_radius") + 0.01,
					"bolha automatica passa pelo jogador no aviso")
			"leque":
				## D-064: leque de disparos; a direcao central mira no jogador.
				assert_true(_dist_point_segment(me, from, to) <= _p(elo, "leque_width") * 0.5 + 0.01,
					"leque automatico mira no jogador no aviso")
			"orbe":
				## D-064: orbe pesado, largo; o caminho passa pelo jogador.
				assert_true(_dist_point_segment(me, from, to) <= _p(elo, "orbe_radius") + 0.01,
					"orbe automatico passa pelo jogador no aviso")
			"anel":
				## D-064: anel em expansao; o jogador esta dentro do raio final no aviso.
				assert_true(to.distance_to(me) <= _p(elo, "anel_max_radius") + 0.01,
					"anel automatico cerca o jogador no aviso")
			"cone":
				## D-064: varredura em cone; o jogador esta dentro da cunha no aviso
				## (dentro do alcance e da meia abertura em volta do eixo from -> to).
				var rel: Vector2 = me - from
				assert_true(rel.length() <= _p(elo, "cone_range") + 0.01
						and absf((to - from).angle_to(rel)) <= deg_to_rad(_p(elo, "cone_angle_deg")) * 0.5 + 0.01,
					"cone automatico pega o jogador no aviso")
			"bumerangue":
				## D-064: bumerangue; a linha de from ate a ponta (bumerangue_range) passa pelo jogador.
				var tip: Vector2 = _v(d.get("tip"))
				assert_true(_dist_point_segment(me, from, tip) <= _p(elo, "bumerangue_width") * 0.5 + 0.01,
					"bumerangue automatico passa pelo jogador no aviso")
			_:
				fail_test("tipo desconhecido no lancamento automatico: %s" % type)
	for type: String in TYPES:
		assert_true(seen.has(type), "o lancamento automatico usa %s" % type)
	assert_true(dirs.size() >= 3, "as habilidades vem de varias direcoes ao redor da arena")
	assert_gt(int(_stats(m).get("hit", 0)), 0, "parado no lancamento automatico toma acertos")


# --- fim da partida ------------------------------------------------------------------

func _screen_ok(m: Node, r: Dictionary) -> void:
	var s: Node = m.call(&"get_result_screen") as Node
	assert_not_null(s, "ao fim da partida a tela de resultado aparece")
	if s == null:
		return
	assert_eq(s.scene_file_path, RESULT)
	assert_true(s.is_inside_tree() and m.is_ancestor_of(s), "a tela fica dentro do modo, na arvore")
	if s is CanvasItem:
		assert_true((s as CanvasItem).is_visible_in_tree(), "a tela esta visivel")
	if need_method(s, "get_rating"):
		assert_eq(str(s.call(&"get_rating")), str(r.get("rating")))


func _rate(dodged: int, hit: int, avg: float) -> String:
	var es: GDScript = load("res://src/core/elo_score.gd") as GDScript
	for meth: Dictionary in es.get_script_method_list():
		if str(meth.get("name")) == "rate_reflexo":
			return str(es.call(&"rate_reflexo", dodged, hit, avg))
	fail_test("contrato: EloScore.rate_reflexo(dodged, hit, avg_reaction_ms) nao existe")
	return ""


func test_fim_aos_5_minutos() -> void:
	var m: Node = await _mode({"elo": "esmeralda"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	## 1 acerto (parado no circulo) e 1 desvio sem reacao (circulo longe).
	_fire(m, "circle", Vector3(5, 0, 0), Vector3.ZERO)
	_fire(m, "circle", Vector3(5, 0, 0), Vector3(_p("esmeralda", "circle_radius") + 5.0, 0, 0))
	await _wait_resolved(m, 2, _p("esmeralda", "circle_warn"))
	assert_true((m.call(&"get_result") as Dictionary).is_empty(), "sem resultado enquanto roda")
	assert_null(m.call(&"get_result_screen"), "sem tela enquanto roda")
	var clock: Object = m.call(&"get_clock") as Object
	clock.call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(3)
	assert_eq(str(m.call(&"get_state")), "time_up", "D-008: 5 minutos encerram")
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("mode")), "reflexo")
	assert_eq(str(r.get("elo_played")), "esmeralda")
	assert_eq(str(r.get("state")), "time_up")
	assert_eq(int(r.get("dodged", -1)), 1)
	assert_eq(int(r.get("hit", -1)), 1)
	assert_almost_eq(float(r.get("dodge_rate", -1.0)), 0.5, 0.0001)
	assert_almost_eq(float(r.get("avg_reaction_ms", 0.0)), -1.0, 0.0001)
	assert_almost_eq(float(r.get("seconds", -1.0)), Rules.MAX_MATCH_SECONDS, 1.5)
	assert_eq(str(r.get("rating")), _rate(1, 1, -1.0))
	_screen_ok(m, r)
	assert_eq(_fire(m, "circle", Vector3(5, 0, 0), Vector3.ZERO), -1, "depois do fim nao lanca mais")


func test_fim_apos_max_hits_acertos() -> void:
	var elo: String = "prata"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var n: int = int(_p(elo, "max_hits"))
	if n <= 0:
		return
	for i: int in n:
		_fire(m, "circle", Vector3(6, 0, float(i)), Vector3.ZERO)
	await _wait_resolved(m, n, _p(elo, "circle_warn"))
	assert_eq(int(_stats(m).get("hit", -1)), n)
	assert_eq(str(m.call(&"get_state")), "max_hits", "max_hits acertos encerram a partida")
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("state")), "max_hits")
	assert_eq(int(r.get("hit", -1)), n)
	assert_eq(int(r.get("dodged", -1)), 0)
	assert_eq(str(r.get("rating")), "ferro", "nenhum desvio = ferro")
	_screen_ok(m, r)


func test_um_acerto_a_menos_nao_encerra() -> void:
	var elo: String = "prata"
	var m: Node = await _mode({"elo": elo, "max_hits": 2})
	if m == null:
		return
	_fire(m, "circle", Vector3(6, 0, 0), Vector3.ZERO)
	await _wait_resolved(m, 1, _p(elo, "circle_warn"))
	assert_eq(str(m.call(&"get_state")), "running", "1 de 2 acertos: continua")
	assert_true((m.call(&"get_result") as Dictionary).is_empty())
	_fire(m, "skillshot", Vector3(-8, 0, 0), Vector3(8, 0, 0))
	await _wait_resolved(m, 2, _travel_time(elo, "skillshot", Vector3(-8, 0, 0), Vector3(8, 0, 0)))
	assert_eq(str(m.call(&"get_state")), "max_hits", "knob max_hits sobrescreve o dado")


# --- performance (D-002) -------------------------------------------------------------

func test_habilidades_resolvidas_nao_deixam_nos() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "max_hits": 100000})
	if m == null:
		return
	var batch: int = 6
	var resolved: int = 0
	var baseline: int = -1
	for round_i: int in 4:
		for i: int in batch:
			var t: String = TYPES[i % TYPES.size()]
			_fire(m, t, Vector3(-10, 0, float(i) * 2.0 - 5.0), Vector3(10, 0, float(i) * 2.0 - 5.0))
		resolved += batch
		await _wait_resolved(m, resolved, _travel_time(elo, "skillshot", Vector3(-10, 0, 0), Vector3(10, 0, 0))
			+ _travel_time(elo, "dash", Vector3(-10, 0, 0), Vector3(10, 0, 0)))
		assert_eq(_resolved(m), resolved, "rodada %d resolvida" % round_i)
		var count: int = _count_nodes(m)
		if baseline < 0:
			baseline = count
		else:
			assert_true(count <= baseline, "nos depois de %d habilidades (%d) <= depois de %d (%d)" % [resolved, count, batch, baseline])


# --- menu e resultado (D-047) ------------------------------------------------------

func _capture(n: Node) -> Array[Node]:
	var got: Array[Node] = []
	n.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	return got


func _adopt(nodes: Array[Node]) -> void:
	for n: Node in nodes:
		if n != null and is_instance_valid(n) and not n.is_inside_tree():
			autofree(n)


func _collect(n: Node, buttons: Array[Button], texts: Array[String]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Button:
		buttons.append(n as Button)
		texts.append((n as Button).text)
	elif n is Label:
		texts.append((n as Label).text)
	elif n is RichTextLabel:
		texts.append((n as RichTextLabel).get_parsed_text())
	for c: Node in n.get_children():
		_collect(c, buttons, texts)


func _press(root: Node, text: String) -> bool:
	var buttons: Array[Button] = []
	var texts: Array[String] = []
	_collect(root, buttons, texts)
	for b: Button in buttons:
		if b.text.strip_edges().to_lower() == text.to_lower():
			b.pressed.emit()
			return true
	fail_test("contrato: falta o botao \"%s\" em %s" % [text, root])
	return false


func _nav(path: String) -> Node:
	var packed: PackedScene = need_scene(path)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not need_prop(root, "auto_navigate"):
		root.free()
		return null
	root.set("auto_navigate", false)
	return root


func test_flow_monta_o_reflexo() -> void:
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return
	var scenes: Dictionary = flow.get("MODE_SCENES") as Dictionary
	assert_eq(str(scenes.get("reflexo", "")), SCENE, "Flow.MODE_SCENES tem o reflexo")
	var n: Node = flow.call(&"build_mode", "reflexo", "mestre") as Node
	assert_not_null(n, "Flow.build_mode(\"reflexo\", elo)")
	if n == null:
		return
	autofree(n)
	assert_eq(n.scene_file_path, SCENE)
	assert_false(n.is_inside_tree(), "build_mode devolve fora da arvore")
	if need_method(n, "get_elo"):
		assert_eq(str(n.call(&"get_elo")), "mestre")


func test_menu_oferece_reflexo() -> void:
	var menu: Node = _nav(MENU)
	if menu == null:
		return
	add_child_autofree(menu)
	for meth: String in ["select_mode", "get_mode", "select_elo", "start"]:
		if not need_method(menu, meth):
			return
	menu.call(&"select_mode", "reflexo")
	assert_eq(str(menu.call(&"get_mode")), "reflexo", "select_mode(\"reflexo\")")
	menu.call(&"select_mode", "kiting")
	if not _press(menu, "Reflexo"):
		return
	assert_eq(str(menu.call(&"get_mode")), "reflexo", "botao Reflexo escolhe o modo")
	menu.call(&"select_elo", "diamante")
	var got: Array[Node] = _capture(menu)
	_press(menu, "Jogar")
	assert_eq(got.size(), 1, "Jogar emite scene_requested")
	if got.size() == 1 and got[0] != null:
		assert_eq(got[0].scene_file_path, SCENE, "Jogar abre o Reflexo")
		if got[0].has_method(&"get_elo"):
			assert_eq(str(got[0].call(&"get_elo")), "diamante")
	_adopt(got)


func test_esc_no_reflexo_volta_ao_menu() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	var got: Array[Node] = _capture(m)
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = KEY_ESCAPE
		ev.keycode = KEY_ESCAPE
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(2)
	assert_eq(got.size(), 0, "Esc pausa, nao pede o menu (D-102)")
	if not need_method(m, "get_pause_menu"):
		_adopt(got)
		return
	var pause_menu: Node = m.call(&"get_pause_menu") as Node
	if pause_menu == null or not need_method(pause_menu, "press_quit") or not need_method(pause_menu, "confirm_quit"):
		_adopt(got)
		return
	pause_menu.call(&"press_quit")
	assert_eq(got.size(), 0, "pedir para sair so abre a confirmacao")
	pause_menu.call(&"confirm_quit")
	assert_eq(got.size(), 1, "sair confirmado pede o menu")
	if got.size() >= 1 and got[0] != null:
		assert_eq(got[0].scene_file_path, MENU)
	_adopt(got)


func _reflexo_result(elo: String, state: String, dodged: int, hit: int, avg: float, seconds: float) -> Dictionary:
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return {}
	return mr.call(&"reflexo", elo, state, dodged, hit, avg, seconds) as Dictionary


func test_tela_de_resultado_do_reflexo() -> void:
	var r: Dictionary = _reflexo_result("grao_mestre", "time_up", 30, 10, 240.4, 300.0)
	if r.is_empty():
		return
	var s: Node = _nav(RESULT)
	if s == null:
		return
	if not need_method(s, "setup"):
		s.free()
		return
	s.call(&"setup", r)
	add_child_autofree(s)
	await wait_physics_frames(2)
	var buttons: Array[Button] = []
	var texts: Array[String] = []
	_collect(s, buttons, texts)
	var all: String = "\n".join(texts)
	var rating: String = str(r.get("rating"))
	assert_true(all.contains(str(ELO_NAMES.get(rating, "?"))), "mostra o elo obtido (%s)" % rating)
	assert_true(all.contains("75%"), "mostra a taxa de desvio em %%: %s" % all)
	var re: RegEx = RegEx.new()
	re.compile("\\b240\\s?ms\\b")
	assert_not_null(re.search(all.to_lower()), "mostra a reacao media como \"240 ms\": %s" % all)
	var got: Array[Node] = _capture(s)
	if _press(s, "Jogar de novo"):
		assert_eq(got.size(), 1)
		if got.size() == 1 and got[0] != null:
			assert_eq(got[0].scene_file_path, SCENE, "Jogar de novo reabre o Reflexo")
			if got[0].has_method(&"get_elo"):
				assert_eq(str(got[0].call(&"get_elo")), "grao_mestre")
	_adopt(got)
