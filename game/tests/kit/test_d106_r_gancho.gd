extends "res://tests/_support/terreno_reflexo.gd"
## D-106 (3): so no Reflexo com a estrada ligada, o R vira um gancho: apertar R prende a heroina a
## argola mais proxima dentro do alcance (dados; prefere a mais proxima A FRENTE), ela e puxada ate
## ela em pouco tempo, fica pendurada ~1,5 s (ou ate R de novo), no ar e imune ao que e do chao e
## aos perigos rasteiros como no salto (D-085), e cai com a gravidade forte do pulo do Espaco (D-108, space_jump_gravity).
## Sem argola no alcance nada acontece e a recarga nao e gasta. Recarga ~6 s (a carta de Recarga
## vale), barra com o slot R "Gancho", log, som e a linha do gancho. Estrada desligada e Kiting:
## R continua Hora da Cheia (guardas). Contrato: tests/CONTRATO_d106_reflexo.md.

const KIT_PATH: String = "res://data/kit_jogavel.tres"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const AUGMENTS: String = "res://data/aprimoramentos.tres"
const HOOK_FIELDS: PackedStringArray = ["r_hook_range", "r_hook_pull_seconds", "r_hook_hang_seconds", "r_hook_cooldown"]
const PLAYER_API: PackedStringArray = ["cast_r", "is_hooked", "is_hanging", "is_airborne", "cooldown_remaining", "cooldown_duration"]
const FLAG: String = "r_hook_enabled"
const HOOK_SOUNDS: PackedStringArray = ["ability_r", "r_hook"]
const HUD_NAME: String = "Gancho"
## Altura da argola usada nos testes acima do minimo dos dados.
const RING_LIFT: float = 0.3


# --- apoio ---------------------------------------------------------------------------------

func kit() -> Resource:
	var k: Resource = ResourceLoader.load(KIT_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	if k == null:
		fail_test("falta %s" % KIT_PATH)
	return k


func kit_ok() -> bool:
	var k: Resource = kit()
	if k == null:
		return false
	for f: String in HOOK_FIELDS:
		if not need_prop(k, f):
			return false
	return true


func kv(field: String) -> float:
	return num(kit(), field)


## D-109: pendurada ela balanca em pendulo (amplitude r_hook_swing_deg; 0 sem o dado): o ponto
## do chao dela fica a ate (corda <= 2,3 m) x sin(amplitude) do da argola.
func swing_off() -> float:
	var k: Resource = kit()
	var deg: float = float(k.get("r_hook_swing_deg")) if k != null and "r_hook_swing_deg" in k else 0.0
	return 2.3 * sin(deg_to_rad(deg)) + 0.05


## D-109: quadros da queda visivel no buraco (0 sem o dado).
func fall_frames() -> int:
	var v: float = g_opt("hole_fall_seconds")
	return 0 if is_nan(v) else frames_of(v)


func ring_h() -> float:
	return g("ring_height_min") + RING_LIFT


## Reflexo com a estrada (parada por padrao) + API do gancho. [] se faltar algo.
func reflexo(cfg: Dictionary = {}) -> Array:
	if not kit_ok():
		return []
	var full: Dictionary = {"elo": "ouro", "road_speed": 0.0}
	full.merge(cfg, true)
	var m: Node = await mode(full)
	if m == null:
		return []
	for meth: String in ["add_ring", "get_rings"]:
		if not need_method(m, meth):
			return []
	var p: Player = player(m)
	if p == null:
		fail_test("sem heroina")
		return []
	for meth: String in PLAYER_API:
		if not need_method(p, meth):
			return []
	if not need_prop(p, FLAG):
		return []
	return [m, p]


func ring_at(m: Node, s: float, c: float, h: float = NAN) -> int:
	var y: float = ring_h() if is_nan(h) else h
	return int(m.call(&"add_ring", at(m, s, c) + Vector3.UP * y))


func ring_pos(m: Node, id: int) -> Vector3:
	for v: Variant in m.call(&"get_rings") as Array:
		var d: Dictionary = v as Dictionary
		if int(d.get("id", -1)) == id:
			return d.get("position", Vector3.INF) as Vector3
	return Vector3.INF


func hooked_ring(p: Player) -> int:
	if not need_method(p, "get_hook_ring"):
		return -2
	return int(p.call(&"get_hook_ring"))


func hook_logs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in Log.find("combat", "ability"):
		var d: Dictionary = data_of(e)
		if str(d.get("slot", "")) == "r" and str(d.get("kind", "")) == "hook":
			out.append(e)
	return out


func sfx_count(names: PackedStringArray) -> int:
	var c: int = 0
	for n: String in names:
		c += Log.find("sfx", n).size()
	return c


func press(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await tick_frames(1)


## Lanca o gancho e espera ela ficar pendurada; devolve os quadros ate pendurar (-1 se nao).
func hook_and_wait(p: Player) -> int:
	p.call(&"cast_r")
	for i: int in frames_of(kv("r_hook_pull_seconds")) + 6:
		await tick_frames(1)
		if bool(p.call(&"is_hanging")):
			return i + 1
	return -1


func augment(id: String) -> Resource:
	var d: Resource = load(AUGMENTS)
	if d == null or not need_prop(d, "augments"):
		return null
	for v: Variant in d.get("augments") as Array:
		var a: Resource = v as Resource
		if a != null and str(a.get("id")) == id:
			return a
	fail_test("contrato: aprimoramento %s nao existe" % id)
	return null


func slot_texts(slot: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for l: Node in slot.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return out


# --- dados e liga/desliga ------------------------------------------------------------------

func test_dados_do_gancho() -> void:
	if not kit_ok():
		return
	assert_between(kv("r_hook_range"), 5.0, 12.0, "alcance do gancho (m, no chao)")
	assert_between(kv("r_hook_pull_seconds"), 0.1, 0.45, "puxada curta")
	assert_between(kv("r_hook_hang_seconds"), 1.2, 1.8, "D-106: pendurada ~1,5 s")
	assert_between(kv("r_hook_cooldown"), 4.0, 8.0, "D-106: recarga ~6 s")
	assert_gt(kv("r_cooldown"), 0.0, "a Hora da Cheia (Kiting) continua com a recarga dela")


func test_reflexo_com_estrada_liga_o_gancho() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	assert_true(bool(s[1].get(FLAG)), "D-106: com a estrada o R e o gancho")
	assert_almost_eq(float(s[1].call(&"cooldown_duration", "r")), kv("r_hook_cooldown"), 0.001, "recarga cheia do R = r_hook_cooldown")


# --- puxada, pendurada, queda --------------------------------------------------------------

func test_gancho_puxa_ate_a_argola_e_pendura() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var id: int = ring_at(m, -4.0, 1.0)
	assert_gt(id, -1, "pre-condicao: argola criada")
	var rp: Vector3 = ring_pos(m, id)
	var start: Vector3 = p.global_position
	p.call(&"cast_r")
	await tick_frames(1)
	assert_true(bool(p.call(&"is_hooked")), "preso ao gancho")
	assert_true(bool(p.call(&"is_airborne")), "no ar desde a puxada (D-106)")
	assert_eq(hooked_ring(p), id, "get_hook_ring() = a argola")
	var prev: float = Vector2(start.x - rp.x, start.z - rp.z).length()
	var frames: int = 1
	var max_step: float = 0.0
	var last: Vector3 = p.global_position
	while not bool(p.call(&"is_hanging")) and frames < frames_of(kv("r_hook_pull_seconds")) + 3:
		await tick_frames(1)
		frames += 1
		var q: Vector3 = p.global_position
		var dg: float = Vector2(q.x - rp.x, q.z - rp.z).length()
		assert_lte(dg, prev + 0.001, "a puxada so aproxima da argola")
		prev = dg
		max_step = maxf(max_step, q.distance_to(last))
		last = q
	assert_true(bool(p.call(&"is_hanging")), "pendurada em ate r_hook_pull_seconds (+2 quadros)")
	assert_lt(max_step, start.distance_to(rp) * 0.6, "puxada continua (sem teleporte)")
	var q2: Vector3 = p.global_position
	assert_lte(Vector2(q2.x - rp.x, q2.z - rp.z).length(), swing_off(), "pendurada embaixo da argola (dentro do pendulo, D-109)")
	assert_between(q2.y, rp.y - 2.3, rp.y - 0.8, "o corpo fica pendurado logo abaixo da argola")
	assert_gte(q2.y, 0.2, "pendurada no ar")


func test_pendura_o_tempo_dos_dados_e_cai_com_gravidade_fixa() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	ring_at(m, -3.0, 0.0)
	var got: int = await hook_and_wait(p)
	assert_gt(got, 0, "pre-condicao: pendurada")
	if got < 0:
		return
	var hang: int = 0
	var y_rel: float = p.global_position.y
	var y_prev: float = y_rel
	while bool(p.call(&"is_hanging")) and hang < frames_of(kv("r_hook_hang_seconds")) + 10:
		y_prev = y_rel
		y_rel = p.global_position.y
		await tick_frames(1)
		hang += 1
	assert_between(hang, frames_of(kv("r_hook_hang_seconds")) - 2, frames_of(kv("r_hook_hang_seconds")) + 2,
		"D-106: fica pendurada r_hook_hang_seconds (%d quadros)" % hang)
	assert_true(bool(p.call(&"is_airborne")), "solta: caindo, ainda no ar")
	assert_false(bool(p.call(&"is_hooked")), "solta do gancho")
	if not need_prop(kit(), "space_jump_gravity"):
		return
	var gg: float = kv("space_jump_gravity")
	## D-109: solta com o embalo do balanco: a velocidade vertical de saida e a do pendulo (antes 0).
	var vy0: float = (y_rel - y_prev) * tps() if "r_hook_swing_deg" in kit() else 0.0
	var t_fall: float = (vy0 + sqrt(vy0 * vy0 + 2.0 * gg * y_rel)) / gg
	var want: int = frames_of(t_fall)
	assert_lt(t_fall, 0.6, "D-108: cair da altura pendurada leva menos de 0,6 s (%.2f m)" % y_rel)
	var fall: int = 0
	var ys: Array[float] = [p.global_position.y]
	while bool(p.call(&"is_airborne")) and fall < want + 30:
		await tick_frames(1)
		fall += 1
		ys.append(p.global_position.y)
	assert_between(fall, want - 3, want + 3, "D-108: cai com a space_jump_gravity a partir de %.2f m (%d quadros, queria %d)" % [y_rel, fall, want])
	var vmax: float = sqrt(vy0 * vy0 + 2.0 * gg * y_rel)
	var top: int = 0
	for i: int in ys.size():
		if ys[i] > ys[top]:
			top = i
	for i: int in range(1, ys.size()):
		if i > top:
			assert_lte(ys[i], ys[i - 1] + 0.001, "a queda so desce depois do pico (D-109: pode subir um pouco com o balanco)")
		assert_lt(absf(ys[i] - ys[i - 1]), 1.5 * vmax * dt() + 0.01, "sem degrau na queda (quadro %d)" % i)
	assert_lt(float(fall) * dt(), 0.6, "D-108: a queda depois do gancho leva menos de 0,6 s")
	assert_almost_eq(p.global_position.y, 0.0, Y_TOL, "pousa no chao")


func test_r_de_novo_solta_antes() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	ring_at(m, -3.0, 0.0)
	var got: int = await hook_and_wait(p)
	assert_gt(got, 0, "pre-condicao: pendurada")
	await tick_frames(10)
	var cd: float = float(p.call(&"cooldown_remaining", "r"))
	await press(KEY_R)
	assert_false(bool(p.call(&"is_hanging")), "D-106: R de novo solta")
	assert_true(bool(p.call(&"is_airborne")), "e ela cai (no ar)")
	assert_lt(float(p.call(&"cooldown_remaining", "r")), cd, "soltar nao reinicia a recarga")
	assert_eq(hook_logs().size(), 1, "soltar nao e outro gancho")
	assert_eq(Log.find("combat", "hook_release").size(), 1, "log combat/hook_release")


func test_pendurada_acompanha_a_argola_que_vem_com_a_estrada() -> void:
	var s: Array = await reflexo({"road_speed": 3.0})
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var id: int = ring_at(m, -5.0, 0.0)
	var got: int = await hook_and_wait(p)
	assert_gt(got, 0, "pre-condicao: pendurada")
	for i: int in 30:
		await tick_frames(1)
		if not bool(p.call(&"is_hanging")):
			break
		var rp: Vector3 = ring_pos(m, id)
		var q: Vector3 = p.global_position
		assert_lte(Vector2(q.x - rp.x, q.z - rp.z).length(), swing_off(), "presa a argola enquanto ela anda (quadro %d; D-109: dentro do pendulo)" % i)


# --- imunidade como no salto (D-085) -------------------------------------------------------

func test_pendurada_sobre_buraco_nao_cai_e_pousar_nele_conta() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	## D-109: ela solta com o embalo do balanco (cai mais longe): buraco largo o bastante.
	var hole: int = add(m, "buraco", at(m, -4.0, 0.0), 6.0)
	assert_gt(hole, -1, "pre-condicao: buraco")
	ring_at(m, -4.0, 0.0)
	var got: int = await hook_and_wait(p)
	assert_gt(got, 0, "pre-condicao: pendurada")
	while bool(p.call(&"is_hanging")):
		await tick_frames(1)
	assert_eq(hits(m), 0, "D-106: pendurada sobre o buraco nao conta (no ar, como no salto)")
	await wait_until(func() -> bool: return not bool(p.call(&"is_airborne")), 3.0)
	await tick_frames(2 + fall_frames() + 2)
	assert_eq(hits(m), 1, "D-085: pousar dentro do buraco conta (regra do pouso; D-109: depois da queda)")


func test_pendurada_a_barreira_nao_empurra() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var bar: int = add(m, "barreira", at(m, -4.0, 0.0), 3.0)
	assert_gt(bar, -1, "pre-condicao: barreira")
	var id: int = ring_at(m, -4.0, 0.0)
	var got: int = await hook_and_wait(p)
	assert_gt(got, 0, "pre-condicao: pendurada")
	var rp: Vector3 = ring_pos(m, id)
	for i: int in 20:
		await tick_frames(1)
		var q: Vector3 = p.global_position
		assert_lte(Vector2(q.x - rp.x, q.z - rp.z).length(), swing_off(), "a barreira nao a empurra (quadro %d; D-109: dentro do pendulo)" % i)
	assert_eq(hits(m), 0, "sem acerto")


func test_pendurada_desvia_do_perigo_rasteiro() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var warn: float = float((m.call(&"get_params") as Resource).get("circle_warn"))
	assert_lt(warn + 0.1, kv("r_hook_hang_seconds"), "pre-condicao: o circulo resolve durante a pendurada")
	var id: int = ring_at(m, -3.0, 0.0)
	var got: int = await hook_and_wait(p)
	assert_gt(got, 0, "pre-condicao: pendurada")
	var rp: Vector3 = ring_pos(m, id)
	var me: Vector3 = Vector3(rp.x, 0.0, rp.z)
	m.call(&"fire_skill", "circle", me + at(m, -12.0, 0.0), me)
	await wait_until(func() -> bool: return events("dodge").size() + events("hit").size() > 0, warn + 0.5)
	assert_eq(hits(m), 0, "D-106: pendurada o circulo (rasteiro) nao acerta")
	var ev: Array[Dictionary] = events("dodge")
	assert_eq(ev.size(), 1, "conta como desvio")
	if ev.size() == 1:
		assert_true(bool(data_of(ev[0]).get("airborne", false)), "desvio no ar (como no salto)")


# --- escolha da argola ---------------------------------------------------------------------

func test_prefere_a_argola_mais_proxima_a_frente() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var behind: int = ring_at(m, 2.0, 0.0)
	var far_ahead: int = ring_at(m, -6.0, 0.0)
	var near_ahead: int = ring_at(m, -4.0, 1.0)
	assert_lt(6.0, kv("r_hook_range"), "pre-condicao: as tres no alcance")
	p.call(&"cast_r")
	await tick_frames(1)
	assert_eq(hooked_ring(p), near_ahead, "D-106: prefere a mais proxima a frente (atras %d, longe %d)" % [behind, far_ahead])


func test_so_argola_atras_no_alcance_prende_nela() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var behind: int = ring_at(m, 3.0, 0.0)
	p.call(&"cast_r")
	await tick_frames(1)
	assert_eq(hooked_ring(p), behind, "sem argola a frente, a mais proxima no alcance")


func test_sem_argola_no_alcance_nada_acontece_e_nao_gasta() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	ring_at(m, -(kv("r_hook_range") + 1.0), 0.0)
	var start: Vector3 = p.global_position
	await press(KEY_R)
	await tick_frames(10)
	assert_false(bool(p.call(&"is_hooked")), "fora do alcance: nao prende")
	assert_false(bool(p.call(&"is_airborne")), "nao sai do chao")
	assert_lt(start.distance_to(p.global_position), 0.001, "nao anda")
	assert_eq(float(p.call(&"cooldown_remaining", "r")), 0.0, "D-106: sem argola o R nao gasta recarga")
	assert_eq(hook_logs().size(), 0, "sem log")
	assert_eq(sfx_count(HOOK_SOUNDS), 0, "sem som")
	assert_eq(Log.find("combat", "ability").filter(func(e: Dictionary) -> bool: return str(data_of(e).get("slot", "")) == "r").size(), 0,
		"nem a Hora da Cheia: no Reflexo com estrada o R e so o gancho")


# --- tecla, recarga, carta, log, som, linha, barra ----------------------------------------

func test_tecla_r_prende_loga_toca_som_e_gasta_recarga() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var id: int = ring_at(m, -4.0, 0.0)
	await press(KEY_R)
	assert_true(bool(p.call(&"is_hooked")), "tecla R (acao ability_r) lanca o gancho")
	var logs: Array[Dictionary] = hook_logs()
	assert_eq(logs.size(), 1, "D-021: um log combat/ability slot r kind hook")
	if logs.size() == 1:
		assert_eq(int(data_of(logs[0]).get("ring", -1)), id, "log com o id da argola (ring)")
	assert_eq(sfx_count(HOOK_SOUNDS), 1, "um som (%s)" % [HOOK_SOUNDS])
	assert_almost_eq(float(p.call(&"cooldown_remaining", "r")), kv("r_hook_cooldown"), 3.0 * dt(), "recarga r_hook_cooldown")
	var got: int = -1
	for i: int in 300:
		await tick_frames(1)
		if not bool(p.call(&"is_airborne")):
			got = i
			break
	assert_gt(got, 0, "pousou")
	assert_eq(Log.find("combat", "hook_release").size(), 1, "um combat/hook_release ao soltar")
	## Em recarga, outro R nao prende.
	ring_at(m, -4.0, 0.0)
	await press(KEY_R)
	assert_false(bool(p.call(&"is_hooked")), "em recarga o R nao prende")
	assert_eq(hook_logs().size(), 1, "sem outro log")


func test_carta_de_recarga_reduz_o_gancho() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var a: Resource = augment("recarga_rara")
	if a == null:
		return
	p.apply_augment(a)
	var mult: float = p.get_stat("cooldown_mult")
	assert_lt(mult, 1.0, "pre-condicao: carta aplicada")
	assert_almost_eq(float(p.call(&"cooldown_duration", "r")), kv("r_hook_cooldown") * mult, 0.001, "D-067: recarga cheia do gancho x cooldown_mult")
	ring_at(m, -4.0, 0.0)
	p.call(&"cast_r")
	await tick_frames(1)
	assert_almost_eq(float(p.call(&"cooldown_remaining", "r")), kv("r_hook_cooldown") * mult, 2.0 * dt(), "o gancho real entra na recarga reduzida")


func test_linha_do_gancho_aparece_so_presa_e_em_pool() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var fx: HeroFx = p.get_fx()
	if not need_method(fx, "is_hook_line_visible"):
		return
	assert_false(bool(fx.call(&"is_hook_line_visible")), "sem gancho a linha esta escondida")
	ring_at(m, -4.0, 0.0)
	var nodes: int = count_nodes(m)
	p.call(&"cast_r")
	await tick_frames(2)
	assert_true(bool(fx.call(&"is_hook_line_visible")), "linha do gancho visivel puxando")
	assert_eq(count_nodes(m), nodes, "D-002: a linha vem de um pool")
	await wait_until(func() -> bool: return not bool(p.call(&"is_hooked")), 3.0)
	await tick_frames(1)
	assert_false(bool(fx.call(&"is_hook_line_visible")), "solta: a linha some")


func test_barra_slot_r_gancho() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var slot: Node = (m.call(&"get_hud") as Node).call(&"get_slot", "r") as Node
	if slot == null:
		fail_test("falta o slot r")
		return
	assert_true(slot_texts(slot).has(HUD_NAME), "D-106: slot R chama \"%s\" (%s)" % [HUD_NAME, slot_texts(slot)])
	assert_eq(str(slot.call(&"get_duration_text")), AbilitySlot.duration_text(kv("r_hook_cooldown")), "canto do slot = recarga do gancho")
	ring_at(m, -4.0, 0.0)
	p.call(&"cast_r")
	await tick_frames(2)
	assert_false(bool(slot.call(&"is_ready")), "slot R em recarga")
	assert_between(float(slot.call(&"get_cooldown_ratio")), 0.9, 1.0, "acabou de usar")


func test_pausa_congela_a_pendurada() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	if not need_method(m, "pause"):
		return
	ring_at(m, -3.0, 0.0)
	var got: int = await hook_and_wait(p)
	assert_gt(got, 0, "pre-condicao: pendurada")
	m.call(&"pause")
	var pos: Vector3 = p.global_position
	await tick_frames(frames_of(kv("r_hook_hang_seconds")) + 10)
	assert_true(bool(p.call(&"is_hanging")), "D-102: pausado, continua pendurada")
	assert_lt(pos.distance_to(p.global_position), 0.001, "pausado, nao se mexe")
	m.call(&"resume")
	await wait_until(func() -> bool: return not bool(p.call(&"is_hanging")), kv("r_hook_hang_seconds") + 0.5)
	assert_false(bool(p.call(&"is_hanging")), "retomou e terminou a pendurada")


# --- guardas: estrada desligada e Kiting = Hora da Cheia ------------------------------------

func test_estrada_desligada_r_continua_hora_da_cheia() -> void:
	var s: Array = await reflexo({"terrain": "off"})
	if s.is_empty():
		return
	var p: Player = s[1]
	assert_false(bool(p.get(FLAG)), "sem estrada o R nao e gancho")
	p.call(&"cast_r")
	await tick_frames(1)
	assert_almost_eq(float(p.call(&"cooldown_remaining", "r")), kv("r_cooldown"), 2.0 * dt(), "Hora da Cheia (r_cooldown)")
	assert_false(bool(p.call(&"is_hooked")), "sem gancho")


func test_kiting_r_continua_hora_da_cheia() -> void:
	if not kit_ok():
		return
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Player = m.call(&"get_player") as Player
	if need_prop(p, FLAG):
		assert_false(bool(p.get(FLAG)), "no Kiting o R nao e gancho")
	assert_almost_eq(p.cooldown_duration("r"), kv("r_cooldown"), 0.001, "Kiting: recarga do R = r_cooldown")
	p.call(&"cast_r")
	await tick_frames(1)
	assert_almost_eq(p.cooldown_remaining("r"), kv("r_cooldown"), 2.0 * dt(), "Kiting: R = Hora da Cheia")
	assert_false(p.is_airborne(), "Kiting: R nao tira do chao")
