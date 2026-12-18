extends "res://tests/_support/contract_test.gd"
## D-157 (emenda a D-133): as tres melhorias (velocidade de movimento, velocidade de ataque e reducao de
## recarga) caem dos monstros (chance da D-133) e dos chefes (queda garantida) e viram PILHAS PERMANENTES
## na partida: nao expiram, acumulam com retorno decrescente e teto por atributo em dados, nunca passam
## dos limites de sanidade; reiniciar a fase mantem as pilhas, partida nova comeca sem elas; o HUD mostra
## as pilhas (linguagem da D-137). A curva de progressao e as faixas dos robos com quedas ficam em
## tests/balanceamento/test_balanceamento_melhorias_d157.gd.
## Contrato: tests/CONTRATO_melhorias_d157.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const DATA: String = "res://data/coletaveis_kiting.tres"
const PLAYER_SCRIPT: String = "res://src/core/player.gd"
const AUGMENTS: String = "res://data/aprimoramentos.tres"
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const LOG_CAT: String = "pickup"
const MAP_SEED: int = 1001
const FRAME: float = 1.0 / 60.0
const EPS: float = 0.0005

const VELOCIDADE: String = "velocidade"
const ATAQUE: String = "ataque"
const RECARGA: String = "recarga"
const IDS: PackedStringArray = [VELOCIDADE, ATAQUE, RECARGA]
const KIND_BUFF: String = "aprimoramento"
## Atributo de cada melhoria (os mesmos da D-093).
const STAT: Dictionary = {VELOCIDADE: "move_speed", ATAQUE: "attack_speed", RECARGA: "cooldown_mult"}
const SLOTS: PackedStringArray = ["q", "w", "e", "r", "d", "f"]

## Faixas dos dados (D-157). Proposta: velocidade 0,05/0,8/0,18; ataque 0,07/0,8/0,25; recarga 0,06/0,8/0,22.
const BONUS_MIN: float = 0.03
const BONUS_MAX: float = 0.10
const DECAY_MIN: float = 0.6
const DECAY_MAX: float = 0.9
const CAP_RANGE: Dictionary = {VELOCIDADE: [0.10, 0.25], ATAQUE: [0.15, 0.35], RECARGA: [0.12, 0.30]}
## A 1a pilha vale no maximo 40% do teto; 3 pilhas ainda nao chegam ao teto (progressao nao rapida).
const FIRST_STACK_MAX_SHARE: float = 0.4
const STACKS_BELOW_CAP: int = 3
## Limites de sanidade (D-157): movimento < 1,5x; ataque <= 1,5x; recarga >= 0,6x.
const MOVE_FACTOR_MAX: float = 1.5
const ATTACK_FACTOR_MAX: float = 1.5
const COOLDOWN_FACTOR_MIN: float = 0.6
## Chefe: queda garantida de 1 ou 2 melhorias.
const BOSS_DROP_MIN: int = 1
const BOSS_DROP_MAX: int = 2
## Ponto da queda (regras da D-133: ponto andavel mais proximo ate 4 m).
const SNAP_MAX: float = 4.0
const PLAYER_API: PackedStringArray = ["add_upgrade", "get_upgrade_stacks", "get_upgrade_bonus", "reset_upgrades",
	"current_move_speed", "get_attack_interval", "cooldown_duration", "cooldown_remaining"]


func before_each() -> void:
	super()
	Log.clear_buffer()


func _step(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


# === helpers ===================================================================================

func _data() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("contrato D-157: falta %s" % DATA)
		return null
	return load(DATA)


func _item(id: String) -> Resource:
	var d: Resource = _data()
	if d == null or not d.has_method("get_item"):
		fail_test("contrato: PickupSet.get_item(id)")
		return null
	var it: Resource = d.call(&"get_item", id) as Resource
	if it == null:
		fail_test("contrato D-157: %s nao tem a melhoria '%s'" % [DATA, id])
	return it


## [b, d, teto] da melhoria `id` (ou [] falhando).
func _curve(id: String) -> Array:
	var it: Resource = _item(id)
	if it == null:
		return []
	for p: String in ["stack_bonus", "stack_decay", "stack_cap"]:
		if not need_prop(it, p):
			return []
	return [float(it.get("stack_bonus")), float(it.get("stack_decay")), float(it.get("stack_cap"))]


## Bonus de n pilhas: min(teto, b (1 - d^n) / (1 - d)) (D-157).
static func bonus_of(c: Array, n: float) -> float:
	var b: float = float(c[0])
	var d: float = float(c[1])
	var cap: float = float(c[2])
	if n <= 0.0:
		return 0.0
	var raw: float = b * float(n) if absf(1.0 - d) < 1.0e-6 else b * (1.0 - pow(d, n)) / (1.0 - d)
	return minf(cap, raw)


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-14, 0, -14]],
		"enemies_passive": true, "map_seed": MAP_SEED}
	full.merge(cfg, true)
	if full.has("enemies") and full["enemies"] == null:
		full.erase("enemies")  # sem a chave: as levas normais da fase (com chefe, D-134)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_pickups", "get_player", "get_enemies", "get_run", "get_ground_height", "is_walkable"]:
		if not need_method(m, meth):
			return null
	await _step(3)
	return m


func _player(m: Node) -> Node3D:
	if m == null:
		return null
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in PLAYER_API:
		if not need_method(p, meth):
			return null
	return p


func _add(p: Node3D, id: String, n: int = 1) -> void:
	var it: Resource = _item(id)
	if it == null:
		return
	for k: int in n:
		p.call(&"add_upgrade", it)


func _stacks(p: Node3D, id: String) -> int:
	return int(p.call(&"get_upgrade_stacks", id))


func _bonus(p: Node3D, id: String) -> float:
	return float(p.call(&"get_upgrade_bonus", id))


func _place(m: Node, p: Node3D, x: float, z: float) -> void:
	p.call(&"stop")
	p.global_position = Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
	p.reset_physics_interpolation()


static func _ground(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Solta `id` perto da heroina (pelo caminho real da queda) e a poe em cima ate coletar. true = coletou.
func _drop_and_collect(m: Node, p: Node3D, id: String, x: float, z: float) -> bool:
	var pk: Node = m.call(&"get_pickups") as Node
	if pk == null or not need_method(pk, "drop_item"):
		return false
	var i: int = int(pk.call(&"drop_item", id, x, z))
	if i < 0:
		fail_test("drop_item('%s') devolveu -1" % id)
		return false
	await _step(1)
	var q: Vector3 = pk.call(&"get_point", i) as Vector3
	_place(m, p, q.x, q.z)
	for k: int in 3:
		await get_tree().physics_frame
		if not bool(pk.call(&"is_available", i)):
			return true
	return false


func _kill_regulars(m: Node) -> void:
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		var u: Node = e as Node
		if u == null or not is_instance_valid(u) or CHEFE.is_boss(u):
			continue
		if u.has_method(&"is_dead") and bool(u.call(&"is_dead")):
			continue
		u.call(&"take_damage", 1.0e9, true)


## Mata os comuns da fase ate o chefe entrar; devolve o chefe (ou null, falhando).
func _call_boss(m: Node) -> Node3D:
	for k: int in 6:
		_kill_regulars(m)
		await _step(2)
		var b: Node3D = m.call(&"get_boss") as Node3D if m.has_method(&"get_boss") else null
		if b != null:
			return b
	fail_test("D-134: limpos os comuns, o chefe nao entrou")
	return null


func _dropped(boss_only: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in Log.find(LOG_CAT, "dropped"):
		var d: Dictionary = ev["data"] as Dictionary
		if not boss_only or bool(d.get("boss", false)):
			out.append(d)
	return out


static func _numbers_in(text: String) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var re: RegEx = RegEx.create_from_string("\\d+")
	for mt: RegExMatch in re.search_all(text):
		out.append(int(mt.get_string()))
	return out


## Entradas do HUD de pilhas: {upgrade_id: Control}.
func _hud_entries(m: Node) -> Dictionary:
	var out: Dictionary = {}
	var root: Node = m.find_child("UpgradeStacks", true, false)
	if root == null:
		fail_test("contrato D-157: falta o Control 'UpgradeStacks' no HUD do modo")
		return out
	if not (root is Control):
		fail_test("contrato D-157: UpgradeStacks e um Control")
		return out
	for n: Node in root.find_children("*", "Control", true, false):
		if n.has_meta(&"upgrade_id"):
			out[str(n.get_meta(&"upgrade_id"))] = n
	return out


func _entry_text(c: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var nodes: Array[Node] = [c]
	nodes.append_array(c.find_children("*", "Label", true, false))
	for n: Node in nodes:
		var l: Label = n as Label
		if l != null and l.is_visible_in_tree():
			parts.append(l.text)
	return " ".join(parts)


# === dados =====================================================================================

func test_dados_das_melhorias_d157() -> void:
	var d: Resource = _data()
	if d == null:
		return
	assert_false("buff_seconds" in d, "D-157: PickupSet.buff_seconds saiu (as melhorias nao tem duracao)")
	if need_prop(d, "boss_drop_count"):
		assert_between(int(d.get("boss_drop_count")), BOSS_DROP_MIN, BOSS_DROP_MAX,
			"D-157: o chefe solta %d a %d melhorias garantidas" % [BOSS_DROP_MIN, BOSS_DROP_MAX])
	for id: String in IDS:
		var it: Resource = _item(id)
		if it == null:
			continue
		assert_eq(str(it.get("kind")), KIND_BUFF, "%s continua do tipo aprimoramento" % id)
		if need_prop(it, "buff_stat"):
			assert_eq(str(it.get("buff_stat")), str(STAT[id]), "%s: atributo" % id)
		var c: Array = _curve(id)
		if c.is_empty():
			continue
		var rng: Array = CAP_RANGE[id]
		assert_between(float(c[0]), BONUS_MIN, BONUS_MAX, "%s: bonus da 1a pilha (stack_bonus)" % id)
		assert_between(float(c[1]), DECAY_MIN, DECAY_MAX, "%s: cada pilha vale stack_decay da anterior" % id)
		assert_between(float(c[2]), float(rng[0]), float(rng[1]), "%s: teto (stack_cap)" % id)
		assert_lte(float(c[0]), float(c[2]) * FIRST_STACK_MAX_SHARE, "%s: a 1a pilha vale no maximo 40%% do teto" % id)
		assert_lt(bonus_of(c, float(STACKS_BELOW_CAP)), float(c[2]) - EPS, "%s: 3 pilhas ainda nao chegam ao teto" % id)
	# Sanidade com o teto cheio.
	var cv: Array = _curve(VELOCIDADE)
	var ca: Array = _curve(ATAQUE)
	var cr: Array = _curve(RECARGA)
	if not cv.is_empty():
		assert_lt(1.0 + float(cv[2]), MOVE_FACTOR_MAX, "teto de velocidade de movimento < 1,5x")
	if not ca.is_empty():
		assert_lte(1.0 + float(ca[2]), ATTACK_FACTOR_MAX, "teto de velocidade de ataque <= 1,5x")
	if not cr.is_empty():
		assert_gte(1.0 - float(cr[2]), COOLDOWN_FACTOR_MIN, "recarga com o teto >= 0,6x")


func test_sem_aprimoramento_temporario() -> void:
	var m: Node = await _mode()
	var p: Node3D = m.call(&"get_player") as Node3D if m != null else null
	if p == null:
		return
	assert_false(p.has_method(&"start_buff"), "D-157: Player.start_buff saiu (nada de aprimoramento com tempo)")
	assert_false(p.has_method(&"get_buff_time_left"), "D-157: Player.get_buff_time_left saiu")


# === pilhas: formula, efeito, sanidade =========================================================

func test_bonus_acumula_com_retorno_decrescente_ate_o_teto() -> void:
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null:
		return
	for id: String in IDS:
		var c: Array = _curve(id)
		if c.is_empty():
			return
		assert_eq(_stacks(p, id), 0, "%s: comeca sem pilhas" % id)
		assert_almost_eq(_bonus(p, id), 0.0, EPS, "%s: sem bonus" % id)
		var prev_bonus: float = 0.0
		var prev_gain: float = INF
		var reached: int = -1
		for n: int in range(1, 21):
			_add(p, id)
			assert_eq(_stacks(p, id), n, "%s: %d pilhas" % [id, n])
			var b: float = _bonus(p, id)
			assert_almost_eq(b, bonus_of(c, float(n)), EPS, "%s: bonus de %d pilhas = min(teto, b(1-d^n)/(1-d))" % [id, n])
			assert_lte(b, float(c[2]) + EPS, "%s: nunca passa do teto" % id)
			var gain: float = b - prev_bonus
			if b < float(c[2]) - EPS:
				assert_gt(gain, 0.0, "%s: a pilha %d ainda soma" % [id, n])
				assert_lt(gain, prev_gain + EPS, "%s: a pilha %d vale menos que a anterior" % [id, n])
			elif reached < 0:
				reached = n
			prev_gain = gain
			prev_bonus = b
		assert_gt(reached, STACKS_BELOW_CAP, "%s: o teto so chega depois de %d pilhas (chegou com %d)" % [id, STACKS_BELOW_CAP, reached])
		assert_almost_eq(_bonus(p, id), float(c[2]), EPS, "%s: 20 pilhas = teto" % id)


func test_pilhas_mudam_os_atributos() -> void:
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null:
		return
	var speed: float = num(p, "move_speed")
	var cd: float = num(p, "attack_cooldown")
	var base_cd: Dictionary = {}
	for s: String in SLOTS:
		base_cd[s] = float(p.call(&"cooldown_duration", s))
	_add(p, VELOCIDADE, 3)
	_add(p, ATAQUE, 2)
	_add(p, RECARGA, 4)
	var bv: float = _bonus(p, VELOCIDADE)
	var ba: float = _bonus(p, ATAQUE)
	var br: float = _bonus(p, RECARGA)
	assert_gt(bv, 0.0, "pre-condicao: bonus de velocidade")
	assert_almost_eq(float(p.call(&"current_move_speed")), speed * (1.0 + bv), EPS, "velocidade = base x (1 + bonus)")
	assert_almost_eq(float(p.call(&"get_attack_interval")), cd / (1.0 + ba), EPS, "intervalo = base / (1 + bonus)")
	for s: String in SLOTS:
		assert_almost_eq(float(p.call(&"cooldown_duration", s)), float(base_cd[s]) * (1.0 - br), EPS,
			"recarga de %s = base x (1 - bonus)" % s)
	assert_almost_eq(num(p, "move_speed"), speed, EPS, "move_speed continua o valor base do nivel")
	assert_almost_eq(num(p, "attack_cooldown"), cd, EPS, "attack_cooldown continua o valor base do nivel")
	# Multiplica com a arma (D-093/D-116), com a carta de recarga (D-067) e com o W (D-069).
	var arsenal: Resource = load("res://data/arsenal.tres")
	var besta: Resource = arsenal.call(&"get_weapon", "besta_rapida") as Resource if arsenal != null else null
	if besta != null:
		p.call(&"equip_weapon", besta)
		assert_almost_eq(float(p.call(&"get_attack_interval")), cd / (float(besta.get("attack_speed_mult")) * (1.0 + ba)), EPS,
			"besta x melhoria de ataque")
	var aug: Resource = null
	for v: Variant in (load(AUGMENTS) as Resource).get("augments") as Array:
		if str((v as Resource).get("id")) == "recarga_comum":
			aug = v as Resource
	if aug != null:
		p.call(&"apply_augment", aug)
		for s: String in SLOTS:
			assert_almost_eq(float(p.call(&"cooldown_duration", s)), float(base_cd[s]) * 0.8 * (1.0 - br), EPS,
				"carta -20%% x melhoria em %s" % s)
	var kit: Resource = p.get("kit") as Resource
	p.call(&"cast_w")
	await _step(1)
	assert_almost_eq(float(p.call(&"current_move_speed")), speed * (1.0 + float(kit.get("w_speed_bonus"))) * (1.0 + bv), EPS,
		"W x melhoria de velocidade")


func test_limites_de_sanidade_com_muitas_pilhas() -> void:
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null:
		return
	var speed: float = num(p, "move_speed")
	var cd: float = num(p, "attack_cooldown")
	var base_cd: Dictionary = {}
	for s: String in SLOTS:
		base_cd[s] = float(p.call(&"cooldown_duration", s))
	for id: String in IDS:
		_add(p, id, 200)
	assert_lt(float(p.call(&"current_move_speed")), speed * MOVE_FACTOR_MAX, "200 pilhas: velocidade < 1,5x a base")
	assert_gte(float(p.call(&"get_attack_interval")), cd / ATTACK_FACTOR_MAX - EPS, "200 pilhas: ataque no maximo 1,5x mais rapido")
	for s: String in SLOTS:
		assert_gte(float(p.call(&"cooldown_duration", s)), float(base_cd[s]) * COOLDOWN_FACTOR_MIN - EPS,
			"200 pilhas: recarga de %s >= 0,6x a base" % s)
	for id: String in IDS:
		var c: Array = _curve(id)
		if not c.is_empty():
			assert_almost_eq(_bonus(p, id), float(c[2]), EPS, "%s: preso no teto" % id)


func test_velocidade_real_com_pilhas() -> void:
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null:
		return
	_add(p, VELOCIDADE, 4)
	var want: float = num(p, "move_speed") * (1.0 + _bonus(p, VELOCIDADE))
	var start: Vector3 = p.global_position
	p.call(&"command_move", start + Vector3(8.0, 0.0, 0.0))
	await _step(2)
	var a: Vector3 = p.global_position
	await _step(30)
	assert_almost_eq(_ground(p.global_position, a), want * 30.0 * FRAME, 0.05, "anda mais rapido de verdade com as pilhas")


func test_recarga_real_com_pilhas() -> void:
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null:
		return
	var kit: Resource = p.get("kit") as Resource
	_add(p, RECARGA, 2)
	var f: float = 1.0 - _bonus(p, RECARGA)
	p.call(&"cast_w")
	assert_almost_eq(float(p.call(&"cooldown_remaining", "w")), float(kit.get("w_cooldown")) * f, EPS, "W com a recarga reduzida")


# === coleta: permanente, sem tempo =============================================================

func test_coletar_soma_uma_pilha_que_nao_expira() -> void:
	var m: Node = await _mode({"pickup_lifetime_seconds": 600.0})
	var p: Node3D = _player(m)
	if p == null:
		return
	var c: Array = _curve(VELOCIDADE)
	if c.is_empty():
		return
	assert_true(await _drop_and_collect(m, p, VELOCIDADE, 5.0, 0.0), "coletou a melhoria de velocidade")
	assert_eq(_stacks(p, VELOCIDADE), 1, "coletar soma 1 pilha")
	assert_almost_eq(_bonus(p, VELOCIDADE), bonus_of(c, 1.0), EPS, "bonus da 1a pilha")
	var speed1: float = float(p.call(&"current_move_speed"))
	await _step(60 * 25)  # 25 s: mais que os 20 s do antigo aprimoramento
	assert_eq(_stacks(p, VELOCIDADE), 1, "D-157: a pilha nao expira")
	assert_almost_eq(float(p.call(&"current_move_speed")), speed1, EPS, "o bonus continua depois de 25 s")
	assert_true(await _drop_and_collect(m, p, VELOCIDADE, 0.0, 5.0), "coletou outra")
	assert_eq(_stacks(p, VELOCIDADE), 2, "a segunda soma (nao renova)")
	assert_almost_eq(_bonus(p, VELOCIDADE), bonus_of(c, 2.0), EPS, "bonus de 2 pilhas")
	assert_eq(_stacks(p, ATAQUE), 0, "as outras melhorias nao mudam")
	assert_eq(Log.find(LOG_CAT, "buff_start").size(), 0, "D-157: sem buff_start")
	assert_eq(Log.find(LOG_CAT, "buff_end").size(), 0, "D-157: sem buff_end")
	var ev: Array[Dictionary] = Log.find(LOG_CAT, "upgrade")
	assert_eq(ev.size(), 2, "log pickup/upgrade a cada pilha")
	if ev.size() == 2:
		var d: Dictionary = ev[1]["data"] as Dictionary
		assert_eq(str(d.get("id", "")), VELOCIDADE, "upgrade.id")
		assert_eq(int(d.get("stacks", -1)), 2, "upgrade.stacks")
		assert_almost_eq(float(d.get("bonus", -1.0)), bonus_of(c, 2.0), EPS, "upgrade.bonus")


func test_reinicio_de_fase_mantem_as_pilhas() -> void:
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null:
		return
	_add(p, VELOCIDADE, 2)
	_add(p, RECARGA, 1)
	var bv: float = _bonus(p, VELOCIDADE)
	await _step(1)
	p.call(&"take_hit", 1.0, "teste", "auto")
	await _step(2)
	assert_gte(int((m.call(&"get_run") as Object).get("phase_restarts")), 1, "o acerto reiniciou a fase (D-023)")
	assert_eq(_stacks(p, VELOCIDADE), 2, "D-157: reiniciar a fase mantem as pilhas de velocidade")
	assert_eq(_stacks(p, RECARGA), 1, "D-157: reiniciar a fase mantem as pilhas de recarga")
	assert_almost_eq(float(p.call(&"current_move_speed")), num(p, "move_speed") * (1.0 + bv), EPS,
		"o bonus continua valendo depois do reinicio")


func test_partida_nova_comeca_sem_pilhas() -> void:
	var m1: Node = await _mode()
	var p1: Node3D = _player(m1)
	if p1 == null:
		return
	_add(p1, VELOCIDADE, 3)
	_add(p1, ATAQUE, 3)
	_add(p1, RECARGA, 3)
	m1.queue_free()
	await _step(2)
	var m2: Node = await _mode()
	var p2: Node3D = _player(m2)
	if p2 == null:
		return
	for id: String in IDS:
		assert_eq(_stacks(p2, id), 0, "D-157: partida nova sem pilhas de %s" % id)
	assert_almost_eq(float(p2.call(&"current_move_speed")), num(p2, "move_speed"), EPS, "velocidade base")
	assert_almost_eq(float(p2.call(&"get_attack_interval")), num(p2, "attack_cooldown"), EPS, "intervalo base")
	# reset_upgrades zera (o que a partida nova usa).
	_add(p2, ATAQUE, 2)
	p2.call(&"reset_upgrades")
	assert_eq(_stacks(p2, ATAQUE), 0, "reset_upgrades zera as pilhas")
	assert_almost_eq(_bonus(p2, ATAQUE), 0.0, EPS, "reset_upgrades zera o bonus")


func test_pilhas_nao_vao_para_o_save() -> void:
	var path: String = unique_user_path("d157_save", "json")
	var old: String = ProgressStore.get_default_path()
	ProgressStore.set_default_path(path)
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p != null:
		_add(p, VELOCIDADE, 2)
		await _step(2)
		m.queue_free()
		await _step(2)
	ProgressStore.set_default_path(old)
	if FileAccess.file_exists(path):
		var txt: String = FileAccess.get_file_as_string(path).to_lower()
		assert_false(txt.contains("upgrade") or txt.contains("pilha") or txt.contains("stack"),
			"D-157: as pilhas nao sao salvas entre partidas")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# === queda dos chefes ==========================================================================

func test_chefe_solta_melhorias_garantidas() -> void:
	var d: Resource = _data()
	if d == null or not need_prop(d, "boss_drop_count"):
		return
	var want: int = int(d.get("boss_drop_count"))
	for sub: String in ["misto", "range", "melee"]:
		Log.clear_buffer()
		var m: Node = await _mode({"submode": sub, "enemies": null, "pickup_drop_chance": 0.0,
			"pickup_lifetime_seconds": 600.0})
		if m == null:
			return
		var hero: Node3D = m.call(&"get_player") as Node3D
		hero.call(&"grant_invulnerability", 36000.0)
		var b: Node3D = await _call_boss(m)
		if b == null:
			return
		assert_eq(_dropped().size(), 0, "%s: chance 0: os comuns nao soltaram nada" % sub)
		var death: Vector3 = b.global_position
		b.call(&"take_damage", 1.0e9, true)
		await _step(2)
		var ev: Array[Dictionary] = _dropped(true)
		assert_eq(ev.size(), want, "%s: o chefe solta %d melhoria(s) garantida(s), mesmo com chance 0 (log dropped com boss = true)" % [sub, want])
		for e: Dictionary in ev:
			assert_true(IDS.has(str(e.get("id", ""))), "%s: o chefe solta melhoria (veio '%s')" % [sub, e.get("id", "")])
			assert_eq(str(e.get("kind", "")), KIND_BUFF, "%s: kind aprimoramento" % sub)
			var q: Vector3 = Vector3(float(e.get("x", 0.0)), 0.0, float(e.get("z", 0.0)))
			assert_lte(_ground(q, death), SNAP_MAX, "%s: cai onde o chefe morreu (%.2f m)" % [sub, _ground(q, death)])
			assert_true(bool(m.call(&"is_walkable", q.x, q.z)), "%s: em chao andavel" % sub)
		var pk: Node = m.call(&"get_pickups") as Node
		assert_eq(int(pk.call(&"get_active_count")), want, "%s: as melhorias do chefe estao no chao" % sub)
		m.queue_free()
		await _step(2)


func test_chefe_solta_mesmo_com_o_chao_cheio() -> void:
	var d: Resource = _data()
	if d == null or not need_prop(d, "boss_drop_count") or not need_prop(d, "max_items"):
		return
	var want: int = int(d.get("boss_drop_count"))
	var cap: int = int(d.get("max_items"))
	var m: Node = await _mode({"enemies": null, "pickup_drop_chance": 0.0, "pickup_lifetime_seconds": 600.0})
	if m == null:
		return
	var hero: Node3D = m.call(&"get_player") as Node3D
	hero.call(&"grant_invulnerability", 36000.0)
	var pk: Node = m.call(&"get_pickups") as Node
	if pk == null or not need_method(pk, "drop_item") or not need_method(pk, "get_lifetime_left"):
		return
	# Enche o chao (um item por vez, alguns quadros entre eles: o primeiro e o mais perto de sumir).
	var first: int = -1
	for k: int in cap:
		var a: float = TAU * float(k) / float(cap)
		var i: int = int(pk.call(&"drop_item", IDS[k % 3], cos(a) * 9.0, sin(a) * 9.0))
		if k == 0:
			first = i
		await _step(3)
	assert_eq(int(pk.call(&"get_active_count")), cap, "pre-condicao: chao cheio")
	var b: Node3D = await _call_boss(m)
	if b == null:
		return
	Log.clear_buffer()
	b.call(&"take_damage", 1.0e9, true)
	await _step(2)
	assert_eq(_dropped(true).size(), want, "D-157: com o chao cheio o chefe ainda solta %d melhoria(s)" % want)
	assert_eq(int(pk.call(&"get_active_count")), cap, "continua no teto de itens no chao")
	var exp: Array[Dictionary] = Log.find(LOG_CAT, "expired")
	assert_eq(exp.size(), want, "a queda do chefe tira o(s) item(ns) mais perto de sumir (log expired)")
	if exp.size() >= 1 and first >= 0:
		assert_eq(int((exp[0]["data"] as Dictionary).get("index", -1)), first, "o primeiro a sair e o mais antigo")


func test_chefe_do_survivor_tambem_solta() -> void:
	var m: Node = await _mode({"submode": "survivor", "enemies": null, "pickup_drop_chance": 0.0,
		"pickup_lifetime_seconds": 600.0})
	if m == null:
		return
	var hero: Node3D = m.call(&"get_player") as Node3D
	hero.call(&"grant_invulnerability", 1.0e6)
	var run: Object = m.call(&"get_run") as Object
	var now: float = float((run.get("clock") as Object).get("elapsed"))
	run.call(&"tick", 120.5 - now)
	await _step(5)
	var b: Node3D = m.call(&"get_boss") as Node3D
	assert_not_null(b, "pre-condicao (D-134): chefe do Survivor aos 2 min")
	if b == null:
		return
	Log.clear_buffer()
	b.call(&"take_damage", 1.0e9, true)
	await _step(2)
	assert_gte(_dropped(true).size(), BOSS_DROP_MIN, "D-157: o chefe do Survivor solta melhoria garantida")
	for e: Dictionary in _dropped(true):
		assert_true(IDS.has(str(e.get("id", ""))), "so melhorias (veio '%s')" % e.get("id", ""))


func test_queda_do_chefe_e_deterministica() -> void:
	var runs: Array = []
	for r: int in 2:
		Log.clear_buffer()
		var m: Node = await _mode({"enemies": null, "pickup_drop_chance": 0.0, "pickup_lifetime_seconds": 600.0})
		if m == null:
			return
		(m.call(&"get_player") as Node3D).call(&"grant_invulnerability", 36000.0)
		var b: Node3D = await _call_boss(m)
		if b == null:
			return
		b.call(&"take_damage", 1.0e9, true)
		await _step(2)
		var ids: PackedStringArray = PackedStringArray()
		for e: Dictionary in _dropped(true):
			ids.append(str(e.get("id", "")))
		runs.append(ids)
		m.queue_free()
		await _step(2)
	assert_gt((runs[0] as PackedStringArray).size(), 0, "o chefe soltou melhoria (log dropped com boss = true)")
	assert_eq(runs[0], runs[1], "mesma semente, mesmas mortes: mesmas melhorias do chefe")


# === coleta automatica (so testes e o robo de balanceamento) ===================================

func test_coleta_automatica_aplica_as_melhorias_na_hora() -> void:
	var probe: Node = await _mode({"enemies": []})
	if probe == null:
		return
	var pts: Array = []
	var k: int = 0
	while pts.size() < 6 and k < 400:
		var a: float = float(k) * 2.399963
		var r: float = 10.0 + fposmod(float(k) * 1.7, 20.0)
		var x: float = cos(a) * r
		var z: float = sin(a) * r
		k += 1
		if bool(probe.call(&"is_walkable", x, z)):
			pts.append({"pos": [x, 0.0, z], "type": "melee"})
	probe.queue_free()
	await _step(2)
	Log.clear_buffer()
	var m: Node = await _mode({"enemies": pts, "pickup_drop_chance": 1.0, "pickup_auto_collect": true,
		"unlocked_weapons": ["jato_agua"]})
	var p: Node3D = _player(m)
	if p == null:
		return
	var pk: Node = m.call(&"get_pickups") as Node
	var list: Array = (m.call(&"get_enemies") as Array).duplicate()
	assert_gte(list.size(), 6, "pre-condicao: 6 inimigos")
	for e: Variant in list.slice(0, 5):
		(e as Node).call(&"take_damage", 1.0e9, true)
		await _step(2)
	var total: int = 0
	for id: String in IDS:
		total += _stacks(p, id)
	assert_eq(_dropped().size(), 5, "chance 1: 5 quedas")
	assert_eq(total, 5, "pickup_auto_collect: cada melhoria que cai vira pilha na hora")
	assert_eq(int(pk.call(&"get_active_count")), 0, "nada fica no chao")
	assert_eq(Log.find(LOG_CAT, "collected").size(), 5, "cada uma loga collected")


# === HUD =======================================================================================

func test_hud_mostra_as_pilhas() -> void:
	var m: Node = await _mode()
	var p: Node3D = _player(m)
	if p == null:
		return
	var entries: Dictionary = _hud_entries(m)
	for id: String in IDS:
		assert_true(entries.has(id), "UpgradeStacks tem uma entrada (meta upgrade_id) para %s" % id)
	if entries.size() < 3:
		return
	for id: String in IDS:
		assert_false((entries[id] as Control).is_visible_in_tree(), "%s: sem pilhas, a entrada nao aparece" % id)
	_add(p, VELOCIDADE, 2)
	_add(p, ATAQUE, 1)
	await _step(3)
	for pair: Array in [[VELOCIDADE, 2], [ATAQUE, 1]]:
		var id: String = str(pair[0])
		var c: Control = entries[id] as Control
		assert_true(c.is_visible_in_tree(), "%s: entrada visivel com pilhas" % id)
		var txt: String = _entry_text(c)
		var nums: PackedInt32Array = _numbers_in(txt)
		assert_true(nums.has(int(pair[1])), "%s: mostra o numero de pilhas %d ('%s')" % [id, int(pair[1]), txt])
		var pct: int = roundi(_bonus(p, id) * 100.0)
		assert_true(nums.has(pct) or nums.has(pct - 1) or nums.has(pct + 1),
			"%s: mostra o bonus atual em %% (~%d, '%s')" % [id, pct, txt])
		assert_null(RegEx.create_from_string("\\d+\\s*s\\b").search(txt), "%s: sem contagem de segundos ('%s')" % [id, txt])
		for l: Node in c.find_children("*", "Label", true, false):
			var fc: Color = (l as Label).get_theme_color(&"font_color")
			var creme: bool = fc.is_equal_approx(Color("#f2ead3")) or fc.is_equal_approx(Color("#c9bf9f"))
			assert_true(creme, "%s: texto creme da D-137 (%s)" % [id, fc.to_html(false)])
	assert_false((entries[RECARGA] as Control).is_visible_in_tree(), "recarga sem pilhas continua escondida")
	# Teto: marca de maximo.
	_add(p, VELOCIDADE, 40)
	await _step(3)
	var full: String = _entry_text(entries[VELOCIDADE] as Node).to_lower().replace("á", "a")
	assert_true(full.contains("max"), "no teto a entrada marca o maximo ('%s')" % full)
	# Reiniciar a fase nao tira as pilhas do HUD.
	p.call(&"take_hit", 1.0, "teste", "auto")
	await _step(3)
	assert_true((entries[ATAQUE] as Control).is_visible_in_tree(), "depois do reinicio de fase as pilhas continuam no HUD")
	# O antigo BuffTimers nao mostra mais essas melhorias.
	var timers: Node = m.find_child("BuffTimers", true, false)
	if timers != null:
		for n: Node in timers.find_children("*", "Label", true, false):
			assert_false((n as Label).is_visible_in_tree(), "D-157: nada de contagem de aprimoramento no BuffTimers")
