extends "res://tests/_support/contract_test.gd"
## Bug relatado: "Eu seleciono a carta e nao acontece o que esta sendo descrito na propria carta"
## (Reflexo, aprimoramentos D-060). Contrato: tests/CONTRATO_bug_aprimoramentos.md.
##
## Tudo aqui joga pelo caminho real: menu -> Reflexo -> Jogar (Flow), ou Flow.build_mode com a
## configuracao padrao (augments "auto", spawn "auto"); a oferta do inicio abre sozinha, a escolha
## e feita com tecla real (KEY_1/2/3) ou com o Button da carta, e os efeitos sao medidos no Player
## vivo da cena com teclas reais (Q, D, F) e com as habilidades inimigas de verdade.
##
## Guardas (verdes): cada efeito acontece de fato no jogo.
## Bug (vermelhos): o jogador nao VE nada do que escolheu -> painel de aprimoramentos ativos,
## duracao da recarga nos slots, icone de escudo com cargas e aviso curto com o nome escolhido.

const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const ELO: String = "bronze"
const PANEL: String = "AugmentPanel"
const TOAST: String = "AugmentToast"
const SHIELD: String = "ShieldIndicator"
const DURATION_LABEL: String = "Duration"
const EPS: float = 0.001
## Sementes testadas ate achar uma cuja oferta inicial traga o aprimoramento pedido.
const MAX_SEED: int = 400
const RESOLVE_TIMEOUT: float = 12.0
## Aviso de confirmacao: visivel por pelo menos 1 s e some ate 4 s de jogo.
const TOAST_MIN_SECONDS: float = 1.0
const TOAST_MAX_SECONDS: float = 4.0
const KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3]

## id -> semente cuja oferta inicial contem o id (cache entre testes).
static var _seed_cache: Dictionary = {}


func before_each() -> void:
	super()
	Log.clear_buffer()


# --- helpers: fluxo real -------------------------------------------------------

func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _frames(seconds: float) -> int:
	return int(round(seconds * _tps()))


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(2)


## Menu -> seleciona Reflexo -> Jogar. Devolve o modo construido pelo menu, na arvore.
func _from_menu() -> Node:
	var menu: Node = Flow.build_menu()
	if menu == null:
		fail_test("Flow.build_menu() nulo")
		return null
	menu.set("auto_navigate", false)
	add_child(menu)
	await wait_physics_frames(2)
	menu.call(&"select_mode", "reflexo")
	var n: Node = menu.call(&"start") as Node
	remove_child(menu)
	menu.free()
	if n == null:
		fail_test("menu.start() nao construiu o Reflexo")
		return null
	n.set("auto_navigate", false)
	add_child_autofree(n)
	await wait_physics_frames(3)
	return n


## Flow.build_mode com a configuracao padrao; so a semente do sorteio e fixada.
func _seeded(seed_value: int) -> Node:
	var n: Node = Flow.build_mode("reflexo", ELO, {"seed": seed_value})
	n.set("auto_navigate", false)
	add_child_autofree(n)
	await wait_physics_frames(3)
	return n


## Modo real com a oferta inicial aberta contendo `id`. null se nenhuma semente servir.
func _mode_offering(id: String) -> Node:
	if _seed_cache.has(id):
		var cached: Node = await _seeded(int(_seed_cache[id]))
		if _offer(cached).has(id):
			return cached
	for s: int in MAX_SEED:
		var n: Node = Flow.build_mode("reflexo", ELO, {"seed": s})
		n.set("auto_navigate", false)
		add_child(n)
		await wait_physics_frames(1)
		var has: bool = _offer(n).has(id)
		remove_child(n)
		n.free()
		if has:
			_seed_cache[id] = s
			return await _seeded(s)
	fail_test("nenhuma semente ate %d oferece %s no inicio" % [MAX_SEED, id])
	return null


## Abre o modo com `id` na oferta e escolhe essa carta com a tecla real.
func _mode_with(id: String) -> Node:
	var m: Node = await _mode_offering(id)
	if m == null:
		return null
	assert_true(_choosing(m), "a oferta inicial abriu sozinha")
	await _key(KEYS[_offer(m).find(id)])
	assert_eq(PackedStringArray(_chosen(m)), PackedStringArray([id]), "tecla real escolheu %s" % id)
	assert_false(_choosing(m), "a oferta fechou")
	return m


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


func _player(m: Node) -> Player:
	return m.call(&"get_player") as Player


func _stats(m: Node) -> Dictionary:
	return m.call(&"get_stats") as Dictionary


func _aug(id: String) -> Augment:
	return AugmentSet.load_default().find(id)


func _kit(field: String) -> float:
	var kit: Resource = ResourceLoader.load("res://data/kit_jogavel.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	return float(kit.get(field))


func _base_speed() -> float:
	return Difficulty.params(ELO).player_move_speed


## Base de um atributo do D-060 no elo do teste (kit lido do disco).
func _base_of(stat: String) -> float:
	match stat:
		"move_speed":
			return _base_speed()
		"body_radius":
			return Player.BODY_RADIUS
		"shield_hits", "warn_bonus_seconds":
			return 0.0
	return _kit(stat)


## Valor esperado de `stat` depois de aplicar `ids` sobre `base` (formula do D-060).
func _expected(base: float, stat: String, ids: Array) -> float:
	var add: float = 0.0
	var mul: float = 1.0
	for id: Variant in ids:
		for e: Dictionary in _aug(str(id)).effects:
			if str(e.get("stat")) != stat:
				continue
			if str(e.get("op")) == Augment.OP_ADD:
				add += float(e.get("value"))
			else:
				mul *= float(e.get("value"))
	return (base + add) * mul


func _overlay_buttons(m: Node) -> Array[Button]:
	var out: Array[Button] = []
	var o: Control = m.call(&"get_augment_overlay") as Control
	if o != null:
		for n: Node in o.find_children("*", "Button", true, false):
			if (n as Button).is_visible_in_tree():
				out.append(n as Button)
	return out


## Distancia andada em `frames` frames com command_move para longe.
func _walk(p: Player, frames: int) -> float:
	p.stop()
	await wait_physics_frames(1)
	var start: Vector3 = p.global_position
	p.command_move(start + Vector3(0, 0, 40))
	await wait_physics_frames(frames)
	var d: float = Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length()
	p.stop()
	return d


func _resolved_ids(cat: String, ev: String) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in Log.find(cat, ev):
		out.append(int((e.get("data", {}) as Dictionary).get("id", -1)))
	return out


# --- helpers: UI do contrato ---------------------------------------------------

func _find(m: Node, node_name: String) -> Node:
	return m.find_child(node_name, true, false)


func _panel(m: Node) -> Control:
	var p: Control = _find(m, PANEL) as Control
	if p == null:
		fail_test("contrato: falta o Control \"%s\" no modo Reflexo (painel de aprimoramentos ativos)" % PANEL)
		return null
	if not need_method(p, "get_entries"):
		return null
	return p


func _entries(panel: Control) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v: Variant in panel.call(&"get_entries") as Array:
		out.append(v as Dictionary)
	return out


## Entradas esperadas a partir da lista de escolhas: ordem da primeira escolha, com acumulos.
func _expected_entries(chosen: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in chosen:
		var found: bool = false
		for e: Dictionary in out:
			if str(e["id"]) == id:
				e["stacks"] = int(e["stacks"]) + 1
				found = true
		if not found:
			out.append({"id": id, "name": _aug(id).name, "stacks": 1})
	return out


func _check_panel(m: Node, why: String) -> void:
	var panel: Control = _panel(m)
	if panel == null:
		return
	var want: Array[Dictionary] = _expected_entries(_chosen(m))
	var got: Array[Dictionary] = _entries(panel)
	assert_eq(got.size(), want.size(), "%s: uma entrada por aprimoramento ativo" % why)
	for i: int in mini(got.size(), want.size()):
		assert_eq(str(got[i].get("id")), str(want[i]["id"]), "%s: id na ordem da escolha" % why)
		assert_eq(str(got[i].get("name")), str(want[i]["name"]), "%s: nome do aprimoramento" % why)
		assert_eq(int(got[i].get("stacks", -1)), int(want[i]["stacks"]), "%s: acumulos de %s" % [why, want[i]["id"]])
	if want.is_empty():
		return
	assert_true(panel.is_visible_in_tree(), "%s: painel visivel com aprimoramento ativo" % why)
	var text: String = _text(panel)
	for e: Dictionary in want:
		assert_true(text.contains(str(e["name"])), "%s: painel mostra o nome %s" % [why, e["name"]])
		if int(e["stacks"]) >= 2:
			var n: int = int(e["stacks"])
			assert_true(text.contains("x%d" % n) or text.contains("×%d" % n),
				"%s: painel mostra os acumulos de %s (x%d)" % [why, e["name"], n])


## Texto dos Labels/RichTextLabels visiveis dentro de `n`.
func _text(n: Node) -> String:
	var t: String = ""
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return ""
	if n is Label:
		t += (n as Label).text + " "
	elif n is RichTextLabel:
		t += (n as RichTextLabel).get_parsed_text() + " "
	for c: Node in n.get_children():
		t += _text(c)
	return t


func _mouse_transparent(n: Node) -> bool:
	if n is Control and (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return false
	for c: Node in n.get_children():
		if not _mouse_transparent(c):
			return false
	return true


func _slot(m: Node, slot: String) -> AbilitySlot:
	var hud: AbilityHud = m.call(&"get_hud") as AbilityHud
	return hud.get_slot(slot) if hud != null else null


func _duration_value(text: String) -> float:
	var t: String = text.strip_edges().replace(",", ".").trim_suffix("s").strip_edges()
	return t.to_float() if t.is_valid_float() else NAN


func _check_slot_duration(m: Node, slot: String, why: String) -> void:
	var s: AbilitySlot = _slot(m, slot)
	if s == null:
		fail_test("slot %s ausente" % slot)
		return
	if not need_method(s, "get_duration_text"):
		return
	var want: float = _player(m).cooldown_duration(slot)
	var text: String = str(s.call(&"get_duration_text"))
	var v: float = _duration_value(text)
	var tol: float = 0.05 if want < 10.0 else 0.5
	assert_almost_eq(v, want, tol, "%s: slot %s mostra a recarga cheia (\"%s\" ~ %.2f s)" % [why, slot, text, want])
	var label: Label = s.find_child(DURATION_LABEL, true, false) as Label
	if label == null:
		fail_test("contrato: o slot %s precisa de um Label \"%s\" com a duracao da recarga" % [slot, DURATION_LABEL])
		return
	if s.is_ready():
		assert_true(label.is_visible_in_tree(), "%s: duracao visivel com o slot %s pronto" % [why, slot])
	assert_eq(label.text, text, "%s: o Label mostra get_duration_text()" % why)


func _shield(m: Node) -> Control:
	var c: Control = _find(m, SHIELD) as Control
	if c == null:
		fail_test("contrato: falta o Control \"%s\" no modo Reflexo (icone do escudo)" % SHIELD)
		return null
	if not need_method(c, "get_charges"):
		return null
	return c


func _toast(m: Node) -> Control:
	var c: Control = _find(m, TOAST) as Control
	if c == null:
		fail_test("contrato: falta o Control \"%s\" no modo Reflexo (aviso da escolha)" % TOAST)
		return null
	if not need_method(c, "get_text"):
		return null
	return c


func _ability_bar(m: Node) -> Control:
	var hud: Node = m.call(&"get_hud") as Node
	return hud.find_child("Bar", true, false) as Control if hud != null else null


# =============================================================================
# Guardas: o efeito existe de verdade no jogo (fluxo real, Player vivo da cena)
# =============================================================================

func test_guarda_menu_tecla_1_aplica_no_player_da_cena() -> void:
	var m: Node = await _from_menu()
	if m == null:
		return
	assert_true(_choosing(m), "menu -> Reflexo: oferta inicial aberta")
	var p: Player = _player(m)
	assert_same(p, m.get_node(^"Player"), "get_player() e o Player da cena")
	assert_true(p.is_frozen(), "jogador congelado durante a oferta")
	var offer: Array[String] = _offer(m)
	assert_eq(offer.size(), 3)
	var before: Dictionary = {}
	for s: String in Player.AUGMENT_STATS:
		before[s] = p.get_stat(s)
	await _key(KEY_1)
	assert_eq(PackedStringArray(_chosen(m)), PackedStringArray([offer[0]]), "KEY_1 escolheu a primeira carta")
	assert_false(p.is_frozen(), "jogador solto depois da escolha")
	for e: Dictionary in _aug(offer[0]).effects:
		var stat: String = str(e["stat"])
		var want: float = _expected(float(before[stat]), stat, [offer[0]])
		assert_almost_eq(p.get_stat(stat), want, EPS, "%s aplicado no Player vivo" % stat)
	## Nada reconfigura o jogador depois: o efeito continua 3 s de partida depois.
	var after: Dictionary = {}
	for s: String in Player.AUGMENT_STATS:
		after[s] = p.get_stat(s)
	await wait_physics_frames(_frames(3.0))
	for s: String in Player.AUGMENT_STATS:
		assert_almost_eq(p.get_stat(s), float(after[s]), EPS, "%s nao volta a base durante a partida" % s)


func test_guarda_botao_da_carta_aplica_no_player() -> void:
	var m: Node = await _from_menu()
	if m == null:
		return
	var offer: Array[String] = _offer(m)
	var buttons: Array[Button] = _overlay_buttons(m)
	assert_eq(buttons.size(), 3, "3 cartas clicaveis")
	if buttons.size() < 3:
		return
	buttons[1].pressed.emit()
	await wait_physics_frames(2)
	assert_eq(PackedStringArray(_chosen(m)), PackedStringArray([offer[1]]), "clique na segunda carta")
	var p: Player = _player(m)
	var stat: String = str(_aug(offer[1]).effects[0]["stat"])
	assert_almost_eq(p.get_stat(stat), _expected(_base_of(stat), stat, [offer[1]]), EPS, "%s aplicado pelo clique" % stat)


func test_guarda_corrente_veloz_anda_mais_rapido() -> void:
	var m: Node = await _mode_with("corrente_veloz")
	if m == null:
		return
	var p: Player = _player(m)
	## D-066: valores lidos dos dados (nada de numero fixo da carta).
	var v: float = _expected(_base_speed(), "move_speed", ["corrente_veloz"])
	assert_gt(v, _base_speed(), "corrente_veloz acelera")
	var frames: int = _frames(2.0)
	var d: float = await _walk(p, frames)
	assert_almost_eq(d, v * frames / _tps(), v * 2.0 / _tps(),
		"anda %.2f m em 2 s (base %.2f m)" % [v * 2.0, _base_speed() * 2.0])


func test_guarda_jato_hidraulico_q_real_mais_longo() -> void:
	var m: Node = await _mode_with("jato_hidraulico")
	if m == null:
		return
	var p: Player = _player(m)
	var start: Vector3 = p.global_position
	await _key(KEY_Q)
	await wait_physics_frames(_frames(0.6))
	var want: float = _expected(_kit("q_dash_distance"), "q_dash_distance", ["jato_hidraulico"])
	assert_gt(want, _kit("q_dash_distance"), "jato_hidraulico alonga o Q")
	assert_almost_eq(Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length(), want, 0.05,
		"Q de verdade anda %.2f m (base %.2f)" % [want, _kit("q_dash_distance")])


func test_guarda_turbina_de_mare_recarga_do_q() -> void:
	var m: Node = await _mode_with("turbina_de_mare")
	if m == null:
		return
	var p: Player = _player(m)
	await _key(KEY_Q)
	var want: float = _expected(_kit("q_cooldown"), "q_cooldown", ["turbina_de_mare"])
	assert_lt(want, _kit("q_cooldown"), "turbina_de_mare encurta a recarga do Q")
	assert_almost_eq(p.cooldown_remaining("q"), want, 6.0 / _tps(), "Q real entra em %.2f s de recarga" % want)
	await wait_physics_frames(_frames(want) + 2)
	assert_almost_eq(p.cooldown_remaining("q"), 0.0, EPS, "Q pronto depois de %.2f s" % want)


func test_guarda_fenda_abissal_flash_real_mais_longo() -> void:
	var m: Node = await _mode_with("fenda_abissal")
	if m == null:
		return
	var p: Player = _player(m)
	var start: Vector3 = p.global_position
	await _key(KEY_D)
	var want: float = _expected(_kit("flash_distance"), "flash_distance", ["fenda_abissal"])
	assert_gt(want, _kit("flash_distance"), "fenda_abissal alonga o Flash")
	assert_almost_eq(Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length(), want, 0.05,
		"Flash (D) real alcanca %.2f m mirando longe" % want)


func test_guarda_salto_quantico_recarga_do_flash() -> void:
	var m: Node = await _mode_with("salto_quantico")
	if m == null:
		return
	var p: Player = _player(m)
	await _key(KEY_D)
	var want: float = _expected(_kit("flash_cooldown"), "flash_cooldown", ["salto_quantico"])
	assert_lt(want, _kit("flash_cooldown"), "salto_quantico encurta a recarga do Flash")
	assert_almost_eq(p.cooldown_remaining("d"), want, 6.0 / _tps(), "Flash real entra em %.1f s de recarga" % want)


func test_guarda_nascente_perene_cura_mais_e_recarrega_antes() -> void:
	var m: Node = await _mode_with("nascente_perene")
	if m == null:
		return
	var p: Player = _player(m)
	p.hp = 1.0
	await _key(KEY_F)
	var heal: float = _expected(_kit("heal_amount"), "heal_amount", ["nascente_perene"])
	var cd: float = _expected(_kit("heal_cooldown"), "heal_cooldown", ["nascente_perene"])
	assert_gt(heal, _kit("heal_amount"), "nascente_perene cura mais")
	assert_lt(cd, _kit("heal_cooldown"), "nascente_perene recarrega antes")
	assert_almost_eq(p.hp, minf(1.0 + heal, p.max_hp), EPS, "F real cura %.0f" % heal)
	assert_almost_eq(p.cooldown_remaining("f"), cd, 6.0 / _tps(), "recarga do Curar %.1f s" % cd)


func test_guarda_mare_revigorante_curar_acelera_mais_e_por_mais_tempo() -> void:
	var m: Node = await _mode_with("mare_revigorante")
	if m == null:
		return
	var p: Player = _player(m)
	await _key(KEY_F)
	var bonus: float = _expected(_kit("heal_speed_bonus"), "heal_speed_bonus", ["mare_revigorante"])
	var secs: float = _expected(_kit("heal_speed_seconds"), "heal_speed_seconds", ["mare_revigorante"])
	assert_gt(bonus, _kit("heal_speed_bonus"), "mare_revigorante: bonus maior")
	assert_gt(secs, _kit("heal_speed_seconds") + 0.35, "mare_revigorante: dura mais que +0,3 s (medido abaixo)")
	var fast: float = _expected(_base_speed(), "move_speed", ["mare_revigorante"]) + bonus
	assert_almost_eq(p.current_move_speed(), fast, EPS, "F real: +%.1f de velocidade" % bonus)
	## Ainda acelerado depois da duracao base (bonus dura mais).
	await wait_physics_frames(_frames(_kit("heal_speed_seconds") + 0.3))
	assert_almost_eq(p.current_move_speed(), fast, EPS, "bonus continua alem de %.1f s" % _kit("heal_speed_seconds"))


func test_guarda_bolha_coralina_bloqueia_habilidade_real() -> void:
	var m: Node = await _mode_with("bolha_coralina")
	if m == null:
		return
	var p: Player = _player(m)
	var charges: int = int(round(_expected(0.0, "shield_hits", ["bolha_coralina"])))
	assert_gte(charges, 1, "bolha_coralina da carga")
	assert_eq(p.get_shield_charges(), charges, "cargas de escudo dos dados")
	var hp0: float = p.hp
	## Parada, a primeira habilidade automatica acerta e o escudo absorve.
	await wait_until(func() -> bool: return int(_stats(m)["blocked"]) + int(_stats(m)["hit"]) >= 1, RESOLVE_TIMEOUT)
	assert_eq(int(_stats(m)["blocked"]), 1, "habilidade inimiga real bloqueada")
	assert_eq(int(_stats(m)["hit"]), 0, "bloqueio nao conta acerto")
	assert_almost_eq(p.hp, hp0, EPS, "bloqueio nao tira vida")
	assert_eq(p.get_shield_charges(), charges - 1, "uma carga gasta")


func test_guarda_forma_fluida_corpo_menor_na_colisao_real() -> void:
	var m: Node = await _mode_with("forma_fluida")
	if m == null:
		return
	var p: Player = _player(m)
	var small: float = _expected(Player.BODY_RADIUS, "body_radius", ["forma_fluida"])
	assert_lt(small, Player.BODY_RADIUS, "forma_fluida encolhe o corpo")
	assert_almost_eq(p.get_stat("body_radius"), small, EPS)
	var r: float = (m.call(&"get_params") as ReflexoParams).circle_radius
	## Na borda: acertaria o corpo normal, mas nao o comprimido.
	var x: float = r + (small + Player.BODY_RADIUS) * 0.5
	var pos: Vector3 = p.global_position
	var id: int = int(m.call(&"fire_skill", "circle", pos + Vector3(x + 5, 0, 0), pos + Vector3(x, 0, 0)))
	await wait_until(func() -> bool: return _resolved_ids("reflexo", "dodge").has(id) or _resolved_ids("reflexo", "hit").has(id) or _resolved_ids("reflexo", "blocked").has(id), RESOLVE_TIMEOUT)
	assert_true(_resolved_ids("reflexo", "dodge").has(id), "circulo na borda erra o corpo comprimido")


func test_guarda_sonar_preditivo_aviso_mais_longo_nas_habilidades_reais() -> void:
	var m: Node = await _mode_with("sonar_preditivo")
	if m == null:
		return
	var params: ReflexoParams = m.call(&"get_params") as ReflexoParams
	Log.clear_buffer()
	await wait_until(func() -> bool: return Log.find("reflexo", "warn").size() >= 1, RESOLVE_TIMEOUT)
	var ev: Array[Dictionary] = Log.find("reflexo", "warn")
	assert_gte(ev.size(), 1, "uma habilidade automatica foi lancada")
	if ev.is_empty():
		return
	var d: Dictionary = ev[0].get("data", {}) as Dictionary
	var type: String = str(d.get("type"))
	assert_true(ReflexoSkill.TYPES.has(type), "tipo conhecido: %s" % type)
	var base: float = _base_warn_of(params, type)
	assert_gt(base, 0.0, "aviso base do elo para %s" % type)
	var bonus: float = _expected(0.0, "warn_bonus_seconds", ["sonar_preditivo"])
	assert_gt(bonus, 0.0, "sonar_preditivo alonga o aviso")
	assert_almost_eq(float(d.get("warn_s", 0.0)), base + bonus, EPS, "aviso real +%.2f s" % bonus)


## Aviso base do elo para qualquer tipo de ReflexoSkill.TYPES: campo "<tipo>_warn"
## (skillshot_warn, circle_warn, dash_warn, bolha_warn, leque_warn, orbe_warn...),
## para que um perigo novo nao quebre a guarda.
func _base_warn_of(params: ReflexoParams, type: String) -> float:
	var field: StringName = StringName("%s_warn" % type)
	for prop: Dictionary in params.get_property_list():
		if StringName(prop.get("name", "")) == field:
			return float(params.get(field))
	fail_test("ReflexoParams sem o campo %s para o tipo %s" % [field, type])
	return -1.0


# =============================================================================
# Bug: o jogador nao ve o que escolheu (vermelhos)
# =============================================================================

## (a) Painel de aprimoramentos ativos, atualizado logo depois de cada escolha.
func test_painel_vazio_antes_e_lista_depois_da_tecla_1_pelo_menu() -> void:
	var m: Node = await _from_menu()
	if m == null:
		return
	var panel: Control = _panel(m)
	if panel == null:
		return
	assert_eq(_entries(panel).size(), 0, "sem escolha, painel sem entradas")
	await _key(KEY_1)
	_check_panel(m, "depois da tecla 1")


func test_painel_atualiza_no_clique_da_carta() -> void:
	var m: Node = await _from_menu()
	if m == null:
		return
	var buttons: Array[Button] = _overlay_buttons(m)
	if buttons.size() < 3:
		fail_test("cartas ausentes")
		return
	buttons[2].pressed.emit()
	## No mesmo frame da escolha (sem esperar frames).
	_check_panel(m, "logo depois do clique")


func test_painel_acumula_e_lista_varios_aprimoramentos() -> void:
	## Corrente Veloz acumula ate 3x: escolhe ela sempre que aparecer, senao a carta 1.
	var m: Node = await _mode_with("corrente_veloz")
	if m == null:
		return
	_check_panel(m, "primeira escolha")
	for rnd: int in 15:
		if not bool(m.call(&"open_augment_offer")):
			break
		var offer: Array[String] = _offer(m)
		var pick: int = maxi(offer.find("corrente_veloz"), 0)
		await _key(KEYS[pick])
		_check_panel(m, "rodada %d" % rnd)
	assert_gte(int(m.call(&"get_augment_stacks", "corrente_veloz")), 2,
		"a sequencia testou um acumulo (troque a semente se falhar)")


func test_painel_mostra_cada_aprimoramento_escolhido() -> void:
	for a: Augment in AugmentSet.load_default().augments:
		var m: Node = await _mode_with(a.id)
		if m == null:
			return
		var panel: Control = _panel(m)
		if panel == null:
			return
		var got: Array[Dictionary] = _entries(panel)
		assert_eq(got.size(), 1, "%s: uma entrada" % a.id)
		if got.size() == 1:
			assert_eq(str(got[0].get("id")), a.id)
			assert_eq(str(got[0].get("name")), a.name)
		assert_true(panel.is_visible_in_tree() and _text(panel).contains(a.name), "%s: nome visivel no painel" % a.id)
		remove_child(m)
		m.free()


func test_painel_nao_pega_mouse_e_cabe_na_tela() -> void:
	var m: Node = await _mode_with("corrente_veloz")
	if m == null:
		return
	var panel: Control = _panel(m)
	if panel == null:
		return
	await wait_physics_frames(2)
	assert_true(_mouse_transparent(panel), "painel e filhos com MOUSE_FILTER_IGNORE (cliques vao para o jogo)")
	# O viewport headless e 64x64 (HeadlessView); a medida real de layout fica em test_ui_escala.
	# Aqui so o ancoramento: painel no topo e a barra de habilidades embaixo nunca se cruzam.
	assert_lte(panel.anchor_top, 0.5, "painel ancorado na metade de cima da tela")
	assert_lte(panel.anchor_bottom, 0.5, "painel nao se estende ate a parte de baixo")
	var bar: Control = _ability_bar(m)
	if bar != null:
		assert_gte(bar.anchor_top, 0.5, "barra de habilidades ancorada embaixo")


## (b) Mudancas de atributo visiveis no HUD.
func test_slots_mostram_a_recarga_cheia_e_ela_encolhe_com_o_aprimoramento() -> void:
	var m: Node = await _mode_offering("sobrecarga_de_mare")
	if m == null:
		return
	_check_slot_duration(m, "q", "antes")
	_check_slot_duration(m, "d", "antes")
	var before_q: float = _duration_value(str(_slot(m, "q").call(&"get_duration_text"))) if _slot(m, "q").has_method(&"get_duration_text") else NAN
	await _key(KEYS[_offer(m).find("sobrecarga_de_mare")])
	_check_slot_duration(m, "q", "depois de Sobrecarga de Mare")
	_check_slot_duration(m, "d", "depois de Sobrecarga de Mare")
	if not is_nan(before_q):
		assert_lt(_duration_value(str(_slot(m, "q").call(&"get_duration_text"))), before_q, "Q mostra recarga menor sem precisar usar")


func test_slot_do_curar_reflete_nascente_perene() -> void:
	var m: Node = await _mode_with("nascente_perene")
	if m == null:
		return
	await wait_physics_frames(1)
	_check_slot_duration(m, "f", "Nascente Perene")


func test_icone_de_escudo_com_cargas() -> void:
	var m: Node = await _mode_offering("bolha_coralina")
	if m == null:
		return
	var icon: Control = _shield(m)
	if icon == null:
		return
	assert_false(icon.is_visible_in_tree(), "sem escudo, sem icone")
	await _key(KEYS[_offer(m).find("bolha_coralina")])
	assert_eq(int(icon.call(&"get_charges")), 1, "icone com 1 carga")
	assert_true(icon.is_visible_in_tree(), "icone visivel com escudo")
	assert_true(_text(icon).contains("1"), "icone mostra o numero de cargas")
	assert_true(_mouse_transparent(icon), "icone nao pega mouse")
	## Uma habilidade real gasta a carga: o icone some.
	await wait_until(func() -> bool: return int(_stats(m)["blocked"]) >= 1, RESOLVE_TIMEOUT)
	await wait_physics_frames(1)
	assert_eq(int(icon.call(&"get_charges")), 0, "carga gasta")
	assert_false(icon.is_visible_in_tree(), "icone some sem cargas")


## (c) Aviso curto com o nome do aprimoramento escolhido.
func test_aviso_com_o_nome_depois_da_escolha() -> void:
	var m: Node = await _from_menu()
	if m == null:
		return
	var toast: Control = _toast(m)
	if toast == null:
		return
	assert_false(toast.is_visible_in_tree(), "sem escolha, sem aviso")
	var aug_name: String = _aug(_offer(m)[0]).name
	await _key(KEY_1)
	assert_true(toast.is_visible_in_tree(), "aviso aparece logo depois da escolha")
	assert_true(str(toast.call(&"get_text")).contains(aug_name), "get_text() tem o nome %s" % aug_name)
	assert_true(_text(toast).contains(aug_name), "nome visivel no aviso")
	assert_true(_mouse_transparent(toast), "aviso nao pega mouse")
	var clock: MatchClock = m.call(&"get_clock") as MatchClock
	var t0: float = clock.elapsed
	await wait_physics_frames(_frames(TOAST_MIN_SECONDS))
	assert_true(toast.is_visible_in_tree(), "aviso fica pelo menos %.0f s" % TOAST_MIN_SECONDS)
	assert_gt(clock.elapsed, t0, "o aviso nao pausa a partida")
	await wait_physics_frames(_frames(TOAST_MAX_SECONDS - TOAST_MIN_SECONDS) + 2)
	assert_false(toast.is_visible_in_tree(), "aviso some ate %.0f s" % TOAST_MAX_SECONDS)


func test_aviso_no_clique_da_carta_e_troca_na_proxima_escolha() -> void:
	var m: Node = await _from_menu()
	if m == null:
		return
	var toast: Control = _toast(m)
	if toast == null:
		return
	var buttons: Array[Button] = _overlay_buttons(m)
	if buttons.size() < 3:
		fail_test("cartas ausentes")
		return
	var first: String = _aug(_offer(m)[2]).name
	buttons[2].pressed.emit()
	await wait_physics_frames(1)
	assert_true(toast.is_visible_in_tree() and str(toast.call(&"get_text")).contains(first), "aviso com %s" % first)
	m.call(&"open_augment_offer")
	var second: String = _aug(_offer(m)[0]).name
	await _key(KEY_1)
	assert_true(str(toast.call(&"get_text")).contains(second), "o aviso mostra a escolha nova (%s)" % second)
