extends "res://tests/_support/contract_test.gd"
## D-060/D-066: aprimoramentos no modo Reflexo. No inicio, a cada 30 s (offer_interval_seconds)
## e a cada 10 desvios (offer_every_dodges) o jogo pausa e oferece 3 aprimoramentos sorteados (dados em res://data/aprimoramentos.tres); o jogador escolhe um
## (1/2/3, clique ou choose_augment). Os efeitos acumulam sobre atributos da heroina (lista
## branca, API do Player: get_stat/apply_augment) e a escolha nao conta para o relogio (D-008)
## nem para a reacao (D-051). Contrato completo: tests/CONTRATO_aprimoramentos.md.

const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const DATA: String = "res://data/aprimoramentos.tres"
const REFLEXO_DATA: String = "res://data/reflexo.tres"
const ELOS_DATA: String = "res://data/elos.tres"
const KIT: String = "res://data/kit_jogavel.tres"
const FLOW: String = "res://src/ui/flow.gd"
const RESULT: String = "res://src/ui/resultado.tscn"
const MATCH_RESULT: String = "res://src/core/match_result.gd"

## Lista branca de atributos (contrato).
const STATS: PackedStringArray = [
	"move_speed", "flash_cooldown", "flash_distance", "q_cooldown", "q_dash_distance",
	"heal_amount", "heal_cooldown", "heal_speed_bonus", "heal_speed_seconds",
	"body_radius", "shield_hits", "warn_bonus_seconds",
]
## Atributos do kit cuja base e o campo de mesmo nome em kit_jogavel.tres.
const KIT_STATS: PackedStringArray = [
	"flash_cooldown", "flash_distance", "q_cooldown", "q_dash_distance",
	"heal_amount", "heal_cooldown", "heal_speed_bonus", "heal_speed_seconds",
]
## Atributos que ajudam a desviar quando DIMINUEM; os outros ajudam quando aumentam.
const LOWER_IS_BETTER: PackedStringArray = ["flash_cooldown", "q_cooldown", "heal_cooldown", "body_radius"]
## Exemplos de D-060 que o conjunto precisa cobrir (o par do Curar vale qualquer um).
const REQUIRED_STATS: PackedStringArray = [
	"move_speed", "flash_cooldown", "q_dash_distance", "shield_hits",
	"warn_bonus_seconds", "q_cooldown", "body_radius",
]
## D-013: nada de nomes do LoL (termos claramente da Riot/LoL, em minusculas).
const BANNED_WORDS: PackedStringArray = [
	"vayne", "tumble", "rolamento", "aram", "hextech", "riot", "summoner", "invocador",
	"fantasma", "exaustão", "exaustao", "incendiar", "golpear", "zhonya", "nashor", "barão",
	"dragão ancião", "runaan", "kraken", "guinsoo", "rabadon", "ghost", "ignite", "smite",
]
const MODE_METHODS: PackedStringArray = [
	"get_player", "get_stats", "get_clock", "get_state", "fire_skill", "get_active_skills",
	"get_result", "get_result_screen",
	"is_choosing_augment", "get_augment_offer", "choose_augment", "open_augment_offer",
	"get_chosen_augments", "get_augment_stacks", "get_augment_overlay",
]
const PLAYER_METHODS: PackedStringArray = [
	"get_stat", "apply_augment", "get_shield_charges",
	"command_move", "cast_flash", "cast_q", "cast_heal", "current_move_speed",
	"cooldown_duration", "cooldown_remaining", "take_hit", "get_hits_taken",
]
const EPS: float = 0.001
const RESOLVE_MARGIN: float = 2.0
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


## Base esperada de cada atributo. O kit e lido do DISCO (sem cache): se alguem alterou o
## recurso compartilhado em memoria, a base continua a do arquivo.
func _base(stat: String, elo: String) -> float:
	if stat == "move_speed":
		var e: Resource = _entry(ELOS_DATA, elo)
		return num(e, "player_move_speed") if e != null else NAN
	if stat == "body_radius":
		return Player.BODY_RADIUS
	if stat == "shield_hits" or stat == "warn_bonus_seconds":
		return 0.0
	var kit: Resource = ResourceLoader.load(KIT, "", ResourceLoader.CACHE_MODE_IGNORE)
	return num(kit, stat)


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


func _clock_s(m: Node) -> float:
	var c: Object = m.call(&"get_clock") as Object
	return float(c.get("elapsed")) if c != null else NAN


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


# --- dados -----------------------------------------------------------------------

func test_dados_tem_intervalo_de_30s_10_desvios_e_ofertas_de_3() -> void:
	var d: Resource = _data()
	if d == null:
		return
	assert_almost_eq(num(d, "offer_interval_seconds"), 30.0, EPS, "D-066: oferta a cada 30 s")
	if need_prop(d, "offer_every_dodges"):
		assert_eq(int(num(d, "offer_every_dodges")), 10, "D-066: oferta a cada 10 desvios")
	assert_eq(int(num(d, "offer_count")), 3, "D-060: 3 aprimoramentos por oferta")


func test_dados_tem_ao_menos_12_aprimoramentos_validos() -> void:
	var augs: Array[Resource] = _augs()
	assert_gte(augs.size(), 12, "D-060: conjunto de ~12 aprimoramentos")
	var ids: Dictionary = {}
	var names: Dictionary = {}
	var stackable: int = 0
	for a: Resource in augs:
		for f: String in ["id", "name", "description", "effects", "max_stacks"]:
			if not need_prop(a, f):
				return
		var id: String = str(a.get("id"))
		var nm: String = str(a.get("name")).strip_edges()
		assert_ne(id, "", "id nao vazio")
		assert_false(ids.has(id), "id unico: %s" % id)
		ids[id] = true
		assert_ne(nm, "", "%s: nome nao vazio" % id)
		assert_false(names.has(nm), "nome unico: %s" % nm)
		names[nm] = true
		assert_ne(str(a.get("description")).strip_edges(), "", "%s: descricao nao vazia" % id)
		var low: String = nm.to_lower() + " " + str(a.get("description")).to_lower()
		for w: String in BANNED_WORDS:
			assert_false(low.contains(w), "D-013: %s usa termo do LoL (%s)" % [id, w])
		var ms: int = int(a.get("max_stacks"))
		assert_gte(ms, 1, "%s: max_stacks >= 1" % id)
		if ms >= 2:
			stackable += 1
		var effs: Array[Dictionary] = _effects(a)
		assert_gt(effs.size(), 0, "%s: tem efeitos" % id)
		for e: Dictionary in effs:
			var stat: String = str(e.get("stat"))
			var op: String = str(e.get("op"))
			var v: float = float(e.get("value", NAN))
			assert_true(STATS.has(stat), "%s: atributo %s fora da lista branca" % [id, stat])
			assert_true(op == "add" or op == "mul", "%s: op %s (add|mul)" % [id, op])
			assert_false(is_nan(v) or is_inf(v), "%s: valor numerico" % id)
			if op == "mul":
				assert_gt(v, 0.0, "%s: mul > 0" % id)
			var lower: bool = LOWER_IS_BETTER.has(stat)
			var improves: bool
			if op == "add":
				improves = v < 0.0 if lower else v > 0.0
			else:
				improves = v < 1.0 if lower else v > 1.0
			assert_true(improves, "D-060: %s melhora o desvio (%s %s %.3f)" % [id, stat, op, v])
	assert_gte(stackable, 3, "efeitos acumulam: pelo menos 3 aprimoramentos empilham")


func test_dados_cobrem_os_exemplos_de_d060() -> void:
	var seen: Dictionary = {}
	for a: Resource in _augs():
		for e: Dictionary in _effects(a):
			seen[str(e.get("stat"))] = true
	for s: String in REQUIRED_STATS:
		assert_true(seen.has(s), "D-060: algum aprimoramento mexe em %s" % s)
	assert_true(seen.has("heal_speed_bonus") or seen.has("heal_speed_seconds"),
		"D-060: Curar que tambem acelera")


func test_empilhado_ao_maximo_atributos_continuam_positivos() -> void:
	for a: Resource in _augs():
		var stacked: Array[Resource] = []
		for i: int in maxi(int(a.get("max_stacks")), 1):
			stacked.append(a)
		for e: Dictionary in _effects(a):
			var stat: String = str(e.get("stat"))
			if not LOWER_IS_BETTER.has(stat):
				continue
			var v: float = _expected(_base(stat, "ouro"), stat, stacked)
			assert_gt(v, 0.0, "%s no maximo deixa %s > 0 (%.3f)" % [str(a.get("id")), stat, v])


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
	assert_eq(int(p.call(&"get_shield_charges")), 0, "sem escudo no inicio")


func test_cada_aprimoramento_aplica_a_formula_e_acumula() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var applied: Array[Resource] = []
	var augs: Array[Resource] = _augs()
	## Todos uma vez, depois os empilhaveis de novo (acumula).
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


func test_cooldowns_do_flash_e_do_q_usam_o_atributo() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	p.call(&"apply_augment", _aug_with("flash_cooldown"))
	p.call(&"apply_augment", _aug_with("q_cooldown"))
	var fc: float = _stat(p, "flash_cooldown")
	var qc: float = _stat(p, "q_cooldown")
	assert_lt(fc, _base("flash_cooldown", "ouro"), "recarga do Flash menor")
	assert_lt(qc, _base("q_cooldown", "ouro"), "recarga do Q menor")
	assert_almost_eq(float(p.call(&"cooldown_duration", "d")), fc, EPS)
	assert_almost_eq(float(p.call(&"cooldown_duration", "q")), qc, EPS)
	p.call(&"cast_flash", p.global_position + Vector3(2, 0, 0))
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 5))
	assert_almost_eq(float(p.call(&"cooldown_remaining", "d")), fc, 2.0 * _frame_s(), "Flash entra na recarga nova")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "q")), qc, 2.0 * _frame_s(), "Q entra na recarga nova")


func test_q_percorre_a_distancia_do_atributo() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	p.call(&"apply_augment", _aug_with("q_dash_distance"))
	var d: float = _stat(p, "q_dash_distance")
	assert_gt(d, _base("q_dash_distance", "ouro"), "Deslize mais longo")
	var start: Vector3 = p.global_position
	p.call(&"cast_q", start + Vector3(20, 0, 0))
	await wait_physics_frames(int(_tps()))
	assert_almost_eq(p.global_position.distance_to(start), d, 0.05, "Q anda q_dash_distance")


func test_curar_acelera_com_o_bonus_do_atributo() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var a: Resource = null
	for s: String in ["heal_speed_bonus", "heal_speed_seconds"]:
		for x: Resource in _augs():
			for e: Dictionary in _effects(x):
				if str(e.get("stat")) == s and a == null:
					a = x
	if a == null:
		fail_test("contrato: nenhum aprimoramento de Curar que acelera")
		return
	p.call(&"apply_augment", a)
	p.call(&"cast_heal")
	var want: float = _stat(p, "move_speed") + _stat(p, "heal_speed_bonus")
	assert_almost_eq(float(p.call(&"current_move_speed")), want, EPS, "Curar: move_speed + heal_speed_bonus")


func test_escudo_no_jogador_bloqueia_um_acerto() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	if not p.has_signal(&"hit_blocked"):
		fail_test("contrato: o jogador precisa do sinal hit_blocked(kind)")
		return
	p.call(&"apply_augment", _aug_with("shield_hits"))
	var charges: int = int(p.call(&"get_shield_charges"))
	assert_gte(charges, 1, "escudo da carga na hora")
	var hits: Array[String] = []
	var blocks: Array[String] = []
	p.connect(&"hit_taken", func(_a: float, k: String) -> void: hits.append(k))
	p.connect(&"hit_blocked", func(k: String) -> void: blocks.append(k))
	var hp0: float = float(p.get("hp"))
	p.call(&"take_hit", 50.0, "teste", "ability")
	assert_eq(blocks.size(), 1, "hit_blocked emitido")
	assert_eq(hits.size(), 0, "bloqueio nao emite hit_taken")
	assert_eq(int(p.call(&"get_hits_taken")), 0, "bloqueio nao conta acerto")
	assert_almost_eq(float(p.get("hp")), hp0, EPS, "bloqueio nao tira vida")
	assert_eq(int(p.call(&"get_shield_charges")), charges - 1, "gasta uma carga")
	assert_gte(Log.find("combat", "hit_blocked").size(), 1, "log combat/hit_blocked")


# --- efeitos dentro do Reflexo -----------------------------------------------------

func test_escudo_no_reflexo_conta_bloqueio_e_nao_acerto() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "augments": "off", "max_hits": 1})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	var a: Resource = _aug_with("shield_hits")
	if a == null:
		return
	p.call(&"apply_augment", a)
	## Gasta as cargas extras ate sobrar exatamente uma.
	while int(p.call(&"get_shield_charges")) > 1:
		p.call(&"take_hit", 1.0, "teste", "ability")
	Log.clear_buffer()
	var hp0: float = float(p.get("hp"))
	var id: int = int(m.call(&"fire_skill", "circle", Vector3(5, 0, 0), Vector3.ZERO))
	await wait_until(func() -> bool: return _resolved(m) >= 1, _rp(elo, "circle_warn") + RESOLVE_MARGIN)
	await wait_physics_frames(2)
	var s: Dictionary = _stats(m)
	assert_eq(int(s.get("blocked", -1)), 1, "stats.blocked conta o bloqueio")
	assert_eq(int(s.get("hit", -1)), 0, "bloqueio nao e acerto")
	assert_eq(int(s.get("dodged", -1)), 0, "bloqueio nao e desvio")
	assert_eq(str(m.call(&"get_state")), "running", "bloqueio nao conta para max_hits")
	assert_almost_eq(float(p.get("hp")), hp0, EPS)
	assert_eq(Log.find("reflexo", "hit").size(), 0, "sem reflexo/hit")
	var ev: Array[Dictionary] = Log.find("reflexo", "blocked")
	assert_eq(ev.size(), 1, "log reflexo/blocked")
	if ev.size() == 1:
		var d: Dictionary = ev[0].get("data", {}) as Dictionary
		assert_eq(int(d.get("id", -1)), id)
		assert_eq(str(d.get("type", "")), "circle")
	assert_eq(int(p.call(&"get_shield_charges")), 0, "carga gasta")
	## Sem carga, o proximo e acerto normal (e encerra com max_hits = 1).
	m.call(&"fire_skill", "circle", Vector3(5, 0, 0), Vector3.ZERO)
	await wait_until(func() -> bool: return _resolved(m) >= 2, _rp(elo, "circle_warn") + RESOLVE_MARGIN)
	await wait_physics_frames(2)
	assert_eq(int(_stats(m).get("hit", -1)), 1, "sem escudo volta a acertar")


func _circle_at_edge(augmented: bool) -> Dictionary:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "augments": "off"})
	if m == null:
		return {}
	var p: Node3D = _player(m)
	if p == null:
		return {}
	var a: Resource = _aug_with("body_radius")
	if a == null:
		return {}
	var tmp: Array[Resource] = [a]
	var small: float = _expected(Player.BODY_RADIUS, "body_radius", tmp)
	if augmented:
		p.call(&"apply_augment", a)
		assert_almost_eq(_stat(p, "body_radius"), small, EPS)
	## Entre o alcance com o corpo normal e com o corpo menor.
	var x: float = _rp(elo, "circle_radius") + (small + Player.BODY_RADIUS) * 0.5
	m.call(&"fire_skill", "circle", Vector3(x + 5, 0, 0), Vector3(x, 0, 0))
	await wait_until(func() -> bool: return _resolved(m) >= 1, _rp(elo, "circle_warn") + RESOLVE_MARGIN)
	await wait_physics_frames(2)
	return _stats(m)


func test_corpo_menor_escapa_da_borda_do_circulo() -> void:
	var normal: Dictionary = await _circle_at_edge(false)
	var smaller: Dictionary = await _circle_at_edge(true)
	if normal.is_empty() or smaller.is_empty():
		return
	assert_eq(int(normal.get("hit", -1)), 1, "controle: corpo normal na borda toma acerto")
	assert_eq(int(smaller.get("dodged", -1)), 1, "D-060: corpo menor escapa (Reflexo usa get_stat(body_radius))")
	assert_eq(int(smaller.get("hit", -1)), 0)


func test_aviso_mais_longo_vale_para_os_tres_tipos() -> void:
	var elo: String = "ouro"
	var m: Node = await _mode({"elo": elo, "augments": "off"})
	if m == null:
		return
	var p: Node3D = _player(m)
	if p == null:
		return
	p.call(&"apply_augment", _aug_with("warn_bonus_seconds"))
	var bonus: float = _stat(p, "warn_bonus_seconds")
	assert_gt(bonus, 0.0, "aviso mais longo")
	if bonus < 2.0 * _frame_s():
		fail_test("bonus de aviso menor que 2 frames (%.3f s): impossivel de medir" % bonus)
		return
	var ids: Dictionary = {}
	ids["circle"] = int(m.call(&"fire_skill", "circle", Vector3(5, 0, 0), Vector3.ZERO))
	ids["skillshot"] = int(m.call(&"fire_skill", "skillshot", Vector3(-12, 0, 8), Vector3(12, 0, 8)))
	ids["dash"] = int(m.call(&"fire_skill", "dash", Vector3(-12, 0, -8), Vector3(12, 0, -8)))
	for type: String in ids:
		var found: bool = false
		for e: Dictionary in Log.find("reflexo", "warn"):
			var d: Dictionary = e.get("data", {}) as Dictionary
			if int(d.get("id", -1)) == int(ids[type]):
				found = true
				assert_almost_eq(float(d.get("warn_s", 0.0)), _rp(elo, type + "_warn") + bonus, EPS,
					"%s: warn_s = aviso do elo + warn_bonus_seconds" % type)
		assert_true(found, "reflexo/warn de %s" % type)
	## O circulo so detona depois do aviso aumentado.
	var mid: int = int(floor((_rp(elo, "circle_warn") + bonus * 0.5) * _tps()))
	await wait_physics_frames(mid)
	assert_eq(int(_stats(m).get("hit", -1)) + int(_stats(m).get("dodged", -1)), 0,
		"o circulo ainda nao detonou na metade do bonus")
	await wait_until(func() -> bool: return int(_stats(m).get("hit", 0)) >= 1, bonus + RESOLVE_MARGIN)
	assert_eq(int(_stats(m).get("hit", -1)), 1, "detona depois do aviso aumentado")


# --- ofertas -----------------------------------------------------------------------

func test_oferta_no_inicio_pausa_e_tem_3_distintos() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "auto", "spawn": "auto", "spawn_interval": 0.3})
	if m == null:
		return
	assert_true(_choosing(m), "D-060: oferta logo no inicio")
	var offer: Array[String] = _offer(m)
	assert_eq(offer.size(), 3, "3 cartas")
	var seen: Dictionary = {}
	for id: String in offer:
		assert_false(seen.has(id), "cartas distintas")
		seen[id] = true
		assert_not_null(_aug(id), "id da oferta existe nos dados")
	await wait_physics_frames(int(1.0 * _tps()))
	assert_true(_choosing(m), "a oferta espera a escolha")
	assert_eq(int(_stats(m).get("fired", -1)), 0, "nada e lancado durante a escolha")
	assert_almost_eq(_clock_s(m), 0.0, _frame_s() * 2.0, "relogio parado durante a escolha")
	assert_false(get_tree().paused, "a pausa e do modo, nao da SceneTree")
	var ev: Array[Dictionary] = Log.find("augment", "offered")
	assert_eq(ev.size(), 1, "log augment/offered")
	if ev.size() == 1:
		var d: Dictionary = ev[0].get("data", {}) as Dictionary
		var logged: Array[String] = []
		for v: Variant in d.get("ids", []) as Array:
			logged.append(str(v))
		assert_eq(PackedStringArray(logged), PackedStringArray(offer), "offered.ids = a oferta")
		assert_almost_eq(float(d.get("at_s", -1.0)), 0.0, _frame_s() * 2.0, "offered.at_s")


func test_menu_abre_o_reflexo_com_oferta_no_inicio() -> void:
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return
	var n: Node = flow.call(&"build_mode", "reflexo", "ouro") as Node
	if n == null:
		fail_test("Flow.build_mode(reflexo) devolveu null")
		return
	n.set("auto_navigate", false)
	add_child_autofree(n)
	await wait_physics_frames(3)
	if not need_method(n, "is_choosing_augment"):
		return
	assert_true(_choosing(n), "padrao (augments = auto): oferta no inicio")


func test_augments_off_nunca_oferece() -> void:
	var m: Node = await _mode({"elo": "ouro", "augments": "off"})
	if m == null:
		return
	await wait_physics_frames(10)
	assert_false(_choosing(m))
	assert_false(_open(m), "off: open_augment_offer devolve false")
	assert_eq(Log.find("augment", "offered").size(), 0)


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


func test_ofertas_nunca_trazem_aprimoramento_no_maximo() -> void:
	var m: Node = await _mode({"elo": "ouro", "seed": 3})
	if m == null:
		return
	var total: int = 0
	var count: int = 0
	for a: Resource in _augs():
		total += int(a.get("max_stacks"))
		count += 1
	if count == 0:
		return
	var stacks: Dictionary = {}
	var picks: int = 0
	var guard: int = total + 10
	while guard > 0 and _open(m):
		guard -= 1
		var offer: Array[String] = _offer(m)
		var available: int = 0
		for a: Resource in _augs():
			if int(stacks.get(str(a.get("id")), 0)) < int(a.get("max_stacks")):
				available += 1
		assert_eq(offer.size(), mini(3, available), "oferta = min(3, disponiveis)")
		var seen: Dictionary = {}
		for id: String in offer:
			assert_false(seen.has(id), "cartas distintas")
			seen[id] = true
			var a: Resource = _aug(id)
			if a != null:
				assert_lt(int(stacks.get(id, 0)), int(a.get("max_stacks")), "nunca oferece %s no maximo" % id)
		if not _choose(m, 0):
			fail_test("choose_augment(0) falhou com oferta aberta")
			return
		stacks[offer[0]] = int(stacks.get(offer[0], 0)) + 1
		assert_eq(int(m.call(&"get_augment_stacks", offer[0])), int(stacks[offer[0]]), "get_augment_stacks")
		picks += 1
	assert_eq(picks, total, "da para escolher ate esgotar todos os max_stacks")
	assert_false(_open(m), "tudo no maximo: nao abre oferta")
	assert_false(_choosing(m))
	assert_eq(_chosen(m).size(), total)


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


func test_cartas_mostram_nome_e_descricao() -> void:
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
		var text: String = _card_text(buttons[i])
		assert_true(text.contains(str(a.get("name"))), "carta %d mostra o nome" % i)
		assert_true(text.contains(str(a.get("description"))), "carta %d mostra a descricao" % i)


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
	assert_true(_open(m))
	await wait_physics_frames(int((_rp(elo, "circle_warn") + 1.0) * _tps()))
	assert_almost_eq(_clock_s(m), e0, 1e-6, "D-060/D-008: o relogio nao conta a escolha")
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


func test_ofertas_a_cada_intervalo_do_relogio() -> void:
	var interval: float = 1.0
	var m: Node = await _mode({"elo": "ouro", "augments": "auto", "augment_interval": interval, "max_hits": 100000})
	if m == null:
		return
	assert_true(_choosing(m), "oferta do inicio")
	_choose(m, 0)
	for n: int in [1, 2]:
		await wait_physics_frames(int((interval * 0.5) * _tps()))
		assert_false(_choosing(m), "sem oferta no meio do intervalo")
		await wait_until(func() -> bool: return _choosing(m), interval + RESOLVE_MARGIN)
		assert_true(_choosing(m), "oferta %d" % n)
		assert_almost_eq(_clock_s(m), interval * n, 2.0 * _frame_s(),
			"oferta quando o relogio chega a %d x intervalo" % n)
		await wait_physics_frames(int(0.5 * _tps()))
		_choose(m, 0)
	assert_eq(Log.find("augment", "offered").size(), 3)
	assert_eq(_chosen(m).size(), 3)


func test_oferta_no_intervalo_dos_dados() -> void:
	var d: Resource = _data()
	if d == null:
		return
	var interval: float = num(d, "offer_interval_seconds")
	assert_almost_eq(interval, 30.0, EPS, "D-066: intervalo de 30 s nos dados")
	var m: Node = await _mode({"elo": "ouro", "augments": "auto", "max_hits": 100000})
	if m == null:
		return
	_choose(m, 0)
	await wait_physics_frames(int((interval - 0.5) * _tps()))
	assert_false(_choosing(m), "sem oferta antes de %.0f s" % interval)
	await wait_until(func() -> bool: return _choosing(m), 1.5)
	assert_true(_choosing(m), "D-066: oferta aos %.0f s" % interval)
	assert_almost_eq(_clock_s(m), interval, 2.0 * _frame_s())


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
	var ids: Array[String] = []
	var augs: Array[Resource] = _augs()
	## Uma partida cheia so pelo tempo: inicio + uma a cada offer_interval_seconds antes do fim
	## (D-066: 30 s -> 10 ofertas); os nomes mais longos.
	var d: Resource = _data()
	if d == null:
		return
	var offers: int = int(ceil(Rules.MAX_MATCH_SECONDS / num(d, "offer_interval_seconds") - EPS))
	augs.sort_custom(func(a: Resource, b: Resource) -> bool: return str(a.get("name")).length() > str(b.get("name")).length())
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


# =====================================================================================
# D-066: aprimoramentos mais fortes e mais frequentes (oferta tambem a cada 10 desvios)
# =====================================================================================

## Minimo por escolha (um efeito, uma vez), medido como mudanca sobre a base do elo "ouro".
## Atributos fora destas tabelas (heal_speed_bonus, heal_speed_seconds) so seguem a direcao.
const MIN_MOVE_SPEED_MUL: float = 1.15
const MIN_MOVE_SPEED_ADD: float = 0.75
const MIN_ADD_UP: Dictionary = {
	"flash_distance": 1.5, "q_dash_distance": 1.0, "heal_amount": 60.0,
	"warn_bonus_seconds": 0.2, "shield_hits": 1.0,
}
## Razao maxima valor/base por escolha (atributos que ajudam quando diminuem).
const MAX_RATIO_DOWN: Dictionary = {
	"flash_cooldown": 0.7, "q_cooldown": 0.7, "heal_cooldown": 0.7, "body_radius": 0.75,
}
## Valor de D-066 usado se o campo faltar nos dados (o teste ja falha por isso).
const D066_EVERY_DODGES: int = 10
## Centro de circulo que erra o jogador parado na origem (raio do circulo << 8 m).
const MISS_TARGET: Vector3 = Vector3(8, 0, 0)
const MISS_FROM: Vector3 = Vector3(12, 0, 0)
## Intervalo de tempo longo para isolar as ofertas por desvio.
const NO_TIMER: float = 1000.0


func _every_dodges() -> int:
	var d: Resource = _data()
	if d == null or not need_prop(d, "offer_every_dodges"):
		return D066_EVERY_DODGES
	return int(num(d, "offer_every_dodges"))


func test_d066_cada_efeito_tem_magnitude_perceptivel() -> void:
	var checked: int = 0
	for a: Resource in _augs():
		var id: String = str(a.get("id"))
		for e: Dictionary in _effects(a):
			var stat: String = str(e.get("stat"))
			var op: String = str(e.get("op"))
			var v: float = float(e.get("value"))
			var base: float = _base(stat, "ouro")
			var after: float = base + v if op == "add" else base * v
			if MAX_RATIO_DOWN.has(stat):
				checked += 1
				var lim: float = float(MAX_RATIO_DOWN[stat])
				assert_true(base > 0.0 and after / base <= lim + EPS,
					"D-066: %s deixa %s em <= %.0f%% da base por escolha (%s %.3f: %.3f de %.3f)" % [id, stat, lim * 100.0, op, v, after, base])
			elif stat == "move_speed":
				checked += 1
				var ok: bool = (op == "mul" and v >= MIN_MOVE_SPEED_MUL - EPS) or (op == "add" and v >= MIN_MOVE_SPEED_ADD - EPS)
				assert_true(ok, "D-066: %s da >= +15%% (mul >= 1.15) ou >= +0.75 m/s em move_speed (%s %.3f)" % [id, op, v])
			elif MIN_ADD_UP.has(stat):
				checked += 1
				var need: float = float(MIN_ADD_UP[stat])
				assert_gte(after - base, need - EPS,
					"D-066: %s aumenta %s em >= %.2f por escolha (%s %.3f: +%.3f)" % [id, stat, need, op, v, after - base])
	assert_gt(checked, 0, "algum efeito conferido")


func test_d066_shield_hits_da_cargas_inteiras() -> void:
	for a: Resource in _augs():
		for e: Dictionary in _effects(a):
			if str(e.get("stat")) != "shield_hits":
				continue
			var v: float = float(e.get("value"))
			assert_eq(str(e.get("op")), "add", "%s: shield_hits e add" % str(a.get("id")))
			assert_almost_eq(v, roundf(v), EPS, "%s: cargas inteiras" % str(a.get("id")))


func _fire_misses(m: Node, n: int) -> void:
	for i: int in n:
		m.call(&"fire_skill", "circle", MISS_FROM, MISS_TARGET)


func _fire_hits(m: Node, n: int) -> void:
	for i: int in n:
		m.call(&"fire_skill", "circle", Vector3(5, 0, 0), Vector3.ZERO)


func _dodged(m: Node) -> int:
	return int(_stats(m).get("dodged", -1))


## Espera ate `n` desvios resolverem, mais 2 frames.
func _wait_dodged(m: Node, n: int, elo: String) -> void:
	await wait_until(func() -> bool: return _dodged(m) >= n, _rp(elo, "circle_warn") + RESOLVE_MARGIN)
	await wait_physics_frames(2)


func _offered_reasons() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in Log.find("augment", "offered"):
		out.append(str((e.get("data", {}) as Dictionary).get("reason", "")))
	return out


## Modo "auto" com a oferta do inicio ja escolhida; jogador parado na origem, spawn manual.
func _auto_after_start(elo: String, interval: float, seed_value: int = 1) -> Node:
	var m: Node = await _mode({"elo": elo, "augments": "auto", "augment_interval": interval,
		"max_hits": 100000, "seed": seed_value})
	if m == null:
		return null
	if not _choosing(m):
		fail_test("auto: oferta do inicio nao abriu")
		return null
	_choose(m, 0)
	return m


func test_d066_oferta_exatamente_no_decimo_desvio() -> void:
	var elo: String = "ouro"
	var n: int = _every_dodges()
	var m: Node = await _auto_after_start(elo, NO_TIMER)
	if m == null:
		return
	_fire_misses(m, n - 1)
	await _wait_dodged(m, n - 1, elo)
	assert_eq(_dodged(m), n - 1, "%d desvios" % (n - 1))
	assert_false(_choosing(m), "D-066: sem oferta com %d desvios" % (n - 1))
	assert_eq(Log.find("augment", "offered").size(), 1, "so a oferta do inicio ate aqui")
	_fire_misses(m, 1)
	await _wait_dodged(m, n, elo)
	assert_eq(_dodged(m), n)
	assert_true(_choosing(m), "D-066: oferta no %do desvio" % n)
	assert_eq(_offer(m).size(), 3, "3 cartas")
	var ev: Array[Dictionary] = Log.find("augment", "offered")
	assert_eq(ev.size(), 2, "inicio + desvios")
	if ev.size() == 2:
		var d: Dictionary = ev[1].get("data", {}) as Dictionary
		assert_eq(str(d.get("reason", "")), "dodges", "augment/offered.reason = dodges")
		assert_almost_eq(float(d.get("at_s", -1.0)), _clock_s(m), 2.0 * _frame_s(), "at_s = relogio da oferta")
		assert_eq(str((ev[0].get("data", {}) as Dictionary).get("reason", "")), "start", "reason da primeira = start")
	## A oferta por desvio pausa como as outras.
	var c0: float = _clock_s(m)
	await wait_physics_frames(10)
	assert_almost_eq(_clock_s(m), c0, 1e-6, "relogio parado na oferta por desvio")


func test_d066_acertos_nao_contam_como_desvio() -> void:
	var elo: String = "ouro"
	var n: int = _every_dodges()
	var m: Node = await _auto_after_start(elo, NO_TIMER)
	if m == null:
		return
	_fire_hits(m, n)
	await wait_until(func() -> bool: return int(_stats(m).get("hit", 0)) >= n, _rp(elo, "circle_warn") + RESOLVE_MARGIN)
	await wait_physics_frames(2)
	assert_eq(int(_stats(m).get("hit", -1)), n, "%d acertos" % n)
	assert_false(_choosing(m), "acertos nao abrem oferta por desvio")
	_fire_misses(m, n - 1)
	await _wait_dodged(m, n - 1, elo)
	assert_false(_choosing(m), "acertos nao somam no contador")
	_fire_misses(m, 1)
	await _wait_dodged(m, n, elo)
	assert_true(_choosing(m), "%d desvios abrem" % n)


func test_d066_contador_zera_e_sem_oferta_dupla() -> void:
	var elo: String = "ouro"
	var n: int = _every_dodges()
	var m: Node = await _auto_after_start(elo, NO_TIMER)
	if m == null:
		return
	## n + 2 desvios no mesmo frame: uma unica oferta; o excesso do frame e descartado.
	_fire_misses(m, n + 2)
	await _wait_dodged(m, n + 2, elo)
	assert_true(_choosing(m), "oferta pelos desvios")
	assert_eq(Log.find("augment", "offered").size(), 2, "D-066: nunca duas ofertas de uma vez")
	assert_false(_open(m), "ja ha oferta aberta")
	_choose(m, 0)
	await wait_physics_frames(5)
	assert_false(_choosing(m), "nada empilhado depois da escolha")
	assert_eq(Log.find("augment", "offered").size(), 2, "sem segunda oferta pendente")
	## Contador zerou ao abrir: n - 1 desvios novos nao abrem; o n-esimo abre.
	var base: int = _dodged(m)
	_fire_misses(m, n - 1)
	await _wait_dodged(m, base + n - 1, elo)
	assert_false(_choosing(m), "contador zera quando a oferta abre (%d desvios novos)" % (n - 1))
	_fire_misses(m, 1)
	await _wait_dodged(m, base + n, elo)
	assert_true(_choosing(m), "%d desvios depois da ultima oferta abrem a proxima" % n)
	assert_eq(Log.find("augment", "offered").size(), 3)


func test_d066_oferta_por_desvio_reinicia_o_relogio_das_ofertas() -> void:
	var elo: String = "ouro"
	var n: int = _every_dodges()
	var warn: float = _rp(elo, "circle_warn")
	var interval: float = warn + 1.0
	var m: Node = await _auto_after_start(elo, interval)
	if m == null:
		return
	_fire_misses(m, n)
	await _wait_dodged(m, n, elo)
	assert_true(_choosing(m), "oferta por desvio")
	var t0: float = _clock_s(m)
	assert_lt(t0, interval, "a oferta por desvio veio antes do intervalo")
	_choose(m, 0)
	## Sem o reinicio, a oferta do tempo viria em `interval` (e o relogio pararia ali).
	await wait_until(func() -> bool: return _clock_s(m) >= interval + 0.2, interval + RESOLVE_MARGIN)
	assert_false(_choosing(m), "D-066: o relogio das ofertas reinicia quando uma oferta abre")
	assert_eq(Log.find("augment", "offered").size(), 2)
	await wait_until(func() -> bool: return _choosing(m), interval + RESOLVE_MARGIN)
	assert_true(_choosing(m), "oferta do tempo depois do reinicio")
	assert_almost_eq(_clock_s(m), t0 + interval, 2.0 * _frame_s(), "proxima oferta = ultima oferta + intervalo")
	assert_eq(PackedStringArray(_offered_reasons()), PackedStringArray(["start", "dodges", "time"]), "reasons")


func test_d066_oferta_do_tempo_zera_o_contador_de_desvios() -> void:
	var elo: String = "ouro"
	var n: int = _every_dodges()
	var warn: float = _rp(elo, "circle_warn")
	var interval: float = warn + 0.5
	var m: Node = await _auto_after_start(elo, interval)
	if m == null:
		return
	_fire_misses(m, n - 1)
	await _wait_dodged(m, n - 1, elo)
	assert_false(_choosing(m))
	await wait_until(func() -> bool: return _choosing(m), interval + RESOLVE_MARGIN)
	assert_true(_choosing(m), "oferta do tempo")
	_choose(m, 0)
	## Sem o reset, 1 desvio a mais completaria n.
	_fire_misses(m, 1)
	await _wait_dodged(m, n, elo)
	assert_eq(_dodged(m), n)
	assert_false(_choosing(m), "D-066: a oferta do tempo zera o contador de desvios")
	assert_eq(PackedStringArray(_offered_reasons()), PackedStringArray(["start", "time"]))


func test_d066_manual_e_off_nao_oferecem_por_desvio() -> void:
	var elo: String = "ouro"
	var n: int = _every_dodges()
	for setting: String in ["manual", "off"]:
		Log.clear_buffer()
		var m: Node = await _mode({"elo": elo, "augments": setting, "max_hits": 100000})
		if m == null:
			return
		_fire_misses(m, n)
		await _wait_dodged(m, n, elo)
		assert_eq(_dodged(m), n)
		assert_false(_choosing(m), "%s: desvios nao abrem oferta" % setting)
		assert_eq(Log.find("augment", "offered").size(), 0, "%s: sem augment/offered" % setting)


func test_d066_reason_manual_start_e_tempo() -> void:
	var m: Node = await _mode({"elo": "ouro"})
	if m == null:
		return
	assert_true(_open(m))
	assert_eq(PackedStringArray(_offered_reasons()), PackedStringArray(["manual"]), "open_augment_offer: reason = manual")
	_choose(m, 0)
	Log.clear_buffer()
	var a: Node = await _auto_after_start("ouro", 0.5)
	if a == null:
		return
	await wait_until(func() -> bool: return _choosing(a), 0.5 + RESOLVE_MARGIN)
	assert_eq(PackedStringArray(_offered_reasons()), PackedStringArray(["start", "time"]), "reason = start, time")


func test_d066_ofertas_por_desvio_deterministicas_pela_semente() -> void:
	var elo: String = "ouro"
	var n: int = _every_dodges()
	var seqs: Array[String] = []
	for run: int in 2:
		var m: Node = await _auto_after_start(elo, NO_TIMER, 77)
		if m == null:
			return
		var seq: PackedStringArray = PackedStringArray()
		for rnd: int in 2:
			_fire_misses(m, n)
			await _wait_dodged(m, n * (rnd + 1), elo)
			assert_true(_choosing(m), "run %d: oferta por desvio %d" % [run, rnd])
			seq.append(",".join(PackedStringArray(_offer(m))))
			_choose(m, rnd % 3)
		seqs.append("|".join(seq))
	assert_eq(seqs[0], seqs[1], "mesma semente + mesmas escolhas = mesmas ofertas (inclusive por desvio)")
