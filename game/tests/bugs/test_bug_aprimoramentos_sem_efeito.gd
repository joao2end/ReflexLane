extends "res://tests/_support/contract_test.gd"
## Bug relatado: "Eu seleciono a carta e nao acontece o que esta sendo descrito na propria carta",
## depois D-067: "as melhorias precisam ser mais claras: velocidade de movimento, tempo de recarga
## e vida". Contrato: tests/CONTRATO_bug_aprimoramentos.md (cadencia: D-068, turnos de 30 s e
## carta a cada 1 minuto).
##
## Tudo aqui joga pelo caminho real: menu -> Reflexo -> Jogar (Flow), ou Flow.build_mode com a
## configuracao padrao (augments "auto", spawn "auto", turnos dos dados). Para nao esperar 60 s
## reais, o relogio da partida e adiantado ate perto do fim do 2o turno e a oferta abre sozinha;
## a escolha e feita com tecla real (KEY_1/2/3) ou com o Button da carta, e os efeitos sao medidos
## no Player vivo com teclas reais (Q, R, D, F) e com habilidades inimigas de verdade.

const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const ELO: String = "bronze"
const PANEL: String = "AugmentPanel"
const TOAST: String = "AugmentToast"
const DURATION_LABEL: String = "Duration"
const EPS: float = 0.001
const SLOTS: PackedStringArray = ["q", "e", "r", "d", "f"]
## Sementes testadas ate achar uma cuja oferta traga a carta pedida.
const MAX_SEED: int = 40
const RESOLVE_TIMEOUT: float = 12.0
## Aviso de confirmacao: visivel por pelo menos 1 s e some ate 4 s de jogo.
const TOAST_MIN_SECONDS: float = 1.0
const TOAST_MAX_SECONDS: float = 4.0
const KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3]
const ARROW: String = "→"

## id/categoria -> semente cuja primeira oferta contem a carta (cache entre testes).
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
func _seeded(seed_value: int, autofree: bool = true) -> Node:
	var n: Node = Flow.build_mode("reflexo", ELO, {"seed": seed_value})
	n.set("auto_navigate", false)
	if autofree:
		add_child_autofree(n)
	else:
		add_child(n)
	await wait_physics_frames(3)
	return n


## Segundos de jogo entre ofertas (round_seconds x offer_every_rounds dos dados).
func _offer_step() -> float:
	var d: AugmentSet = AugmentSet.load_default()
	var rs: float = float(d.get("round_seconds")) if "round_seconds" in d else 30.0
	var every: int = int(d.get("offer_every_rounds")) if "offer_every_rounds" in d else 2
	return rs * every


## Adianta o relogio ate logo antes da proxima oferta e espera ela abrir sozinha.
func _to_offer(m: Node) -> bool:
	if _choosing(m):
		return true
	var clock: MatchClock = m.call(&"get_clock") as MatchClock
	var step: float = _offer_step()
	var next: float = (floorf(clock.elapsed / step + EPS) + 1.0) * step
	if next - 0.1 > clock.elapsed:
		clock.tick(next - 0.1 - clock.elapsed)
	await wait_until(func() -> bool: return _choosing(m), 1.5)
	return _choosing(m)


## Modo real com a primeira oferta aberta contendo uma carta que satisfaz `want`
## (id exato ou categoria). null se nenhuma semente servir.
func _mode_offering(want: String) -> Node:
	if _seed_cache.has(want):
		var cached: Node = await _seeded(int(_seed_cache[want]))
		if await _to_offer(cached) and _index_of(cached, want) >= 0:
			return cached
	for s: int in MAX_SEED:
		var n: Node = await _seeded(s, false)
		var ok: bool = await _to_offer(n) and _index_of(n, want) >= 0
		remove_child(n)
		n.free()
		if ok:
			_seed_cache[want] = s
			var m: Node = await _seeded(s)
			await _to_offer(m)
			return m
	fail_test("nenhuma semente ate %d oferece %s" % [MAX_SEED, want])
	return null


## Indice da carta com id `want` ou da categoria `want` na oferta aberta.
func _index_of(m: Node, want: String) -> int:
	var offer: Array[String] = _offer(m)
	var i: int = offer.find(want)
	if i >= 0:
		return i
	for k: int in offer.size():
		if _cat(offer[k]) == want:
			return k
	return -1


## Abre o modo com a carta na oferta e escolhe ela com a tecla real. Devolve [modo, id].
func _mode_with(want: String) -> Array:
	var m: Node = await _mode_offering(want)
	if m == null:
		return [null, ""]
	var i: int = _index_of(m, want)
	var id: String = _offer(m)[i]
	await _key(KEYS[i])
	assert_eq(PackedStringArray(_chosen(m)), PackedStringArray([id]), "tecla real escolheu %s" % id)
	assert_false(_choosing(m), "a oferta fechou")
	return [m, id]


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


func _max_hits(m: Node) -> int:
	if not need_method(m, "get_max_hits"):
		return -1
	return int(m.call(&"get_max_hits"))


func _aug(id: String) -> Augment:
	return AugmentSet.load_default().find(id)


func _cat(id: String) -> String:
	var a: Augment = _aug(id)
	return str(a.get("category")) if a != null and "category" in a else ""


## Produto dos mul / soma dos add de `stat` numa lista de ids.
func _mul_of(ids: Array, stat: String) -> float:
	var mul: float = 1.0
	for id: Variant in ids:
		for e: Dictionary in _aug(str(id)).effects:
			if str(e.get("stat")) == stat and str(e.get("op")) == Augment.OP_MUL:
				mul *= float(e.get("value"))
	return mul


func _add_of(ids: Array, stat: String) -> float:
	var add: float = 0.0
	for id: Variant in ids:
		for e: Dictionary in _aug(str(id)).effects:
			if str(e.get("stat")) == stat and str(e.get("op")) == Augment.OP_ADD:
				add += float(e.get("value"))
	return add


func _kit(field: String) -> float:
	var kit: Resource = ResourceLoader.load("res://data/kit_jogavel.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	## Campo que falta (ex.: e_dash_cooldown antes da D-092) falha o teste em vez de abortar o script.
	return num(kit, field)


func _base_speed() -> float:
	return Difficulty.params(ELO).player_move_speed


func _slot_base(slot: String) -> float:
	match slot:
		"q":
			return _kit("q_cooldown")
		"e":
			## D-092: no Reflexo o E e o dash, com recarga propria (antes: e_cooldown, da Lanca).
			return _kit("e_dash_cooldown")
		"r":
			return _kit("r_cooldown")
		"d":
			return _kit("flash_cooldown")
		"f":
			return _kit("heal_cooldown")
	return NAN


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


## Formato do contrato: virgula decimal, duas casas, sem o zero final da segunda (5,0 / 6,25 / 2,1).
func _fmt(x: float) -> String:
	var s: String = "%.2f" % x
	if s.ends_with("0"):
		s = s.left(s.length() - 1)
	return s.replace(".", ",")


## Dispara um circulo no jogador e espera ele (ou qualquer outra habilidade) resolver.
func _hit_once(m: Node) -> void:
	var p: Player = _player(m)
	var pos: Vector3 = p.global_position
	var before: int = int(_stats(m)["hit"])
	p.stop()
	m.call(&"fire_skill", "circle", pos + Vector3(5, 0, 0), pos)
	await wait_until(func() -> bool: return int(_stats(m)["hit"]) > before or str(m.call(&"get_state")) != "running", RESOLVE_TIMEOUT)
	await wait_physics_frames(1)


# --- helpers: UI do contrato ---------------------------------------------------

func _find(m: Node, node_name: String) -> Node:
	return m.find_child(node_name, true, false)


func _panel(m: Node) -> Control:
	var p: Control = _find(m, PANEL) as Control
	if p == null:
		fail_test("contrato: falta o Control \"%s\" no modo Reflexo (painel de aprimoramentos)" % PANEL)
		return null
	if not need_method(p, "get_entries") or not need_method(p, "get_totals"):
		return null
	return p


## Totais esperados do painel a partir das escolhas (D-067).
func _expected_totals(chosen: Array[String]) -> Dictionary:
	var out: Dictionary = {}
	var by_cat: Dictionary = {}
	for id: String in chosen:
		var c: String = _cat(id)
		if not by_cat.has(c):
			by_cat[c] = []
		(by_cat[c] as Array).append(id)
	if by_cat.has("velocidade"):
		out["velocidade"] = "Velocidade +%d%%" % roundi((_mul_of(by_cat["velocidade"], "move_speed") - 1.0) * 100.0)
	if by_cat.has("recarga"):
		out["recarga"] = "Recarga -%d%%" % roundi((1.0 - _mul_of(by_cat["recarga"], "cooldown_mult")) * 100.0)
	if by_cat.has("vida"):
		out["vida"] = "Vida +%d" % roundi(_add_of(by_cat["vida"], "max_hits_bonus"))
	return out


func _norm(s: String) -> String:
	return s.replace("−", "-")


func _check_panel(m: Node, why: String) -> void:
	var panel: Control = _panel(m)
	if panel == null:
		return
	var want: Dictionary = _expected_totals(_chosen(m))
	var got: Dictionary = panel.call(&"get_totals") as Dictionary
	assert_eq(got.size(), want.size(), "%s: um total por categoria escolhida (%s)" % [why, got])
	for c: String in want:
		assert_eq(_norm(str(got.get(c, ""))).strip_edges(), str(want[c]), "%s: total de %s" % [why, c])
	if want.is_empty():
		return
	assert_true(panel.is_visible_in_tree(), "%s: painel visivel" % why)
	var text: String = _norm(_text(panel))
	for c: String in want:
		assert_true(text.contains(str(want[c])), "%s: painel mostra \"%s\" (\"%s\")" % [why, want[c], text])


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


func _check_slot_duration(m: Node, slot: String, want: float, why: String) -> void:
	var s: AbilitySlot = _slot(m, slot)
	if s == null:
		fail_test("slot %s ausente" % slot)
		return
	if not need_method(s, "get_duration_text"):
		return
	var text: String = str(s.call(&"get_duration_text"))
	var v: float = _duration_value(text)
	var tol: float = 0.05 if want < 10.0 else 0.5
	assert_almost_eq(v, want, tol, "%s: slot %s mostra a recarga cheia (\"%s\" ~ %.2f s)" % [why, slot, text, want])
	var label: Label = s.find_child(DURATION_LABEL, true, false) as Label
	if label == null:
		fail_test("contrato: o slot %s precisa de um Label \"%s\"" % [slot, DURATION_LABEL])
		return
	if s.is_ready():
		assert_true(label.is_visible_in_tree(), "%s: duracao visivel com o slot %s pronto" % [why, slot])
	assert_eq(label.text, text, "%s: o Label mostra get_duration_text()" % why)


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

func test_guarda_menu_sem_oferta_no_inicio_e_tecla_1_no_fim_do_minuto() -> void:
	var m: Node = await _from_menu()
	if m == null:
		return
	assert_false(_choosing(m), "D-068: menu -> Reflexo sem oferta no inicio")
	if need_method(m, "get_round"):
		assert_eq(int(m.call(&"get_round")), 1, "turno 1")
	assert_true(await _to_offer(m), "D-068: oferta sozinha aos %.0f s de jogo" % _offer_step())
	var p: Player = _player(m)
	assert_same(p, m.get_node(^"Player"), "get_player() e o Player da cena")
	assert_true(p.is_frozen(), "jogador congelado durante a oferta")
	var offer: Array[String] = _offer(m)
	assert_eq(offer.size(), 3)
	if offer.is_empty():
		return
	var before: Dictionary = {}
	for s: String in Player.AUGMENT_STATS:
		before[s] = p.get_stat(s)
	await _key(KEY_1)
	assert_eq(PackedStringArray(_chosen(m)), PackedStringArray([offer[0]]), "KEY_1 escolheu a primeira carta")
	assert_false(p.is_frozen(), "jogador solto depois da escolha")
	for e: Dictionary in _aug(offer[0]).effects:
		var stat: String = str(e["stat"])
		var v: float = float(e["value"])
		var want: float = float(before.get(stat, NAN)) + v if str(e["op"]) == Augment.OP_ADD else float(before.get(stat, NAN)) * v
		assert_almost_eq(p.get_stat(stat), want, EPS, "%s aplicado no Player vivo" % stat)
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
	if not await _to_offer(m):
		fail_test("oferta nao abriu")
		return
	var offer: Array[String] = _offer(m)
	var buttons: Array[Button] = _overlay_buttons(m)
	assert_eq(buttons.size(), 3, "3 cartas clicaveis")
	if buttons.size() < 3:
		return
	var p: Player = _player(m)
	var e: Dictionary = _aug(offer[1]).effects[0]
	var stat: String = str(e["stat"])
	var before: float = p.get_stat(stat)
	buttons[1].pressed.emit()
	await wait_physics_frames(2)
	assert_eq(PackedStringArray(_chosen(m)), PackedStringArray([offer[1]]), "clique na segunda carta")
	var v: float = float(e["value"])
	var want: float = before + v if str(e["op"]) == Augment.OP_ADD else before * v
	assert_almost_eq(p.get_stat(stat), want, EPS, "%s aplicado pelo clique" % stat)


func test_guarda_velocidade_anda_mais_rapido() -> void:
	var r: Array = await _mode_with("velocidade")
	var m: Node = r[0]
	if m == null:
		return
	var p: Player = _player(m)
	var v: float = _base_speed() * _mul_of([r[1]], "move_speed")
	assert_gt(v, _base_speed() * 1.1, "D-067: velocidade sobe pelo menos 15%")
	assert_almost_eq(p.get_stat("move_speed"), v, EPS, "move_speed = base x mul")
	var frames: int = _frames(2.0)
	var d: float = await _walk(p, frames)
	assert_almost_eq(d, v * frames / _tps(), v * 2.0 / _tps(),
		"anda %.2f m em 2 s (base %.2f m)" % [v * 2.0, _base_speed() * 2.0])


func test_guarda_recarga_menor_em_todos_os_slots_e_nos_casts_reais() -> void:
	var r: Array = await _mode_with("recarga")
	var m: Node = r[0]
	if m == null:
		return
	var p: Player = _player(m)
	var mult: float = _mul_of([r[1]], "cooldown_mult")
	assert_lt(mult, 0.85, "D-067: recarga cai pelo menos 20%")
	## Os 5 slots mostram a recarga nova sem usar a habilidade.
	for slot: String in SLOTS:
		assert_almost_eq(p.cooldown_duration(slot), _slot_base(slot) * mult, EPS, "recarga cheia de %s" % slot)
		_check_slot_duration(m, slot, _slot_base(slot) * mult, "depois da carta de recarga")
	var keys: Dictionary = {"q": KEY_Q, "r": KEY_R, "d": KEY_D, "f": KEY_F}
	for slot: String in keys:
		await _key(keys[slot] as Key)
		assert_almost_eq(p.cooldown_remaining(slot), _slot_base(slot) * mult, 6.0 / _tps(),
			"%s real entra em %.2f s de recarga (base %.1f)" % [slot.to_upper(), _slot_base(slot) * mult, _slot_base(slot)])


func test_guarda_vida_aumenta_o_limite_e_cura_na_hora() -> void:
	var m: Node = await _mode_offering("vida")
	if m == null:
		return
	var p: Player = _player(m)
	var limit0: int = _max_hits(m)
	if limit0 < 0:
		return
	var hits0: int = int(_stats(m)["hit"])
	var dmg: float = (p.max_hp) / float(limit0)
	var hp0: float = p.hp
	var max0: float = p.max_hp
	var i: int = _index_of(m, "vida")
	var b: int = roundi(_add_of([_offer(m)[i]], "max_hits_bonus"))
	assert_gte(b, 1, "carta de vida da acertos")
	await _key(KEYS[i])
	assert_eq(_max_hits(m), limit0 + b, "D-067: limite de acertos sobe %d" % b)
	assert_almost_eq(p.max_hp, max0 + b * dmg, EPS, "vida maxima sobe %d acertos" % b)
	assert_almost_eq(p.hp, hp0 + b * dmg, EPS, "cura %d acertos na hora" % b)
	assert_almost_eq(p.hp / p.max_hp, float(limit0 + b - hits0) / float(limit0 + b), 0.01,
		"barra = (limite - acertos) / limite")
	## Acertos reais ate o fim: a partida so acaba no limite novo.
	var guard: int = limit0 + b + 5
	while str(m.call(&"get_state")) == "running" and guard > 0:
		guard -= 1
		await _hit_once(m)
		var hits: int = int(_stats(m)["hit"])
		var running: bool = str(m.call(&"get_state")) == "running"
		assert_eq(running, hits < _max_hits(m), "rodando enquanto acertos (%d) < limite (%d)" % [hits, _max_hits(m)])
		if running:
			assert_almost_eq(p.hp / p.max_hp, float(_max_hits(m) - hits) / float(_max_hits(m)), 0.01,
				"vida = (limite - acertos) / limite")
	assert_eq(int(_stats(m)["hit"]), limit0 + b, "D-067: acabou com %d acertos (%d + %d)" % [limit0 + b, limit0, b])
	assert_eq(str(m.call(&"get_state")), "max_hits")


func test_guarda_vida_cura_depois_de_tomar_acerto() -> void:
	var probe: Node = await _mode_offering("vida")
	if probe == null:
		return
	## Partida nova com a mesma semente: toma um acerto antes do fim do minuto.
	var s: int = int(_seed_cache.get("vida", 0))
	remove_child(probe)
	probe.free()
	var m: Node = await _seeded(s)
	var p: Player = _player(m)
	var limit0: int = _max_hits(m)
	if limit0 < 0:
		return
	var dmg: float = p.max_hp / float(limit0)
	var max0: float = p.max_hp
	await _hit_once(m)
	var hits: int = int(_stats(m)["hit"])
	assert_gte(hits, 1, "tomou acerto")
	assert_almost_eq(p.hp, max0 - hits * dmg, EPS, "cada acerto tira max_hp / max_hits")
	if not await _to_offer(m):
		fail_test("oferta nao abriu")
		return
	hits = int(_stats(m)["hit"])
	var hp_before: float = p.hp
	var i: int = _index_of(m, "vida")
	if i < 0:
		fail_test("D-067: oferta sem carta de vida (%s)" % [_offer(m)])
		return
	var b: int = roundi(_add_of([_offer(m)[i]], "max_hits_bonus"))
	await _key(KEYS[i])
	assert_almost_eq(p.hp, hp_before + b * dmg, EPS, "D-067: cura %d acertos ao escolher" % b)
	assert_almost_eq(p.hp / p.max_hp, float(_max_hits(m) - hits) / float(_max_hits(m)), 0.01,
		"barra = (limite - acertos) / limite")


# =============================================================================
# D-067: o jogador ve claramente o que escolheu
# =============================================================================

## (a) Painel com os totais por categoria.
func test_painel_vazio_antes_da_primeira_escolha() -> void:
	var m: Node = await _from_menu()
	if m == null:
		return
	var panel: Control = _panel(m)
	if panel == null:
		return
	assert_eq((panel.call(&"get_totals") as Dictionary).size(), 0, "sem escolha, sem totais")
	assert_false(panel.is_visible_in_tree(), "sem escolha, painel escondido")


func test_painel_mostra_os_totais_por_categoria() -> void:
	var m: Node = await _seeded(3)
	if m == null or not await _to_offer(m):
		fail_test("oferta nao abriu")
		return
	## Escolhe velocidade, recarga, vida, velocidade, recarga, vida (tecla real).
	var order: Array[String] = ["velocidade", "recarga", "vida", "velocidade", "recarga", "vida"]
	for k: int in order.size():
		if k > 0 and not bool(m.call(&"open_augment_offer")):
			fail_test("open_augment_offer falhou")
			return
		var i: int = _index_of(m, order[k])
		if i < 0:
			fail_test("D-067: oferta sem %s (%s)" % [order[k], _offer(m)])
			return
		await _key(KEYS[i])
		_check_panel(m, "escolha %d (%s)" % [k + 1, order[k]])


func test_painel_atualiza_no_clique_da_carta() -> void:
	var m: Node = await _seeded(4)
	if m == null or not await _to_offer(m):
		fail_test("oferta nao abriu")
		return
	var buttons: Array[Button] = _overlay_buttons(m)
	if buttons.size() < 3:
		fail_test("cartas ausentes")
		return
	buttons[2].pressed.emit()
	## No mesmo frame da escolha (sem esperar frames).
	_check_panel(m, "logo depois do clique")


func test_painel_nao_pega_mouse_e_fica_em_cima() -> void:
	var r: Array = await _mode_with("velocidade")
	var m: Node = r[0]
	if m == null:
		return
	var panel: Control = _panel(m)
	if panel == null:
		return
	await wait_physics_frames(2)
	assert_true(_mouse_transparent(panel), "painel e filhos com MOUSE_FILTER_IGNORE")
	assert_lte(panel.anchor_top, 0.5, "painel ancorado na metade de cima da tela")
	assert_lte(panel.anchor_bottom, 0.5, "painel nao se estende ate a parte de baixo")
	var bar: Control = _ability_bar(m)
	if bar != null:
		assert_gte(bar.anchor_top, 0.5, "barra de habilidades ancorada embaixo")


## (c) Aviso com antes -> depois.
func _expect_toast(m: Node, want: String, why: String) -> void:
	var toast: Control = _toast(m)
	if toast == null:
		return
	assert_true(toast.is_visible_in_tree(), "%s: aviso visivel" % why)
	var got: String = str(toast.call(&"get_text"))
	assert_true(got.contains(want), "D-067 %s: aviso \"%s\" contem \"%s\"" % [why, got, want])
	assert_true(_text(toast).contains(want), "%s: \"%s\" visivel num Label" % [why, want])


func test_aviso_mostra_antes_e_depois_de_cada_categoria() -> void:
	var m: Node = await _seeded(5)
	if m == null or not await _to_offer(m):
		fail_test("oferta nao abriu")
		return
	var p: Player = _player(m)
	var order: Array[String] = ["velocidade", "recarga", "vida", "velocidade"]
	for k: int in order.size():
		if k > 0 and not bool(m.call(&"open_augment_offer")):
			fail_test("open_augment_offer falhou")
			return
		var i: int = _index_of(m, order[k])
		if i < 0:
			fail_test("oferta sem %s" % order[k])
			return
		var speed0: float = p.get_stat("move_speed")
		var q0: float = p.cooldown_duration("q")
		var hits0: int = _max_hits(m)
		await _key(KEYS[i])
		var want: String = ""
		match order[k]:
			"velocidade":
				want = "Velocidade %s %s %s m/s" % [_fmt(speed0), ARROW, _fmt(p.get_stat("move_speed"))]
			"recarga":
				want = "Recarga do Q %s %s %s s" % [_fmt(q0), ARROW, _fmt(p.cooldown_duration("q"))]
			"vida":
				want = "Vida %d %s %d acertos" % [hits0, ARROW, _max_hits(m)]
		_expect_toast(m, want, "escolha %d (%s)" % [k + 1, order[k]])


func test_aviso_aparece_dura_e_some_sem_pausar() -> void:
	var m: Node = await _from_menu()
	if m == null:
		return
	var toast: Control = _toast(m)
	if toast == null:
		return
	assert_false(toast.is_visible_in_tree(), "sem escolha, sem aviso")
	if not await _to_offer(m):
		fail_test("oferta nao abriu")
		return
	await _key(KEY_1)
	assert_true(toast.is_visible_in_tree(), "aviso aparece logo depois da escolha")
	assert_true(str(toast.call(&"get_text")).contains(ARROW), "aviso mostra antes %s depois" % ARROW)
	assert_true(_mouse_transparent(toast), "aviso nao pega mouse")
	var clock: MatchClock = m.call(&"get_clock") as MatchClock
	var t0: float = clock.elapsed
	await wait_physics_frames(_frames(TOAST_MIN_SECONDS))
	assert_true(toast.is_visible_in_tree(), "aviso fica pelo menos %.0f s" % TOAST_MIN_SECONDS)
	assert_gt(clock.elapsed, t0, "o aviso nao pausa a partida")
	await wait_physics_frames(_frames(TOAST_MAX_SECONDS - TOAST_MIN_SECONDS) + 2)
	assert_false(toast.is_visible_in_tree(), "aviso some ate %.0f s" % TOAST_MAX_SECONDS)


func test_aviso_no_clique_da_carta_e_troca_na_proxima_escolha() -> void:
	var m: Node = await _seeded(6)
	if m == null or not await _to_offer(m):
		fail_test("oferta nao abriu")
		return
	var toast: Control = _toast(m)
	if toast == null:
		return
	var buttons: Array[Button] = _overlay_buttons(m)
	if buttons.size() < 3:
		fail_test("cartas ausentes")
		return
	buttons[2].pressed.emit()
	await wait_physics_frames(1)
	var first: String = str(toast.call(&"get_text"))
	assert_true(toast.is_visible_in_tree() and first.contains(ARROW), "aviso com antes %s depois (\"%s\")" % [ARROW, first])
	m.call(&"open_augment_offer")
	## Escolhe uma categoria diferente da primeira: o texto precisa mudar.
	var cat0: String = _cat(_chosen(m)[0])
	var k: int = 0
	for j: int in _offer(m).size():
		if _cat(_offer(m)[j]) != cat0:
			k = j
			break
	await _key(KEYS[k])
	assert_ne(str(toast.call(&"get_text")), first, "o aviso mostra a escolha nova")
