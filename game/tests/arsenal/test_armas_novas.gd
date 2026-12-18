extends "res://tests/_support/arsenal.gd"
## D-116 etapa B: as 3 armas novas, que mudam o ataque basico:
##   Disco Bumerangue: atravessa os inimigos na ida e na volta.
##   Orbe Ricochete: ricocheteia em ate 3 inimigos proximos, com menos dano a cada salto
##     (+1 ricochete com a melhoria da missao 9).
##   Lanca de Geada: dano medio e 30% de lentidao por 1,5 s no alvo.
## Numeros em res://data/arsenal.tres, com tolerancia. Inimigos colocados pelo cenario.
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Armas novas".

const DISCO: String = "disco_bumerangue"
const ORBE: String = "orbe_ricochete"
const LANCA: String = "lanca_geada"


## Um modo com a arma `id` na mao e inimigos parados em `enemies`.
func _armed(id: String, enemies: Array, extra: Dictionary = {}) -> Node:
	var cfg: Dictionary = {"weapons": [id], "enemies": enemies}
	cfg.merge(extra, true)
	return await arsenal_mode(cfg)


## Dispara UM ataque em `target` e para (nenhum segundo disparo); espera `frames` frames.
func _one_attack(p: Node3D, target: Node3D, frames: int) -> void:
	p.call(&"command_attack", target)
	await until(func() -> bool: return float(p.call(&"attack_cooldown_remaining")) > 0.0, 120)
	p.call(&"stop")
	await step(frames)


# --- dados --------------------------------------------------------------------------

func test_dados_do_disco() -> void:
	var w: Resource = weapon(DISCO)
	if w == null:
		return
	assert_true(bool(w.get("pierce")), "D-116: o disco atravessa")
	assert_true(bool(w.get("returns")), "D-116: o disco volta")
	assert_between(num(w, "pierce_width"), 0.3, 1.2, "largura do disco (m)")
	assert_between(num(w, "range_mult"), 0.8, 1.3, "alcance perto do padrao")
	assert_between(num(w, "damage_mult"), 0.5, 1.0, "acerta 2 vezes cada um: dano por acerto <= padrao")
	assert_between(num(w, "attack_speed_mult"), 0.6, 1.1)
	assert_eq(int(w.get("bounces")), 0)
	assert_almost_eq(num(w, "aoe_radius"), 0.0, EPS)
	assert_almost_eq(num(w, "slow_factor"), 1.0, EPS)


func test_dados_do_orbe() -> void:
	var w: Resource = weapon(ORBE)
	if w == null:
		return
	assert_eq(int(w.get("bounces")), 3, "D-116: ate 3 ricochetes")
	assert_eq(int(w.get("bounce_bonus_per_level")), 1, "D-116: missao 9 = +1 ricochete")
	assert_between(num(w, "bounce_radius"), 3.0, 6.0, "ricocheteia em inimigos proximos (m)")
	assert_between(num(w, "bounce_damage_mult"), 0.5, 0.85, "menos dano a cada ricochete")
	assert_between(num(w, "damage_mult"), 0.7, 1.1)
	assert_false(bool(w.get("pierce")))
	assert_almost_eq(num(w, "slow_factor"), 1.0, EPS)


func test_dados_da_lanca() -> void:
	var w: Resource = weapon(LANCA)
	if w == null:
		return
	assert_between(num(w, "damage_mult"), 0.85, 1.15, "D-116: dano medio")
	assert_almost_eq(num(w, "slow_factor"), 0.7, EPS, "D-116: 30% de lentidao")
	assert_almost_eq(num(w, "slow_seconds"), 1.5, EPS, "D-116: por 1,5 s")
	assert_eq(int(w.get("bounces")), 0)
	assert_false(bool(w.get("pierce")))


# --- Disco Bumerangue ---------------------------------------------------------------------

func test_disco_atravessa_na_ida_e_na_volta() -> void:
	var w: Resource = weapon(DISCO)
	var m: Node = await _armed(DISCO, [[4, 0, 0], [1.5, 0, 0], [2.8, 0, 0], [2.5, 0, 2.2]])
	var p: Node3D = hero(m)
	if p == null or w == null:
		return
	var target: Node3D = enemy(m, 0)
	var near: Node3D = enemy(m, 1)
	var mid: Node3D = enemy(m, 2)
	var off: Node3D = enemy(m, 3)
	var rec: Array = [record(target), record(near), record(mid), record(off)]
	var dmg: float = float(p.call(&"attack_damage"))
	await _one_attack(p, target, 120)
	for i: int in 3:
		var got: Array[float] = rec[i]
		assert_eq(got.size(), 2, "inimigo %d na linha leva 2 acertos (ida e volta), veio %s" % [i, got])
		for x: float in got:
			assert_almost_eq(x, dmg, 0.01, "cada acerto do disco = attack_damage()")
	assert_eq((rec[3] as Array).size(), 0, "fora da largura do disco: nada")


func test_disco_vai_ate_o_alcance_e_nao_alem() -> void:
	var w: Resource = weapon(DISCO)
	var m: Node = await _armed(DISCO, [[3, 0, 0], [0, 0, 0]])
	var p: Node3D = hero(m)
	if p == null or w == null:
		return
	var reach: float = float(p.call(&"get_attack_range"))
	var e1: Node3D = enemy(m, 1)
	e1.global_position = Vector3(reach - 0.4, e1.global_position.y, 0.0)
	var target: Node3D = enemy(m, 0)
	var r_in: Array[float] = record(e1)
	await _one_attack(p, target, 120)
	assert_eq(r_in.size(), 2, "inimigo no fim do alcance tambem leva ida e volta")
	var m2: Node = await _armed(DISCO, [[3, 0, 0], [0, 0, 0]])
	var p2: Node3D = hero(m2)
	if p2 == null:
		return
	var far: Node3D = enemy(m2, 1)
	far.global_position = Vector3(reach + 2.0, far.global_position.y, 0.0)
	var r_out: Array[float] = record(far)
	await _one_attack(p2, enemy(m2, 0), 120)
	assert_eq(r_out.size(), 0, "alem do alcance o disco nao chega")


# --- Orbe Ricochete --------------------------------------------------------------------------

func _chain(level: int) -> Array:
	var extra: Dictionary = {}
	if level > 0:
		extra["weapon_levels"] = {ORBE: level}
	var m: Node = await _armed(ORBE, [[3, 0, 0], [5, 0, 0], [7, 0, 0], [9, 0, 0], [11, 0, 0]], extra)
	var p: Node3D = hero(m)
	if p == null:
		return []
	var recs: Array = []
	for i: int in 5:
		recs.append(record(enemy(m, i)))
	var dmg: float = float(p.call(&"attack_damage"))
	await _one_attack(p, enemy(m, 0), 150)
	return [p, recs, dmg]


func test_orbe_ricocheteia_3_vezes_com_menos_dano() -> void:
	var w: Resource = weapon(ORBE)
	var r: Array = await _chain(0)
	if r.is_empty() or w == null:
		return
	var p: Node3D = r[0]
	assert_eq(int(p.call(&"get_attack_bounces")), 3, "get_attack_bounces() = 3")
	var recs: Array = r[1]
	var d: float = float(r[2])
	var mult: float = num(w, "bounce_damage_mult")
	for i: int in 4:
		var got: Array[float] = recs[i]
		assert_eq(got.size(), 1, "inimigo %d da corrente leva 1 acerto" % i)
		if got.size() == 1:
			assert_almost_eq(got[0], d * pow(mult, i), 0.05, "salto %d: dano x %s^%d" % [i, mult, i])
	assert_eq((recs[4] as Array).size(), 0, "o 5o inimigo fica de fora (so 3 ricochetes)")


func test_orbe_com_melhoria_ricocheteia_4_vezes() -> void:
	var r: Array = await _chain(1)
	if r.is_empty():
		return
	var p: Node3D = r[0]
	assert_eq(int(p.call(&"get_attack_bounces")), 4, "missao 9: +1 ricochete")
	var recs: Array = r[1]
	for i: int in 5:
		assert_eq((recs[i] as Array).size(), 1, "com a melhoria, inimigo %d leva 1 acerto" % i)


func test_orbe_nao_salta_alem_do_raio_nem_repete_alvo() -> void:
	var w: Resource = weapon(ORBE)
	if w == null:
		return
	var rad: float = num(w, "bounce_radius")
	var m: Node = await _armed(ORBE, [[3, 0, 0], [3.0 + rad + 1.0, 0, 0]])
	var p: Node3D = hero(m)
	if p == null:
		return
	var a: Array[float] = record(enemy(m, 0))
	var b: Array[float] = record(enemy(m, 1))
	await _one_attack(p, enemy(m, 0), 120)
	assert_eq(a.size(), 1, "o alvo leva 1 acerto (o orbe nao volta para ele)")
	assert_eq(b.size(), 0, "alem de bounce_radius nao ricocheteia")


# --- Lanca de Geada ---------------------------------------------------------------------------

func test_lanca_deixa_o_alvo_lento_por_1_5_s() -> void:
	var w: Resource = weapon(LANCA)
	var m: Node = await _armed(LANCA, [[3, 0, 0], [3, 0, 1.5]])
	var p: Node3D = hero(m)
	if p == null or w == null:
		return
	var e: Node3D = enemy(m, 0)
	var other: Node3D = enemy(m, 1)
	for meth: String in ["apply_slow", "is_slowed", "get_slow_factor"]:
		if not need_method(e, meth):
			return
	var got: Array[float] = record(e)
	var dmg: float = float(p.call(&"attack_damage"))
	p.call(&"command_attack", e)
	await until(func() -> bool: return got.size() > 0, 120)
	p.call(&"stop")
	assert_eq(got.size(), 1)
	if got.size() >= 1:
		assert_almost_eq(got[0], dmg, 0.01, "dano da lanca = attack_damage()")
	assert_almost_eq(dmg, num(p, "base_attack_damage") * num(w, "damage_mult"), 0.01)
	assert_true(bool(e.call(&"is_slowed")), "alvo fica lento")
	assert_almost_eq(float(e.call(&"get_slow_factor")), 0.7, EPS, "30% de lentidao")
	assert_false(bool(other.call(&"is_slowed")), "so o alvo")
	await step(int(1.5 * 60.0) + 4)
	assert_false(bool(e.call(&"is_slowed")), "lentidao acaba em 1,5 s")
	assert_almost_eq(float(e.call(&"get_slow_factor")), 1.0, EPS)


func test_lanca_renova_sem_acumular() -> void:
	var m: Node = await _armed(LANCA, [[3, 0, 0]])
	var p: Node3D = hero(m)
	if p == null:
		return
	var e: Node3D = enemy(m, 0)
	var got: Array[float] = record(e)
	p.call(&"command_attack", e)
	await until(func() -> bool: return got.size() >= 2, 240)
	assert_gte(got.size(), 2, "dois acertos")
	assert_almost_eq(float(e.call(&"get_slow_factor")), 0.7, EPS, "dois acertos: continua 30% (nao acumula)")


func test_inimigo_lento_anda_mais_devagar_de_verdade() -> void:
	var speeds: Array[float] = []
	for slowed: bool in [false, true]:
		var m: Node = await arsenal_mode({"enemies": [[10, 0, 0]], "enemies_passive": false})
		var p: Node3D = hero(m)
		if p == null:
			return
		p.call(&"grant_invulnerability", 3600.0)
		var e: Node3D = enemy(m, 0)
		if not need_method(e, "apply_slow"):
			return
		await step(2)
		# D-138: sozinho, o inimigo segura a formacao (anda no passo dela); tira da formacao
		# e do tick dela para ele perseguir a heroina de verdade.
		if e.has_method(&"leave_formation"):
			e.call(&"leave_formation")
		m.set(&"_formation", null)
		await step(2)
		if slowed:
			e.call(&"apply_slow", 0.7, 1.5)
		var a: Vector3 = e.global_position
		await step(30)
		speeds.append(gdist(e.global_position, a) / (30.0 * FRAME))
		m.queue_free()
		await step(1)
	if speeds.size() == 2:
		assert_gt(speeds[0], 0.5, "o inimigo anda")
		assert_almost_eq(speeds[1] / speeds[0], 0.7, 0.07, "lento = 70%% da velocidade (%s)" % [speeds])
