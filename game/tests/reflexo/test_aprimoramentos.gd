extends "res://tests/_support/contract_test.gd"
## D-060/D-067/D-068: aprimoramentos no modo Reflexo. A partida e dividida em turnos de 30 s
## (round_seconds); no fim de cada 2 turnos (offer_every_rounds, ou seja a cada 1 minuto) o jogo
## pausa e oferece 3 cartas sorteadas (res://data/aprimoramentos.tres): melhorias diretas de
## velocidade (move_speed), recarga (cooldown_mult em Q, E, R, D e F) e vida (max_hits_bonus:
## acertos extras no Reflexo, curando o mesmo tanto). Sem oferta no inicio nem por desvios.
## Contrato completo: tests/CONTRATO_aprimoramentos.md.

const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const DATA: String = "res://data/aprimoramentos.tres"
const REFLEXO_DATA: String = "res://data/reflexo.tres"
const ELOS_DATA: String = "res://data/elos.tres"
const KIT: String = "res://data/kit_jogavel.tres"
const FLOW: String = "res://src/ui/flow.gd"
const RESULT: String = "res://src/ui/resultado.tscn"
const MATCH_RESULT: String = "res://src/core/match_result.gd"

## Lista branca de atributos (contrato): os antigos continuam, mais cooldown_mult e max_hits_bonus.
const STATS: PackedStringArray = [
	"move_speed", "flash_cooldown", "flash_distance", "q_cooldown", "q_dash_distance",
	"heal_amount", "heal_cooldown", "heal_speed_bonus", "heal_speed_seconds",
	"body_radius", "shield_hits", "warn_bonus_seconds", "cooldown_mult", "max_hits_bonus",
]
## Atributos do kit cuja base e o campo de mesmo nome em kit_jogavel.tres.
const KIT_STATS: PackedStringArray = [
	"flash_cooldown", "flash_distance", "q_cooldown", "q_dash_distance",
	"heal_amount", "heal_cooldown", "heal_speed_bonus", "heal_speed_seconds",
]
const CATEGORIES: PackedStringArray = ["velocidade", "recarga", "vida"]
## D-067: as 9 cartas. id -> [categoria, raridade, nome, stat, op, valor, numero do titulo].
const CARDS: Dictionary = {
	"velocidade_comum": ["velocidade", "comum", "+15% Velocidade de movimento", "move_speed", "mul", 1.15, "15%"],
	"velocidade_rara": ["velocidade", "rara", "+25% Velocidade de movimento", "move_speed", "mul", 1.25, "25%"],
	"velocidade_epica": ["velocidade", "épica", "+35% Velocidade de movimento", "move_speed", "mul", 1.35, "35%"],
	"recarga_comum": ["recarga", "comum", "-20% Recarga das habilidades", "cooldown_mult", "mul", 0.8, "20%"],
	"recarga_rara": ["recarga", "rara", "-30% Recarga das habilidades", "cooldown_mult", "mul", 0.7, "30%"],
	"recarga_epica": ["recarga", "épica", "-40% Recarga das habilidades", "cooldown_mult", "mul", 0.6, "40%"],
	"vida_comum": ["vida", "comum", "+1 Vida (acertos)", "max_hits_bonus", "add", 1.0, "1"],
	"vida_rara": ["vida", "rara", "+2 Vida (acertos)", "max_hits_bonus", "add", 2.0, "2"],
	"vida_epica": ["vida", "épica", "+3 Vida (acertos)", "max_hits_bonus", "add", 3.0, "3"],
}
## D-013: nada de nomes do LoL (termos claramente da Riot/LoL, em minusculas).
const BANNED_WORDS: PackedStringArray = [
	"vayne", "tumble", "rolamento", "aram", "hextech", "riot", "summoner", "invocador",
	"fantasma", "exaustão", "exaustao", "incendiar", "golpear", "zhonya", "nashor", "barão",
	"runaan", "kraken", "guinsoo", "rabadon", "ghost", "ignite", "smite",
]
const MODE_METHODS: PackedStringArray = [
	"get_player", "get_stats", "get_clock", "get_state", "fire_skill", "get_active_skills",
	"get_result", "get_result_screen",
	"is_choosing_augment", "get_augment_offer", "choose_augment", "open_augment_offer",
	"get_chosen_augments", "get_augment_stacks", "get_augment_overlay",
	"get_round", "get_round_time_left", "get_max_hits",
]
const PLAYER_METHODS: PackedStringArray = [
	"get_stat", "apply_augment", "get_shield_charges",
	"command_move", "cast_flash", "cast_q", "cast_r", "cast_heal", "current_move_speed",
	"cooldown_duration", "cooldown_remaining", "take_hit", "get_hits_taken",
]
const SLOTS: PackedStringArray = ["q", "e", "r", "d", "f"]
const ROUND_LABEL: String = "RoundLabel"
const ICON: String = "Icone"
const EPS: float = 0.001
const RESOLVE_MARGIN: float = 2.0
## Turno curto para os testes de cadencia (override round_seconds).
const SHORT_ROUND: float = 1.0
## Turno longo para isolar outras coisas da cadencia.
const NO_ROUND: float = 1000.0
## Centro de circulo que erra o jogador parado na origem (raio do circulo << 8 m).
const MISS_TARGET: Vector3 = Vector3(8, 0, 0)
const MISS_FROM: Vector3 = Vector3(12, 0, 0)
## Janela minima do CONTRATO_ui_escala.md.
const SMALL_WINDOW: Vector2 = Vector2(1280.0, 720.0)
const MIN_BUTTON_SCREEN_HEIGHT: float = 36.0
const MIN_FONT_SCREEN_PX: float = 12.0
const UI_EPS: float = 1.0


func before_each() -> void:
	super()
	Log.clear_buffer()


# --- helpers: dados ------------------------------------------------------------

func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _frame_s() -> float:
	return 1.0 / _tps()


func _data() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("contrato: falta %s" % DATA)
		return null
	var r: Resource = load(DATA)
	if r == null:
		fail_test("contrato: %s nao carregou" % DATA)
	return r


func _augs() -> Array[Resource]:
	var out: Array[Resource] = []
	var d: Resource = _data()
	if d == null or not need_prop(d, "augments"):
		return out
	for v: Variant in d.get("augments") as Array:
		var r: Resource = v as Resource
		if r != null:
			out.append(r)
	return out


func _aug(id: String) -> Resource:
	for a: Resource in _augs():
		if str(a.get("id")) == id:
			return a
	fail_test("contrato: aprimoramento %s nao existe nos dados" % id)
	return null


func _effects(a: Resource) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if a == null or not need_prop(a, "effects"):
		return out
	for v: Variant in a.get("effects") as Array:
		if v is Dictionary:
			out.append(v as Dictionary)
	return out


## Primeiro aprimoramento dos dados que mexe em `stat` (ou null, falhando).
func _aug_with(stat: String) -> Resource:
	for a: Resource in _augs():
		for e: Dictionary in _effects(a):
			if str(e.get("stat")) == stat:
				return a
	fail_test("contrato: nenhum aprimoramento mexe em %s" % stat)
	return null


func _category(id: String) -> String:
	var a: Resource = _aug(id)
	if a == null or not need_prop(a, "category"):
		return ""
	return str(a.get("category"))


## Soma dos add de `stat` numa carta (vida: acertos extras).
func _add_of(id: String, stat: String) -> float:
	var t: float = 0.0
	for e: Dictionary in _effects(_aug(id)):
		if str(e.get("stat")) == stat and str(e.get("op")) == "add":
			t += float(e.get("value"))
	return t


func _norm(s: String) -> String:
	return s.replace("−", "-").strip_edges()


func _entry(path: String, elo: String) -> Resource:
	if not ResourceLoader.exists(path):
		fail_test("contrato: falta %s" % path)
		return null
	var r: Resource = load(path)
	for v: Variant in r.get("entries") as Array:
		var e: Resource = v as Resource
		if e != null and str(e.get("elo")) == elo:
			return e
	fail_test("contrato: %s sem o elo %s" % [path, elo])
	return null


func _rp(elo: String, field: String) -> float:
	var e: Resource = _entry(REFLEXO_DATA, elo)
	return num(e, field) if e != null else NAN


## Base esperada de cada atributo. O kit e lido do DISCO (sem cache).
func _base(stat: String, elo: String) -> float:
	match stat:
		"move_speed":
			var e: Resource = _entry(ELOS_DATA, elo)
			return num(e, "player_move_speed") if e != null else NAN
		"body_radius":
			return Player.BODY_RADIUS
		"shield_hits", "warn_bonus_seconds", "max_hits_bonus":
			return 0.0
		"cooldown_mult":
			return 1.0
	var kit: Resource = ResourceLoader.load(KIT, "", ResourceLoader.CACHE_MODE_IGNORE)
	return num(kit, stat)


## Recarga base de um slot (sem cooldown_mult), lida do disco.
func _slot_base(slot: String) -> float:
	var kit: Resource = ResourceLoader.load(KIT, "", ResourceLoader.CACHE_MODE_IGNORE)
	match slot:
		"q":
			return num(kit, "q_cooldown")
		"e":
			## D-092: no Reflexo o E e o dash, com recarga propria (antes: e_cooldown, da Lanca).
			return num(kit, "e_dash_cooldown")
		"r":
			return num(kit, "r_cooldown")
		"d":
			return num(kit, "flash_cooldown")
		"f":
			return num(kit, "heal_cooldown")
	return NAN


## Formula do contrato: (base + soma dos add) * produto dos mul.
func _expected(base: float, stat: String, applied: Array[Resource]) -> float:
	var add: float = 0.0
	var mul: float = 1.0
	for a: Resource in applied:
		for e: Dictionary in _effects(a):
			if str(e.get("stat")) != stat:
				continue
			if str(e.get("op")) == "add":
				add += float(e.get("value"))
			elif str(e.get("op")) == "mul":
				mul *= float(e.get("value"))
	return (base + add) * mul


func _round_seconds() -> float:
	var d: Resource = _data()
	return num(d, "round_seconds") if d != null else NAN


func _every_rounds() -> int:
	var d: Resource = _data()
	return int(num(d, "offer_every_rounds")) if d != null else 2


# --- helpers: modo -------------------------------------------------------------

func _build(cfg: Dictionary) -> Node:
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not need_method(root, "scenario_setup") or not need_prop(root, "auto_navigate"):
		root.free()
		return null
	root.set("auto_navigate", false)
	var full: Dictionary = {"spawn": "manual", "player_pos": [0, 0, 0], "augments": "manual", "seed": 1}
	full.merge(cfg, true)
	root.call(&"scenario_setup", full)
	return root


## Modo Reflexo na arvore. Padrao: spawn manual, ofertas manuais, semente 1.
func _mode(cfg: Dictionary) -> Node:
	var root: Node = _build(cfg)
	if root == null:
		return null
	add_child_autofree(root)
	for meth: String in MODE_METHODS:
		if not need_method(root, meth):
			return null
	await wait_physics_frames(2)
	return root


func _player(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in PLAYER_METHODS:
		if not need_method(p, meth):
			return null
	return p


func _stat(p: Node, stat: String) -> float:
	return float(p.call(&"get_stat", stat))


func _stats(m: Node) -> Dictionary:
	return m.call(&"get_stats") as Dictionary


func _offer(m: Node) -> Array[String]:
	var out: Array[String] = []
	for v: Variant in m.call(&"get_augment_offer") as Array:
		out.append(str(v))
	return out


func _chosen(m: Node) -> Array[String]:
	var out: Array[String] = []
	for v: Variant in m.call(&"get_chosen_augments") as Array:
		out.append(str(v))
	return out


func _choosing(m: Node) -> bool:
	return bool(m.call(&"is_choosing_augment"))


func _open(m: Node) -> bool:
	return bool(m.call(&"open_augment_offer"))


func _choose(m: Node, i: int) -> bool:
	return bool(m.call(&"choose_augment", i))


## Indice da carta da categoria `cat` na oferta aberta (-1 se nao tem).
func _card_of(m: Node, cat: String) -> int:
	var offer: Array[String] = _offer(m)
	for i: int in offer.size():
		if _category(offer[i]) == cat:
			return i
	return -1


func _clock(m: Node) -> Object:
	return m.call(&"get_clock") as Object


func _clock_s(m: Node) -> float:
	var c: Object = _clock(m)
	return float(c.get("elapsed")) if c != null else NAN


## Adianta o relogio da partida ate `t` s (se ainda nao chegou).
func _advance_to(m: Node, t: float) -> void:
	var c: Object = _clock(m)
	var d: float = t - _clock_s(m)
	if c != null and d > 0.0:
		c.call(&"tick", d)


func _round(m: Node) -> int:
	return int(m.call(&"get_round"))


func _round_left(m: Node) -> float:
	return float(m.call(&"get_round_time_left"))


func _max_hits(m: Node) -> int:
	return int(m.call(&"get_max_hits"))


func _resolved(m: Node) -> int:
	var s: Dictionary = _stats(m)
	return int(s.get("dodged", 0)) + int(s.get("hit", 0)) + int(s.get("blocked", 0))


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(2)


func _overlay_buttons(m: Node) -> Array[Button]:
	var out: Array[Button] = []
	var o: Control = m.call(&"get_augment_overlay") as Control
	if o == null:
		return out
	_collect_buttons(o, out)
	return out


func _collect_buttons(n: Node, out: Array[Button]) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is Button:
		out.append(n as Button)
	for c: Node in n.get_children():
		_collect_buttons(c, out)


## Texto da carta: texto do botao + Labels dentro dele.
func _card_text(n: Node) -> String:
	var t: String = ""
	if n is Button:
		t += (n as Button).text + " "
	elif n is Label:
		t += (n as Label).text + " "
	elif n is RichTextLabel:
		t += (n as RichTextLabel).get_parsed_text() + " "
	for c: Node in n.get_children():
		t += _card_text(c)
	return t


func _overlay_visible(m: Node) -> bool:
	var o: Control = m.call(&"get_augment_overlay") as Control
	return o != null and o.is_inside_tree() and o.is_visible_in_tree()


func _offered() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in Log.find("augment", "offered"):
		out.append(e.get("data", {}) as Dictionary)
	return out


func _fire_misses(m: Node, n: int) -> void:
	for i: int in n:
		m.call(&"fire_skill", "circle", MISS_FROM, MISS_TARGET)


func _fire_hits(m: Node, n: int) -> void:
	for i: int in n:
		m.call(&"fire_skill", "circle", Vector3(5, 0, 0), Vector3.ZERO)


func _wait_resolved(m: Node, n: int, elo: String) -> void:
	await wait_until(func() -> bool: return _resolved(m) >= n, _rp(elo, "circle_warn") + RESOLVE_MARGIN)
	await wait_physics_frames(2)


# --- dados -----------------------------------------------------------------------

func test_dados_turnos_de_30s_oferta_a_cada_2_turnos_e_3_cartas() -> void:
	var d: Resource = _data()
	if d == null:
		return
	assert_almost_eq(num(d, "round_seconds"), 30.0, EPS, "D-068: turnos de 30 s")
	assert_eq(int(num(d, "offer_every_rounds")), 2, "D-068: oferta a cada 2 turnos (1 minuto)")
	assert_eq(int(num(d, "offer_count")), 3, "3 cartas por oferta")


func test_dados_tem_exatamente_as_9_cartas_da_d067() -> void:
	var augs: Array[Resource] = _augs()
	assert_eq(augs.size(), CARDS.size(), "D-067: 3 categorias x 3 raridades = 9 cartas (as especiais sairam)")
	var seen: Dictionary = {}
	for a: Resource in augs:
		for f: String in ["id", "name", "description", "rarity", "category", "effects", "max_stacks"]:
			if not need_prop(a, f):
				return
		var id: String = str(a.get("id"))
		assert_false(seen.has(id), "id unico: %s" % id)
		seen[id] = true
		if not CARDS.has(id):
			fail_test("D-067: carta fora da tabela do contrato: %s" % id)
			continue
		var want: Array = CARDS[id]
		assert_eq(str(a.get("category")), str(want[0]), "%s: categoria" % id)
		assert_eq(str(a.get("rarity")), str(want[1]), "%s: raridade" % id)
		assert_eq(_norm(str(a.get("name"))), str(want[2]), "D-067: titulo de %s = o efeito com o numero" % id)
		var desc: String = str(a.get("description")).strip_edges()
		assert_ne(desc, "", "%s: descricao nao vazia" % id)
		assert_true(desc.contains(str(want[6])), "%s: descricao com o numero %s (\"%s\")" % [id, want[6], desc])
		var low: String = str(a.get("name")).to_lower() + " " + desc.to_lower()
		for w: String in BANNED_WORDS:
			assert_false(low.contains(w), "D-013: %s usa termo do LoL (%s)" % [id, w])
		assert_gte(int(a.get("max_stacks")), 2, "%s: empilha (max_stacks >= 2)" % id)
		var effs: Array[Dictionary] = _effects(a)
		assert_eq(effs.size(), 1, "%s: um efeito so" % id)
		if effs.size() == 1:
			assert_eq(str(effs[0].get("stat")), str(want[3]), "%s: atributo" % id)
			assert_eq(str(effs[0].get("op")), str(want[4]), "%s: op" % id)
			assert_almost_eq(float(effs[0].get("value", NAN)), float(want[5]), EPS, "%s: valor" % id)
	for id: String in CARDS:
		assert_true(seen.has(id), "D-067: falta a carta %s" % id)


func test_empilhado_ao_maximo_recarga_continua_positiva() -> void:
	var stacked: Array[Resource] = []
	for a: Resource in _augs():
		for i: int in maxi(int(a.get("max_stacks")), 1):
			stacked.append(a)
	var v: float = _expected(1.0, "cooldown_mult", stacked)
	assert_gt(v, 0.0, "todas as recargas empilhadas ao maximo deixam cooldown_mult > 0 (%.4f)" % v)


# --- API do jogador ----------------------------------------------------------------

func test_get_stat_comeca_na_base() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	for s: String in STATS:
		assert_almost_eq(_stat(p, s), _base(s, "ouro"), EPS, "base de %s" % s)


func test_cada_aprimoramento_aplica_a_formula_e_acumula() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var applied: Array[Resource] = []
	var augs: Array[Resource] = _augs()
	var order: Array[Resource] = augs.duplicate()
	for a: Resource in augs:
		if int(a.get("max_stacks")) >= 2:
			order.append(a)
	for a: Resource in order:
		p.call(&"apply_augment", a)
		applied.append(a)
		for s: String in STATS:
			var want: float = _expected(_base(s, "ouro"), s, applied)
			assert_almost_eq(_stat(p, s), want, EPS,
				"depois de %s: %s = (base + add) * mul" % [str(a.get("id")), s])


func test_aprimoramento_nao_altera_o_kit_compartilhado() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	for a: Resource in _augs():
		p.call(&"apply_augment", a)
	var kit_mem: Resource = load(KIT)
	for s: String in KIT_STATS:
		assert_almost_eq(num(kit_mem, s), _base(s, "ouro"), EPS, "kit_jogavel.tres em memoria intacto (%s)" % s)
	## D-105: a recarga do E do Kiting e a do escudo (os campos da Lanca podem sair).
	for s: String in ["e_shield_cooldown", "r_cooldown"]:
		var disk: Resource = ResourceLoader.load(KIT, "", ResourceLoader.CACHE_MODE_IGNORE)
		assert_almost_eq(num(kit_mem, s), num(disk, s), EPS, "kit_jogavel.tres em memoria intacto (%s)" % s)
	var m2: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m2 == null:
		return
	var p2: Node3D = _player(m2)
	if p2 == null:
		return
	for s: String in STATS:
		assert_almost_eq(_stat(p2, s), _base(s, "ouro"), EPS, "outro jogador comeca da base (%s)" % s)


func test_move_speed_muda_a_velocidade_real() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	p.call(&"apply_augment", _aug_with("move_speed"))
	var v: float = _stat(p, "move_speed")
	assert_gt(v, _base("move_speed", "ouro"), "move_speed aumentou")
	assert_almost_eq(float(p.call(&"current_move_speed")), v, EPS, "current_move_speed usa o atributo")
	var start: Vector3 = p.global_position
	p.call(&"command_move", start + Vector3(30, 0, 0))
	var frames: int = 30
	await wait_physics_frames(frames)
	var walked: float = p.global_position.distance_to(start)
	assert_almost_eq(walked, v * frames * _frame_s(), v * 2.0 * _frame_s(), "anda na velocidade nova")


## D-067: cooldown_mult vale para todas as habilidades (Q, E, R, D e F) e para os casts reais.
func test_recarga_vale_para_q_e_r_d_f() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var a: Resource = _aug("recarga_rara")
	if a == null:
		return
	p.call(&"apply_augment", a)
	p.call(&"apply_augment", a)
	var mult: float = _stat(p, "cooldown_mult")
	assert_almost_eq(mult, 0.49, EPS, "duas recargas -30%% acumulam (0,7 x 0,7)")
	for slot: String in SLOTS:
		assert_almost_eq(float(p.call(&"cooldown_duration", slot)), _slot_base(slot) * mult, EPS,
			"D-067: recarga cheia de %s = base x cooldown_mult" % slot)
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 5))
	p.call(&"cast_r")
	p.call(&"cast_flash", p.global_position + Vector3(2, 0, 0))
	p.call(&"cast_heal")
	for slot: String in ["q", "r", "d", "f"]:
		assert_almost_eq(float(p.call(&"cooldown_remaining", slot)), _slot_base(slot) * mult, 2.0 * _frame_s(),
			"cast real de %s entra na recarga nova" % slot)


# --- vida (D-067) ------------------------------------------------------------------

## Abre uma oferta manual e escolhe a carta de vida; devolve os acertos extras dela (ou -1).
func _pick_vida(m: Node) -> int:
	if not _open(m):
		fail_test("open_augment_offer falhou")
		return -1
	var i: int = _card_of(m, "vida")
	if i < 0:
		fail_test("D-067: a oferta (%s) nao trouxe carta de vida (categorias distintas)" % [_offer(m)])
		return -1
	var id: String = _offer(m)[i]
	_choose(m, i)
	return roundi(_add_of(id, "max_hits_bonus"))


func test_vida_aumenta_o_limite_de_acertos() -> void:
	var elo: String = "ouro"
	var base_hits: int = 2
	var m: Node = await _mode({"elo": elo, "max_hits": base_hits})
	if m == null:
		return
	assert_eq(_max_hits(m), base_hits, "get_max_hits() = max_hits sem aprimoramento")
	var b: int = _pick_vida(m)
	if b < 1:
		return
	assert_eq(_max_hits(m), base_hits + b, "D-067: limite sobe %d" % b)
	## Aguenta base + b - 1 acertos reais sem acabar.
	var survive: int = base_hits + b - 1
	_fire_hits(m, survive)
	await _wait_resolved(m, survive, elo)
	assert_eq(int(_stats(m).get("hit", -1)), survive, "%d acertos" % survive)
	assert_eq(str(m.call(&"get_state")), "running", "D-067: %d acertos com limite %d nao encerram" % [survive, base_hits + b])
	_fire_hits(m, 1)
	await _wait_resolved(m, survive + 1, elo)
	assert_eq(str(m.call(&"get_state")), "max_hits", "o acerto seguinte encerra no limite novo")


func _health_bar(p: Node) -> Node:
	for n: Node in p.find_children("*", "", true, false):
		if n.has_method(&"get_fill_ratio"):
			return n
	return null


func _labels_text(n: Node) -> String:
	var t: String = ""
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return t
	if n is Label:
		t += (n as Label).text + "\n"
	for c: Node in n.get_children():
		t += _labels_text(c)
	return t


func test_vida_cura_na_hora_e_a_barra_reflete() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var limit0: int = _max_hits(m)
	var max0: float = float(p.get("max_hp"))
	var dmg: float = max0 / float(limit0)
	_fire_hits(m, 1)
	await _wait_resolved(m, 1, elo)
	assert_almost_eq(float(p.get("hp")), max0 - dmg, EPS, "um acerto tira max_hp / max_hits")
	var b: int = _pick_vida(m)
	if b < 1:
		return
	var limit: int = limit0 + b
	assert_almost_eq(float(p.get("max_hp")), max0 + b * dmg, EPS, "D-067: vida maxima sobe %d acertos" % b)
	assert_almost_eq(float(p.get("hp")), max0 - dmg + b * dmg, EPS, "D-067: cura o mesmo tanto na hora")
	await wait_physics_frames(2)
	var bar: Node = _health_bar(p)
	if bar == null:
		fail_test("barra de vida do heroi nao encontrada")
	else:
		assert_almost_eq(float(bar.call(&"get_fill_ratio")), float(limit - 1) / float(limit), EPS,
			"barra = (limite - acertos) / limite")
	assert_true(_labels_text(m).contains("Acertos 1/%d" % limit), "HUD mostra Acertos 1/%d" % limit)
	## O dano por acerto nao muda: mais um acerto tira dmg.
	_fire_hits(m, 1)
	await _wait_resolved(m, 2, elo)
	assert_almost_eq(float(p.get("hp")), max0 - 2.0 * dmg + b * dmg, EPS, "dano por acerto continua o mesmo")


# --- ofertas: cartas ----------------------------------------------------------------

func test_escolher_aplica_no_jogador_e_retoma() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	assert_false(_choosing(m), "manual: sem oferta sozinha")
	assert_false(_choose(m, 0), "sem oferta: choose devolve false")
	assert_true(_open(m), "open_augment_offer abre")
	assert_false(_open(m), "ja ha oferta aberta")
	var offer: Array[String] = _offer(m)
	if offer.size() < 3:
		fail_test("oferta com menos de 3 cartas")
		return
	assert_false(_choose(m, 3), "indice invalido")
	assert_false(_choose(m, -1), "indice invalido")
	assert_true(_choosing(m), "indice invalido nao fecha a oferta")
	assert_true(_choose(m, 1), "escolhe a carta 1")
	assert_false(_choosing(m), "fecha a oferta")
	assert_eq(_offer(m).size(), 0, "sem oferta aberta")
	assert_eq(PackedStringArray(_chosen(m)), PackedStringArray([offer[1]]))
	assert_eq(int(m.call(&"get_augment_stacks", offer[1])), 1)
	var a: Resource = _aug(offer[1])
	var applied: Array[Resource] = [a]
	for s: String in STATS:
		assert_almost_eq(_stat(p, s), _expected(_base(s, "ouro"), s, applied), EPS, "efeito de %s em %s" % [offer[1], s])
	var ev: Array[Dictionary] = Log.find("augment", "chosen")
	assert_eq(ev.size(), 1, "log augment/chosen")
	if ev.size() == 1:
		var d: Dictionary = ev[0].get("data", {}) as Dictionary
		assert_eq(str(d.get("id", "")), offer[1])
		assert_eq(int(d.get("index", -1)), 1)
		assert_eq(int(d.get("stacks", -1)), 1)


func test_ofertas_nunca_trazem_aprimoramento_no_maximo_e_variam_a_categoria() -> void:
	var m: Node = await _mode({"elo": "ouro", "seed": 3})
	if m == null:
		return
	var total: int = 0
	for a: Resource in _augs():
		total += int(a.get("max_stacks"))
	if total == 0:
		return
	var stacks: Dictionary = {}
	var picks: int = 0
	var guard: int = total + 10
	while guard > 0 and _open(m):
		guard -= 1
		var offer: Array[String] = _offer(m)
		var available: int = 0
		var cats_available: Dictionary = {}
		for a: Resource in _augs():
			if int(stacks.get(str(a.get("id")), 0)) < int(a.get("max_stacks")):
				available += 1
				cats_available[str(a.get("category"))] = true
		assert_eq(offer.size(), mini(3, available), "oferta = min(3, disponiveis)")
		var seen: Dictionary = {}
		var cats: Dictionary = {}
		for id: String in offer:
			assert_false(seen.has(id), "cartas distintas")
			seen[id] = true
			cats[_category(id)] = true
			var a: Resource = _aug(id)
			if a != null:
				assert_lt(int(stacks.get(id, 0)), int(a.get("max_stacks")), "nunca oferece %s no maximo" % id)
		assert_eq(cats.size(), mini(offer.size(), cats_available.size()),
			"D-067: o maximo de categorias diferentes na oferta %s" % [offer])
		## Escolhe sempre a ultima carta para esgotar categorias de forma desigual.
		var k: int = offer.size() - 1
		if not _choose(m, k):
			fail_test("choose_augment falhou com oferta aberta")
			return
		stacks[offer[k]] = int(stacks.get(offer[k], 0)) + 1
		assert_eq(int(m.call(&"get_augment_stacks", offer[k])), int(stacks[offer[k]]), "get_augment_stacks")
		picks += 1
	assert_eq(picks, total, "da para escolher ate esgotar todos os max_stacks")
	assert_false(_open(m), "tudo no maximo: nao abre oferta")
	assert_false(_choosing(m))


func test_com_tudo_disponivel_uma_carta_de_cada_categoria() -> void:
	for s: int in range(1, 13):
		var m: Node = await _mode({"elo": "ouro", "seed": s})
		if m == null:
			return
		_open(m)
		var cats: Dictionary = {}
		for id: String in _offer(m):
			cats[_category(id)] = true
		assert_eq(cats.size(), 3, "D-067: semente %d -> velocidade, recarga e vida na mesma oferta (%s)" % [s, _offer(m)])


func test_oferta_e_deterministica_pela_semente() -> void:
	var a: Node = await _mode({"elo": "ouro", "seed": 42})
	var b: Node = await _mode({"elo": "ouro", "seed": 42})
	if a == null or b == null:
		return
	for rnd: int in 3:
		assert_true(_open(a) and _open(b))
		assert_eq(PackedStringArray(_offer(a)), PackedStringArray(_offer(b)), "mesma semente, mesma oferta (rodada %d)" % rnd)
		_choose(a, rnd % 3)
		_choose(b, rnd % 3)
	var firsts: Dictionary = {}
	for s: int in range(1, 9):
		var m: Node = await _mode({"elo": "ouro", "seed": s})
		if m == null:
			return
		_open(m)
		firsts[",".join(PackedStringArray(_offer(m)))] = true
	assert_gte(firsts.size(), 2, "sementes diferentes sorteiam ofertas diferentes")


func test_teclas_1_2_3_escolhem_a_carta() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	await _key(KEY_1)
	assert_eq(_chosen(m).size(), 0, "fora da oferta a tecla 1 nao faz nada")
	_open(m)
	var o1: Array[String] = _offer(m)
	await _key(KEY_2)
	assert_false(_choosing(m), "tecla 2 escolhe")
	_open(m)
	var o2: Array[String] = _offer(m)
	await _key(KEY_3)
	_open(m)
	var o3: Array[String] = _offer(m)
	await _key(KEY_1)
	if o1.size() < 3 or o2.size() < 3 or o3.size() < 1:
		fail_test("ofertas incompletas")
		return
	assert_eq(PackedStringArray(_chosen(m)), PackedStringArray([o1[1], o2[2], o3[0]]), "1/2/3 = cartas 0/1/2")


func test_clique_na_carta_escolhe() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	_open(m)
	await wait_physics_frames(2)
	var offer: Array[String] = _offer(m)
	var buttons: Array[Button] = _overlay_buttons(m)
	assert_eq(buttons.size(), offer.size(), "um Button por carta")
	if buttons.size() < 3 or offer.size() < 3:
		return
	buttons[2].pressed.emit()
	await wait_physics_frames(2)
	assert_eq(PackedStringArray(_chosen(m)), PackedStringArray([offer[2]]), "clicar na terceira carta escolhe ela")
	assert_false(_choosing(m))
	assert_false(_overlay_visible(m), "a camada some depois da escolha")


func test_cartas_mostram_titulo_com_numero_e_descricao() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	assert_false(_overlay_visible(m), "sem oferta, sem camada")
	_open(m)
	await wait_physics_frames(2)
	assert_true(_overlay_visible(m), "camada visivel na oferta")
	var o: Control = m.call(&"get_augment_overlay") as Control
	if o != null:
		assert_true(m.is_ancestor_of(o), "a camada fica dentro do modo")
	var offer: Array[String] = _offer(m)
	var buttons: Array[Button] = _overlay_buttons(m)
	if buttons.size() != offer.size():
		fail_test("um Button por carta (%d botoes, %d cartas)" % [buttons.size(), offer.size()])
		return
	for i: int in offer.size():
		var a: Resource = _aug(offer[i])
		if a == null:
			continue
		var text: String = _norm(_card_text(buttons[i]))
		assert_true(text.contains(_norm(str(a.get("name")))), "carta %d mostra o titulo %s" % [i, a.get("name")])
		if CARDS.has(offer[i]):
			assert_true(text.contains(str((CARDS[offer[i]] as Array)[2])), "D-067: titulo com o numero (%s)" % offer[i])
		assert_true(text.contains(_norm(str(a.get("description")))), "carta %d mostra a descricao" % i)


## Assinatura (conteudo, cor) do icone de uma carta.
func _icon_sig(icon: Node) -> Dictionary:
	var ci: CanvasItem = icon as CanvasItem
	var color: Color = ci.modulate * ci.self_modulate if ci != null else Color.WHITE
	var content: String = ""
	if icon is Label:
		content = (icon as Label).text.strip_edges()
		color *= (icon as Label).get_theme_color(&"font_color")
	elif icon is TextureRect:
		var tex: Texture2D = (icon as TextureRect).texture
		content = (tex.resource_path if tex.resource_path != "" else str(tex.get_instance_id())) if tex != null else ""
	return {"content": content, "color": color}


func test_cartas_tem_icone_da_categoria() -> void:
	var m: Node = await _mode({"elo": "ouro", "seed": 5})
	if m == null:
		return
	var by_cat: Dictionary = {}
	for rnd: int in 2:
		_open(m)
		await wait_physics_frames(2)
		var offer: Array[String] = _offer(m)
		var buttons: Array[Button] = _overlay_buttons(m)
		if buttons.size() != offer.size():
			fail_test("um Button por carta")
			return
		for i: int in offer.size():
			var icon: Node = buttons[i].find_child(ICON, true, false)
			if icon == null:
				fail_test("D-067: a carta %s precisa de um filho \"%s\" (TextureRect ou Label)" % [offer[i], ICON])
				return
			assert_true(icon is Label or icon is TextureRect, "Icone e Label ou TextureRect")
			assert_true((icon as CanvasItem).is_visible_in_tree(), "icone visivel (%s)" % offer[i])
			var sig: Dictionary = _icon_sig(icon)
			assert_ne(str(sig["content"]), "", "icone com conteudo (%s)" % offer[i])
			var cat: String = _category(offer[i])
			if by_cat.has(cat):
				var prev: Dictionary = by_cat[cat]
				assert_eq(str(sig["content"]), str(prev["content"]), "mesma categoria, mesmo icone (%s)" % cat)
				assert_true((sig["color"] as Color).is_equal_approx(prev["color"] as Color), "mesma categoria, mesma cor (%s)" % cat)
			else:
				by_cat[cat] = sig
		_choose(m, 0)
	assert_eq(by_cat.size(), 3, "as 3 categorias apareceram")
	var cats: Array = by_cat.keys()
	for i: int in cats.size():
		for j: int in range(i + 1, cats.size()):
			var a: Dictionary = by_cat[cats[i]]
			var b: Dictionary = by_cat[cats[j]]
			assert_ne(str(a["content"]), str(b["content"]), "D-067: icones diferentes (%s x %s)" % [cats[i], cats[j]])
			assert_false((a["color"] as Color).is_equal_approx(b["color"] as Color), "D-067: cores diferentes (%s x %s)" % [cats[i], cats[j]])


# --- pausa durante a escolha ------------------------------------------------------

func test_escolha_congela_relogio_habilidades_jogador_e_lancamento() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo, "spawn": "auto", "spawn_interval": 0.5, "max_hits": 100000})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	m.call(&"fire_skill", "circle", Vector3(5, 0, 0), Vector3.ZERO)
	p.call(&"cast_flash", p.global_position + Vector3(0, 0, 1))
	p.call(&"command_move", Vector3(-15, 0, 0))
	await wait_physics_frames(3)
	var e0: float = _clock_s(m)
	var pos0: Vector3 = p.global_position
	var cd0: float = float(p.call(&"cooldown_remaining", "d"))
	var fired0: int = int(_stats(m).get("fired", 0))
	var res0: int = _resolved(m)
	var active0: int = (m.call(&"get_active_skills") as Array).size()
	var left0: float = _round_left(m)
	assert_true(_open(m))
	await wait_physics_frames(int((_rp(elo, "circle_warn") + 1.0) * _tps()))
	assert_almost_eq(_clock_s(m), e0, 1e-6, "D-060/D-008: o relogio nao conta a escolha")
	assert_almost_eq(_round_left(m), left0, 1e-6, "D-068: o turno nao anda durante a escolha")
	assert_true(p.global_position.distance_to(pos0) < 1e-4, "jogador parado durante a escolha")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "d")), cd0, 1e-6, "recargas congeladas")
	assert_eq(int(_stats(m).get("fired", 0)), fired0, "lancamento automatico congelado")
	assert_eq(_resolved(m), res0, "aviso em andamento nao avanca nem resolve")
	assert_eq((m.call(&"get_active_skills") as Array).size(), active0, "habilidades seguem ativas")
	assert_false(get_tree().paused, "a pausa e do modo, nao da SceneTree")
	_choose(m, 0)
	await wait_physics_frames(5)
	assert_gt(_clock_s(m), e0, "relogio volta a andar")
	assert_gt(p.global_position.distance_to(pos0), 0.01, "jogador volta a andar")


func test_reacao_nao_conta_o_tempo_da_escolha() -> void:
	var elo: String = "ferro"
	var m: Node = await _mode({"elo": elo})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	m.call(&"fire_skill", "circle", Vector3(6, 0, 0), Vector3.ZERO)
	var k1: int = 3
	await wait_physics_frames(k1)
	assert_true(_open(m))
	var paused_frames: int = int(_tps())
	await wait_physics_frames(paused_frames)
	_choose(m, 0)
	var k2: int = 2
	await wait_physics_frames(k2)
	p.call(&"command_move", Vector3(-(_rp(elo, "circle_radius") + 2.0), 0, 0))
	await wait_until(func() -> bool: return _resolved(m) >= 1, _rp(elo, "circle_warn") + RESOLVE_MARGIN)
	await wait_physics_frames(2)
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("dodged", -1)), 1, "desviou depois da escolha")
	var r: float = float(s.get("avg_reaction_ms", -1.0))
	var frame_ms: float = 1000.0 * _frame_s()
	assert_between(r, (k1 + k2 - 2) * frame_ms, (k1 + k2 + 2) * frame_ms,
		"D-060: reacao (%.1f ms) sem os %d frames da escolha" % [r, paused_frames])


# --- turnos e cadencia (D-068) ------------------------------------------------------

func test_sem_oferta_no_inicio_e_comeca_no_turno_1() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "auto", "spawn": "auto"})
	if m == null:
		return
	await wait_physics_frames(10)
	assert_false(_choosing(m), "D-068: nada de oferta no inicio da partida")
	assert_eq(Log.find("augment", "offered").size(), 0, "sem augment/offered no inicio")
	assert_eq(_round(m), 1, "turno 1")
	assert_almost_eq(_round_left(m), _round_seconds() - _clock_s(m), 2.0 * _frame_s(), "contagem regressiva do turno")
	assert_gt(_clock_s(m), 0.0, "o jogo comeca andando")


func test_menu_abre_o_reflexo_sem_oferta_no_turno_1() -> void:
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return
	var n: Node = flow.call(&"build_mode", "reflexo", "ouro") as Node
	if n == null:
		fail_test("Flow.build_mode(reflexo) devolveu null")
		return
	n.set("auto_navigate", false)
	add_child_autofree(n)
	await wait_physics_frames(5)
	for meth: String in ["is_choosing_augment", "get_round"]:
		if not need_method(n, meth):
			return
	assert_false(_choosing(n), "D-068: padrao (auto) nao oferece no inicio")
	assert_eq(_round(n), 1, "turno 1")


func test_fim_do_turno_1_sem_oferta_e_turno_2_comeca() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "auto", "round_seconds": SHORT_ROUND, "max_hits": 100000})
	if m == null:
		return
	await wait_until(func() -> bool: return _round(m) >= 2 or _choosing(m), SHORT_ROUND + RESOLVE_MARGIN)
	assert_eq(_round(m), 2, "turno 2 depois de %.1f s" % SHORT_ROUND)
	assert_false(_choosing(m), "D-068: fim do turno 1 nao oferece (so a cada 2 turnos)")
	assert_almost_eq(_clock_s(m), SHORT_ROUND, 3.0 * _frame_s(), "virou no fim do turno")
	assert_almost_eq(_round_left(m), SHORT_ROUND - (_clock_s(m) - SHORT_ROUND), 2.0 * _frame_s(), "contagem reinicia")


func test_oferta_no_fim_do_turno_2_pausa_e_turno_sobe_depois_da_escolha() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "auto", "round_seconds": SHORT_ROUND,
		"spawn": "auto", "spawn_interval": 0.3, "max_hits": 100000})
	if m == null:
		return
	var at: float = SHORT_ROUND * _every_rounds()
	await wait_until(func() -> bool: return _choosing(m), at + RESOLVE_MARGIN)
	assert_true(_choosing(m), "D-068: oferta no fim do turno %d" % _every_rounds())
	assert_almost_eq(_clock_s(m), at, 2.0 * _frame_s(), "oferta quando o relogio chega a %.1f s" % at)
	assert_eq(_round(m), _every_rounds(), "durante a escolha o turno continua %d" % _every_rounds())
	assert_almost_eq(_round_left(m), 0.0, 2.0 * _frame_s(), "turno acabado durante a escolha")
	var offer: Array[String] = _offer(m)
	assert_eq(offer.size(), 3, "3 cartas")
	var fired0: int = int(_stats(m).get("fired", -1))
	var c0: float = _clock_s(m)
	await wait_physics_frames(int(1.0 * _tps()))
	assert_true(_choosing(m), "a oferta espera a escolha")
	assert_almost_eq(_clock_s(m), c0, 1e-6, "relogio parado durante a escolha")
	assert_eq(int(_stats(m).get("fired", -1)), fired0, "nada e lancado durante a escolha")
	assert_false(get_tree().paused, "a pausa e do modo, nao da SceneTree")
	var ev: Array[Dictionary] = _offered()
	assert_eq(ev.size(), 1, "uma oferta so")
	if ev.size() == 1:
		var logged: Array[String] = []
		for v: Variant in ev[0].get("ids", []) as Array:
			logged.append(str(v))
		assert_eq(PackedStringArray(logged), PackedStringArray(offer), "offered.ids = a oferta")
		assert_almost_eq(float(ev[0].get("at_s", -1.0)), at, 2.0 * _frame_s(), "offered.at_s")
		assert_eq(str(ev[0].get("reason", "")), "round", "offered.reason = round")
		assert_eq(int(ev[0].get("round", -1)), _every_rounds(), "offered.round = turno que terminou")
	_choose(m, 0)
	assert_eq(_round(m), _every_rounds() + 1, "D-068: o turno sobe depois da escolha")
	assert_almost_eq(_round_left(m), SHORT_ROUND, 2.0 * _frame_s(), "turno novo cheio")
	await wait_physics_frames(5)
	assert_gt(_clock_s(m), c0, "relogio volta a andar")


func test_oferta_aos_60s_com_os_dados() -> void:
	var rs: float = _round_seconds()
	if is_nan(rs):
		return
	var at: float = rs * _every_rounds()
	assert_almost_eq(at, 60.0, EPS, "D-068: carta a cada 1 minuto")
	var m: Node = await _mode({"elo": "ouro", "augments": "auto", "max_hits": 100000})
	if m == null:
		return
	_advance_to(m, rs - 0.2)
	await wait_physics_frames(int(0.5 * _tps()))
	assert_false(_choosing(m), "sem oferta aos %.0f s" % rs)
	assert_eq(_round(m), 2, "turno 2 aos %.0f s" % rs)
	_advance_to(m, at - 0.2)
	await wait_physics_frames(2)
	assert_false(_choosing(m), "sem oferta antes de %.0f s" % at)
	await wait_until(func() -> bool: return _choosing(m), 1.5)
	assert_true(_choosing(m), "oferta aos %.0f s" % at)
	assert_almost_eq(_clock_s(m), at, 2.0 * _frame_s())


func test_no_maximo_4_ofertas_em_5_minutos() -> void:
	var rs: float = _round_seconds()
	if is_nan(rs):
		return
	var m: Node = await _mode({"elo": "ouro", "augments": "auto", "max_hits": 100000})
	if m == null:
		return
	var step: float = rs * _every_rounds()
	var t: float = step
	var guard: int = 20
	while _clock_s(m) < Rules.MAX_MATCH_SECONDS - EPS and str(m.call(&"get_state")) == "running" and guard > 0:
		guard -= 1
		_advance_to(m, minf(t, Rules.MAX_MATCH_SECONDS) - 0.1)
		await wait_until(func() -> bool: return _choosing(m) or str(m.call(&"get_state")) != "running", 1.0)
		if _choosing(m):
			_choose(m, 0)
		t += step
	await wait_physics_frames(3)
	assert_eq(str(m.call(&"get_state")), "time_up", "a partida acaba no tempo")
	var ats: Array[float] = []
	for d: Dictionary in _offered():
		ats.append(float(d.get("at_s", -1.0)))
	assert_eq(ats.size(), 4, "D-068: 5 min = 10 turnos e no maximo 4 ofertas (%s)" % [ats])
	for i: int in mini(ats.size(), 4):
		assert_almost_eq(ats[i], step * (i + 1), 2.0 * _frame_s(), "oferta %d aos %.0f s" % [i + 1, step * (i + 1)])


func test_desvios_nao_abrem_oferta() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "augments": "auto", "round_seconds": NO_ROUND, "max_hits": 100000})
	if m == null:
		return
	_fire_misses(m, 12)
	await _wait_resolved(m, 12, elo)
	assert_eq(int(_stats(m).get("dodged", -1)), 12, "12 desvios")
	assert_false(_choosing(m), "D-068: desvios nao abrem oferta")
	assert_eq(Log.find("augment", "offered").size(), 0, "sem augment/offered")


func test_manual_e_off_nao_oferecem_no_fim_do_turno() -> void:
	for setting: String in ["manual", "off"]:
		Log.clear_buffer()
		var m: Node = await _mode({"elo": "ouro", "augments": setting, "round_seconds": SHORT_ROUND * 0.5, "max_hits": 100000})
		if m == null:
			return
		await wait_until(func() -> bool: return _round(m) >= 4, SHORT_ROUND * 2.0 + RESOLVE_MARGIN)
		assert_gte(_round(m), 4, "%s: os turnos andam" % setting)
		assert_false(_choosing(m), "%s: nada abre sozinho" % setting)
		assert_eq(Log.find("augment", "offered").size(), 0, "%s: sem augment/offered" % setting)
		if setting == "off":
			assert_false(_open(m), "off: open_augment_offer devolve false")
		else:
			var r: int = _round(m)
			assert_true(_open(m), "manual: open_augment_offer abre")
			var ev: Array[Dictionary] = _offered()
			if ev.size() == 1:
				assert_eq(str(ev[0].get("reason", "")), "manual", "reason = manual")
				assert_eq(int(ev[0].get("round", -1)), r, "round = turno atual")
			_choose(m, 0)
			assert_eq(_round(m), r, "oferta manual nao muda o turno")


func _round_label(m: Node) -> Label:
	var l: Label = m.find_child(ROUND_LABEL, true, false) as Label
	if l == null:
		fail_test("D-068: falta o Label \"%s\" com o turno e a contagem regressiva" % ROUND_LABEL)
	return l


func _shows_seconds(text: String, left: float) -> bool:
	var s: int = ceili(left - EPS)
	return text.contains(str(s)) or text.contains(str(s + 1))


func test_contagem_regressiva_do_turno_na_tela() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "auto", "max_hits": 100000})
	if m == null:
		return
	var l: Label = _round_label(m)
	if l == null:
		return
	await wait_physics_frames(2)
	assert_true(l.is_visible_in_tree(), "turno visivel")
	assert_eq(l.mouse_filter, Control.MOUSE_FILTER_IGNORE, "nao pega mouse")
	var t0: String = l.text
	assert_true(t0.contains("Turno 1"), "mostra Turno 1 (\"%s\")" % t0)
	assert_true(_shows_seconds(t0, _round_left(m)), "mostra os segundos que faltam (\"%s\", %.1f)" % [t0, _round_left(m)])
	await wait_physics_frames(int(2.2 * _tps()))
	var t1: String = l.text
	assert_ne(t1, t0, "a contagem atualiza")
	assert_true(_shows_seconds(t1, _round_left(m)), "contagem atualizada (\"%s\", %.1f)" % [t1, _round_left(m)])
	_advance_to(m, _round_seconds() + 0.5)
	await wait_physics_frames(int(1.2 * _tps()))
	assert_true(l.text.contains("Turno 2"), "mostra Turno 2 depois do fim do turno 1 (\"%s\")" % l.text)
	var view: Dictionary = _view(SMALL_WINDOW)
	assert_gte(float(l.get_theme_font_size(&"font_size")) * float(view["scale"]), MIN_FONT_SCREEN_PX, "fonte legivel em 1280x720")


func test_ofertas_por_turno_deterministicas_pela_semente() -> void:
	var seqs: Array[String] = []
	for run: int in 2:
		var m: Node = await _mode({"elo": "ouro", "augments": "auto", "round_seconds": SHORT_ROUND * 0.5,
			"max_hits": 100000, "seed": 77})
		if m == null:
			return
		var seq: PackedStringArray = PackedStringArray()
		for rnd: int in 3:
			await wait_until(func() -> bool: return _choosing(m), SHORT_ROUND * 2.0 + RESOLVE_MARGIN)
			assert_true(_choosing(m), "run %d: oferta %d" % [run, rnd])
			seq.append(",".join(PackedStringArray(_offer(m))))
			_choose(m, rnd % 3)
		seqs.append("|".join(seq))
	assert_eq(seqs[0], seqs[1], "mesma semente + mesmas escolhas = mesmas ofertas por turno")


# --- partida nova e resultado --------------------------------------------------------

func test_partida_nova_comeca_sem_aprimoramentos() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	for i: int in 2:
		_open(m)
		_choose(m, 0)
	assert_eq(_chosen(m).size(), 2)
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return
	var n: Node = flow.call(&"build_mode", "reflexo", "ouro", {"augments": "manual"}) as Node
	if n == null:
		fail_test("Flow.build_mode(reflexo) devolveu null")
		return
	n.set("auto_navigate", false)
	add_child_autofree(n)
	await wait_physics_frames(2)
	assert_eq((n.call(&"get_chosen_augments") as Array).size(), 0, "partida nova sem aprimoramentos")
	if need_method(n, "get_round"):
		assert_eq(_round(n), 1, "partida nova no turno 1")
	var p: Node3D = _player(n)
	if p == null:
		return
	for s: String in STATS:
		assert_almost_eq(_stat(p, s), _base(s, "ouro"), EPS, "partida nova: %s na base" % s)


func _augment_names(ids: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids:
		var a: Resource = _aug(id)
		if a != null:
			out.append(str(a.get("name")))
	return out


func _all_text(n: Node) -> String:
	var t: String = ""
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return t
	if n is Label:
		t += (n as Label).text + "\n"
	elif n is Button:
		t += (n as Button).text + "\n"
	elif n is RichTextLabel:
		t += (n as RichTextLabel).get_parsed_text() + "\n"
	for c: Node in n.get_children():
		t += _all_text(c)
	return t


func test_resultado_lista_os_aprimoramentos_escolhidos() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	for i: int in 3:
		_open(m)
		_choose(m, i)
	var ids: Array[String] = _chosen(m)
	assert_eq(ids.size(), 3)
	var clock: Object = m.call(&"get_clock") as Object
	clock.call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(3)
	var r: Dictionary = m.call(&"get_result") as Dictionary
	var got: Array[String] = []
	for v: Variant in r.get("augments", []) as Array:
		got.append(str(v))
	assert_eq(PackedStringArray(got), PackedStringArray(ids), "result.augments = ids escolhidos, na ordem")
	var screen: Node = m.call(&"get_result_screen") as Node
	if screen == null:
		fail_test("sem tela de resultado")
		return
	var text: String = _all_text(screen)
	for nm: String in _augment_names(ids):
		assert_true(text.contains(nm), "a tela de resultado mostra %s" % nm)


# --- legibilidade em 1280x720 (mesma conta do CONTRATO_ui_escala.md) ---------------------

func _view(win: Vector2) -> Dictionary:
	var mode: String = str(ProjectSettings.get_setting("display/window/stretch/mode", "disabled"))
	var base: Vector2 = Vector2(
		float(ProjectSettings.get_setting("display/window/size/viewport_width", 1152)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 648)))
	if mode == "disabled":
		return {"logical": win, "scale": 1.0}
	var s: float = minf(win.x / base.x, win.y / base.y)
	return {"logical": win / s, "scale": s}


func _viewport(logical: Vector2) -> SubViewport:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(roundi(logical.x), roundi(logical.y))
	vp.own_world_3d = true
	add_child_autofree(vp)
	return vp


## Confere textos e botoes visiveis de `root` na area logica; devolve quantos conferiu.
func _check_readable(root: Node, view: Dictionary, what: String) -> int:
	var logical: Vector2 = view["logical"]
	var scale: float = view["scale"]
	var area: Rect2 = Rect2(Vector2.ZERO, logical).grow(UI_EPS)
	var items: Array[Control] = []
	_collect_items(root, items)
	var rects: Array[Rect2] = []
	for c: Control in items:
		var r: Rect2 = c.get_global_rect()
		assert_true(area.encloses(r), "%s: \"%s\" dentro da tela em 1280x720 (%s)" % [what, _txt(c), r])
		var font: float = float(c.get_theme_font_size(&"font_size")) * scale
		assert_gte(font, MIN_FONT_SCREEN_PX, "%s: fonte de \"%s\" legivel em 1280x720" % [what, _txt(c)])
		if c is Button:
			assert_gte(r.size.y * scale, MIN_BUTTON_SCREEN_HEIGHT, "%s: botao alto o bastante" % what)
			for o: Rect2 in rects:
				assert_false(o.grow(-UI_EPS).intersects(r.grow(-UI_EPS)), "%s: cartas sem sobreposicao" % what)
			rects.append(r)
	return items.size()


func _collect_items(n: Node, out: Array[Control]) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is Button or n is Label:
		var c: Control = n as Control
		if c.size.x > 0.0 and c.size.y > 0.0 and _txt(c).strip_edges() != "" or c is Button:
			out.append(c)
	for ch: Node in n.get_children():
		_collect_items(ch, out)


func _txt(c: Control) -> String:
	if c is Button:
		return (c as Button).text.left(40)
	if c is Label:
		return (c as Label).text.left(40)
	return ""


func test_cartas_legiveis_em_1280x720() -> void:
	var view: Dictionary = _view(SMALL_WINDOW)
	var vp: SubViewport = _viewport(view["logical"])
	var m: Node = _build({"elo": "ouro"})
	if m == null:
		return
	vp.add_child(m)
	for meth: String in MODE_METHODS:
		if not need_method(m, meth):
			return
	await wait_physics_frames(2)
	_open(m)
	for i: int in 3:
		await get_tree().process_frame
	var o: Control = m.call(&"get_augment_overlay") as Control
	if o == null:
		fail_test("contrato: get_augment_overlay() nulo durante a oferta")
		return
	var n: int = _check_readable(o, view, "cartas")
	assert_gte(n, 3, "cartas conferidas")


func test_resultado_com_aprimoramentos_cabe_em_1280x720() -> void:
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return
	var r: Dictionary = mr.call(&"reflexo", "grao_mestre", "time_up", 34, 6, 312.0, 300.0) as Dictionary
	var rs: float = _round_seconds()
	if is_nan(rs):
		return
	## D-068: partida cheia = ceil(300 / 30) = 10 turnos; ofertas no fim de cada 2, menos o ultimo (4).
	var rounds: int = int(ceil(Rules.MAX_MATCH_SECONDS / rs - EPS))
	var offers: int = (rounds - 1) / _every_rounds()
	assert_eq(offers, 4, "4 ofertas numa partida cheia")
	var augs: Array[Resource] = _augs()
	augs.sort_custom(func(a: Resource, b: Resource) -> bool: return str(a.get("name")).length() > str(b.get("name")).length())
	var ids: Array[String] = []
	for i: int in mini(offers, augs.size()):
		ids.append(str(augs[i].get("id")))
	r["augments"] = ids
	var view: Dictionary = _view(SMALL_WINDOW)
	var vp: SubViewport = _viewport(view["logical"])
	var packed: PackedScene = need_scene(RESULT)
	if packed == null:
		return
	var s: Node = packed.instantiate()
	s.set("auto_navigate", false)
	s.call(&"setup", r)
	vp.add_child(s)
	for i: int in 3:
		await get_tree().process_frame
	var text: String = _all_text(s)
	for nm: String in _augment_names(ids):
		assert_true(text.contains(nm), "resultado mostra %s" % nm)
	_check_readable(s, view, "resultado")
