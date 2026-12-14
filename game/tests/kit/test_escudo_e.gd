extends "res://tests/_support/contract_test.gd"
## D-105: no Kiting o E deixa de ser a Lanca da Mare e vira um escudo ("Escudo da Maré"):
## ao apertar (sem alvo), por ~2 s, bloqueia todos os projeteis de monstros que a atingiriam
## (tiro de fogo, gosma, projetil atordoante); nao bloqueia corpo a corpo; recarga ~8 s;
## visual de bolha d'agua e som proprio. No Reflexo o E continua a Investida (D-099).
## Contrato: tests/CONTRATO_monstros_escudo.md.

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const REFLEXO: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const KIT: String = "res://data/kit_jogavel.tres"
const ELO: String = "ouro"
const FAR_ENEMY: Array = [-10, 0, -10]
const SHIELD_METHODS: PackedStringArray = ["cast_e", "is_e_shield_up", "get_e_shield_left", "cooldown_remaining",
	"cooldown_duration", "is_stunned", "is_slowed"]
const HUD_NAME: String = "Escudo da Maré"


# --- apoio ----------------------------------------------------------------------

func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _frames(seconds: float) -> int:
	return int(round(seconds * _tps()))


func _step(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _until(cond: Callable, seconds: float) -> bool:
	for i: int in _frames(seconds):
		if cond.call():
			return true
		await _step(1)
	return bool(cond.call())


func _kv(field: String) -> float:
	var k: Resource = load(KIT)
	if k == null:
		fail_test("contrato: falta %s" % KIT)
		return NAN
	return num(k, field)


static func _g(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _logs(ev: String) -> Array[Dictionary]:
	return Log.find("combat", ev)


func _sfx(ev: String) -> int:
	return Log.find("sfx", ev).size()


func _mode(extra: Dictionary = {}) -> Node:
	var cfg: Dictionary = {"elo": ELO, "player_pos": [0, 0, 0], "enemies": [FAR_ENEMY], "enemies_passive": true, "pickups": false}
	cfg.merge(extra, true)
	var m: Node = spawn_mode(KITING, cfg)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	if not need_method(m, "get_player") or not need_method(m, "get_run"):
		return null
	var p: Node = m.call(&"get_player") as Node
	for meth: String in SHIELD_METHODS:
		if not need_method(p, meth):
			return null
	await _step(2)
	return m


func _hero(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _need_monster_api(m: Node) -> bool:
	for meth: String in ["fire_goo", "fire_stun", "spawn_puddle", "get_goo_throws", "get_puddles", "get_params"]:
		if not need_method(m, meth):
			return false
	return true


func _record_hits(p: Node) -> Array[String]:
	var out: Array[String] = []
	p.connect(&"hit_taken", func(_a: float, kind: String) -> void: out.append(kind))
	return out


static func _has_visible_geometry(n: Node) -> bool:
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		if (g as GeometryInstance3D).is_visible_in_tree():
			return true
	return n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree()


func _shield_fx(m: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var root: Node = m.get_node_or_null(^"Effects")
	if root == null:
		return out
	for c: Node in root.get_children():
		var n: Node3D = c as Node3D
		if n != null and str(n.name).begins_with("EShield") and n.is_visible_in_tree() and _has_visible_geometry(n):
			out.append(n)
	return out


func press(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await _step(1)


# === dados =========================================================================

func test_dados_do_escudo_no_kit() -> void:
	assert_between(_kv("e_shield_seconds"), 1.5, 2.5, "D-105: escudo de ~2 s")
	assert_between(_kv("e_shield_cooldown"), 6.0, 10.0, "D-105: recarga de ~8 s")
	assert_gt(_kv("e_shield_cooldown"), _kv("e_shield_seconds"), "a recarga e maior que a duracao")


# === levantar o escudo ==============================================================

func test_cast_e_sem_alvo_levanta_o_escudo_pelo_tempo_dos_dados() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node3D = _hero(m)
	var casts: Array[String] = []
	p.connect(&"ability_cast", func(slot: String) -> void: casts.append(slot))
	Log.clear_buffer()
	var at: Vector3 = p.global_position
	p.call(&"cast_e")
	assert_true(bool(p.call(&"is_e_shield_up")), "o escudo sobe no mesmo quadro, sem alvo")
	assert_almost_eq(float(p.call(&"get_e_shield_left")), _kv("e_shield_seconds"), 0.001, "dura e_shield_seconds")
	assert_almost_eq(float(p.call(&"cooldown_duration", "e")), _kv("e_shield_cooldown"), 0.001, "recarga e_shield_cooldown")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "e")), _kv("e_shield_cooldown"), 0.001, "entra na recarga inteira")
	assert_eq(casts, ["e"], "ability_cast('e')")
	var ab: Array[Dictionary] = _logs("ability")
	assert_eq(ab.size(), 1, "log combat/ability")
	if ab.size() == 1:
		var d: Dictionary = ab[0].get("data", {}) as Dictionary
		assert_eq(str(d.get("slot", "")), "e")
		assert_eq(str(d.get("kind", "")), "shield", "kind = shield")
	assert_eq(_sfx("ability_e"), 1, "som do E (ability_e)")
	await _step(1)
	assert_eq(_shield_fx(m).size(), 1, "visual Effects/EShield* enquanto o escudo esta de pe")
	await _step(_frames(_kv("e_shield_seconds")) - 3)
	assert_true(bool(p.call(&"is_e_shield_up")), "ainda de pe 2 quadros antes do fim")
	await _step(4)
	assert_false(bool(p.call(&"is_e_shield_up")), "cai em e_shield_seconds (+-2 quadros)")
	assert_eq(_logs("e_shield_end").size(), 1, "log combat/e_shield_end")
	await _step(1)
	assert_eq(_shield_fx(m).size(), 0, "o visual some quando o escudo cai")
	assert_lt(_g(p.global_position, at), 0.01, "o escudo nao mexe a heroina")


func test_cast_e_com_alvo_tambem_e_o_escudo_e_nao_empurra() -> void:
	var m: Node = await _mode({"enemies": [[2.5, 0, 0]]})
	if m == null:
		return
	var p: Node3D = _hero(m)
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	var start: Vector3 = e.global_position
	p.call(&"cast_e", e)
	assert_true(bool(p.call(&"is_e_shield_up")), "cast_e(alvo) tambem levanta o escudo (o alvo e ignorado)")
	await _step(30)
	assert_lt(_g(e.global_position, start), 0.01, "o E nao empurra mais ninguem (a Lanca saiu)")


func test_tecla_e_no_kiting_levanta_o_escudo_sem_alvo() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node3D = _hero(m)
	await press(KEY_E)
	assert_true(bool(p.call(&"is_e_shield_up")), "tecla E (ability_e) no Kiting: escudo, sem precisar de alvo")
	assert_gt(float(p.call(&"cooldown_remaining", "e")), 0.0, "e entra em recarga")


func test_em_recarga_nao_levanta_de_novo() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node3D = _hero(m)
	p.call(&"cast_e")
	await _until(func() -> bool: return not bool(p.call(&"is_e_shield_up")), 3.0)
	Log.clear_buffer()
	p.call(&"cast_e")
	await _step(1)
	assert_false(bool(p.call(&"is_e_shield_up")), "em recarga o E nao levanta o escudo")
	assert_eq(_logs("ability").size(), 0, "em recarga nada sai")
	assert_eq(_sfx("ability_e"), 0, "em recarga nao toca som")


func test_recarga_do_escudo_vale_carta_e_aprimoramento_de_recarga() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node3D = _hero(m)
	var aug: Augment = Augment.new()
	var effs: Array[Dictionary] = [{"stat": "cooldown_mult", "op": Augment.OP_MUL, "value": 0.7}]
	aug.effects = effs
	p.call(&"apply_augment", aug)
	assert_almost_eq(float(p.call(&"cooldown_duration", "e")), _kv("e_shield_cooldown") * 0.7, 0.001,
		"carta de Recarga (D-067): e_shield_cooldown x cooldown_mult")
	var item: Resource = PickupSet.get_default().get_item("recarga")
	if item == null or not need_method(p, "start_buff"):
		fail_test("pre-condicao: aprimoramento 'recarga' (D-093)")
		return
	p.call(&"start_buff", item, 20.0)
	var want: float = _kv("e_shield_cooldown") * 0.7 * float(item.get("buff_mult"))
	assert_almost_eq(float(p.call(&"cooldown_duration", "e")), want, 0.001, "aprimoramento de recarga (D-093) tambem vale")
	p.call(&"cast_e")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "e")), want, 0.001, "usar poe a recarga reduzida")


func test_reinicio_de_fase_derruba_o_escudo_e_zera_a_recarga() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node3D = _hero(m)
	p.call(&"cast_e")
	await _step(2)
	(m.call(&"get_run") as Object).call(&"on_player_hit", "auto")
	await _step(2)
	assert_false(bool(p.call(&"is_e_shield_up")), "o reinicio derruba o escudo (D-037)")
	assert_eq(float(p.call(&"cooldown_remaining", "e")), 0.0, "o reinicio zera a recarga (D-037)")
	assert_eq(_shield_fx(m).size(), 0, "sem visual do escudo depois do reinicio")


func test_visual_do_escudo_acompanha_a_heroina_e_vem_do_pool() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node3D = _hero(m)
	var root: Node = m.get_node_or_null(^"Effects")
	var before: int = root.get_child_count() if root != null else -1
	p.call(&"cast_e")
	p.call(&"command_move", Vector3(3, 0, 0))
	await _step(20)
	var fx: Array[Node3D] = _shield_fx(m)
	assert_eq(fx.size(), 1, "um visual do escudo")
	if fx.size() == 1:
		assert_lt(_g(fx[0].global_position, p.global_position), 0.6, "a bolha acompanha a heroina andando")
	assert_eq(root.get_child_count() if root != null else -1, before, "sem nos novos em Effects (pool)")


# === o que bloqueia =================================================================

func test_bloqueia_o_tiro_do_atirador() -> void:
	var r: float = num(Difficulty.params("bronze"), "ranged_attack_range")
	var m: Node = spawn_mode(KITING, {"elo": "bronze", "player_pos": [0, 0, 0], "pickups": false,
		"enemies": [{"pos": [r + 1.0, 0, 0], "type": "ranged"}]})
	if m == null:
		return
	m.set("auto_navigate", false)
	await _step(2)
	var p: Node3D = _hero(m)
	for meth: String in SHIELD_METHODS:
		if not need_method(p, meth):
			return
	var hits: Array[String] = _record_hits(p)
	Log.clear_buffer()
	var fired: bool = await _until(func() -> bool: return not Log.find("combat", "projectile_fired").is_empty(), 8.0)
	assert_true(fired, "pre-condicao: o atirador disparou")
	if not fired:
		return
	p.call(&"cast_e")
	await _until(func() -> bool: return (m.call(&"get_projectiles") as Array).is_empty(), 2.0)
	assert_eq(hits.size(), 0, "o escudo bloqueia o tiro: sem acerto")
	assert_eq(int((m.call(&"get_run") as Object).get("phase_restarts")), 0, "a fase nao reinicia")
	var blocked: Array[Dictionary] = _logs("projectile_blocked")
	assert_eq(blocked.size(), 1, "log combat/projectile_blocked")
	if blocked.size() == 1:
		assert_eq(str((blocked[0].get("data", {}) as Dictionary).get("kind", "")), "fire", "kind = fire")
	assert_eq(Log.find("combat", "projectile_hit").size(), 0, "nao houve projectile_hit")
	assert_eq(_sfx("e_shield_block"), 1, "som e_shield_block")


func test_bloqueia_varios_projeteis_atordoantes_sem_gastar() -> void:
	var m: Node = await _mode()
	if m == null or not _need_monster_api(m):
		return
	var p: Node3D = _hero(m)
	Log.clear_buffer()
	p.call(&"cast_e")
	m.call(&"fire_stun", Vector3(3, 0, 0), p.global_position)
	m.call(&"fire_stun", Vector3(0, 0, -3.5), p.global_position)
	var both: bool = await _until(func() -> bool: return _logs("projectile_blocked").size() >= 2 \
		or bool(p.call(&"is_stunned")) or not bool(p.call(&"is_e_shield_up")), 2.5)
	assert_true(both, "os dois chegaram")
	assert_true(bool(p.call(&"is_e_shield_up")), "o escudo continua de pe depois de bloquear (nao gasta)")
	assert_false(bool(p.call(&"is_stunned")), "o escudo bloqueia os atordoantes")
	var blocked: Array[Dictionary] = _logs("projectile_blocked")
	assert_eq(blocked.size(), 2, "os dois bloqueados (o escudo nao gasta ao bloquear)")
	for b: Dictionary in blocked:
		assert_eq(str((b.get("data", {}) as Dictionary).get("kind", "")), "stun", "kind = stun")
	assert_eq(Log.find("combat", "stun_hit").size(), 0, "sem stun_hit")
	assert_eq(_sfx("e_shield_block"), 2, "um som e_shield_block por bloqueio")


func test_depois_que_o_escudo_cai_o_atordoante_acerta() -> void:
	var m: Node = await _mode()
	if m == null or not _need_monster_api(m):
		return
	var p: Node3D = _hero(m)
	p.call(&"cast_e")
	await _until(func() -> bool: return not bool(p.call(&"is_e_shield_up")), 3.0)
	m.call(&"fire_stun", Vector3(4, 0, 0), p.global_position)
	var ok: bool = await _until(func() -> bool: return bool(p.call(&"is_stunned")), 2.0)
	assert_true(ok, "sem escudo, o atordoante acerta")


func test_bloqueia_a_gosma_que_cairia_nela() -> void:
	var m: Node = await _mode()
	if m == null or not _need_monster_api(m):
		return
	var p: Node3D = _hero(m)
	var hits: Array[String] = _record_hits(p)
	Log.clear_buffer()
	var t: Node3D = m.call(&"fire_goo", Vector3(8, 0, 0), p.global_position) as Node3D
	if t == null or not need_method(t, "get_time_left"):
		fail_test("fire_goo devolve a gosma")
		return
	await _until(func() -> bool: return float(t.call(&"get_time_left")) <= 0.3, 4.0)
	p.call(&"cast_e")
	await _step(_frames(0.6))
	assert_eq((m.call(&"get_puddles") as Array).size(), 0, "o escudo bloqueia a gosma: nenhuma poca onde ela cairia")
	assert_eq(_logs("goo_blocked").size(), 1, "log combat/goo_blocked")
	assert_eq(_sfx("e_shield_block"), 1, "som e_shield_block")
	assert_false(bool(p.call(&"is_slowed")), "sem lentidao")
	assert_eq(hits.size(), 0, "sem tique")


func test_nao_bloqueia_gosma_que_cai_longe_dela() -> void:
	var m: Node = await _mode()
	if m == null or not _need_monster_api(m):
		return
	var p: Node3D = _hero(m)
	Log.clear_buffer()
	var t: Node3D = m.call(&"fire_goo", Vector3(9, 0, 0), Vector3(6, 0, 4)) as Node3D
	if t == null or not need_method(t, "get_time_left"):
		fail_test("fire_goo devolve a gosma")
		return
	await _until(func() -> bool: return float(t.call(&"get_time_left")) <= 0.3, 4.0)
	p.call(&"cast_e")
	await _step(_frames(0.6))
	assert_eq((m.call(&"get_puddles") as Array).size(), 1, "gosma longe dela cai e vira poca mesmo com o escudo de pe")
	assert_eq(_logs("goo_blocked").size(), 0, "nada bloqueado longe dela")


func test_nao_remove_poca_nem_protege_dela() -> void:
	var m: Node = await _mode()
	if m == null or not _need_monster_api(m):
		return
	var p: Node3D = _hero(m)
	m.call(&"spawn_puddle", Vector3(2.5, 0, 0), 10.0)
	p.call(&"cast_e")
	await _step(2)
	assert_eq((m.call(&"get_puddles") as Array).size(), 1, "o escudo nao remove a poca")
	p.call(&"command_move", Vector3(2.5, 0, 0))
	var ok: bool = await _until(func() -> bool: return bool(p.call(&"is_slowed")), 2.0)
	assert_true(ok, "com escudo, pisar na poca ainda deixa lenta (o escudo so bloqueia projeteis)")


func test_nao_bloqueia_corpo_a_corpo() -> void:
	var m: Node = await _mode({"enemies": [[1.6, 0, 0]], "enemies_passive": false, "elo": "bronze"})
	if m == null:
		return
	var p: Node3D = _hero(m)
	var hits: Array[String] = _record_hits(p)
	p.call(&"cast_e")
	# O acerto reinicia a fase (e o reinicio derruba o escudo): o estado do escudo e lido no
	# quadro anterior ao acerto.
	var up_before_hit: bool = false
	for i: int in _frames(3.0):
		var up: bool = bool(p.call(&"is_e_shield_up"))
		await _step(1)
		if not hits.is_empty():
			up_before_hit = up
			break
		if not up:
			break
	assert_eq(hits.size(), 1, "o golpe corpo a corpo acerta")
	assert_true(up_before_hit, "... com o escudo de pe (nao bloqueia corpo a corpo)")
	if not hits.is_empty():
		assert_eq(hits[0], "auto", "acerto corpo a corpo (auto)")


# === HUD ===========================================================================

func _slot_texts(m: Node) -> String:
	if not need_method(m, "get_hud"):
		return ""
	var hud: Node = m.call(&"get_hud") as Node
	if hud == null or not need_method(hud, "get_slot"):
		return ""
	var slot: Node = hud.call(&"get_slot", "e") as Node
	if slot == null:
		fail_test("HUD sem slot e")
		return ""
	var out: PackedStringArray = PackedStringArray()
	for l: Node in slot.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return " | ".join(out)


func test_hud_kiting_mostra_escudo_da_mare_no_e() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var texts: String = _slot_texts(m)
	assert_true(texts.contains(HUD_NAME), "slot E do Kiting chama '%s' (%s)" % [HUD_NAME, texts])
	assert_false(texts.contains("Lança"), "sem 'Lança da Maré' no Kiting")


# === Reflexo (guarda D-099) ========================================================

func test_reflexo_e_continua_a_investida() -> void:
	var m: Node = spawn_mode(REFLEXO, {"elo": ELO, "spawn": "manual", "player_pos": [0, 0, 0], "max_hits": 999,
		"augments": "off"})
	if m == null:
		return
	await _step(3)
	var p: Node3D = m.call(&"get_player") as Node3D
	assert_true(bool(p.get("e_dash_enabled")), "no Reflexo o E e o dash")
	assert_almost_eq(float(p.call(&"cooldown_duration", "e")), _kv("e_dash_cooldown"), 0.001, "recarga do dash")
	Log.clear_buffer()
	p.call(&"cast_e_dash", p.global_position + Vector3(4, 0, 0))
	await _step(2)
	var dash: int = 0
	for e: Dictionary in Log.find("combat", "ability"):
		if str((e.get("data", {}) as Dictionary).get("kind", "")) == "dash":
			dash += 1
	assert_eq(dash, 1, "a Investida continua (D-099)")
	if p.has_method(&"is_e_shield_up"):
		assert_false(bool(p.call(&"is_e_shield_up")), "no Reflexo o E nao levanta escudo")
	var texts: String = _slot_texts(m)
	assert_true(texts.contains("Investida"), "slot E do Reflexo continua 'Investida' (%s)" % texts)
