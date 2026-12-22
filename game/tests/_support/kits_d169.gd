extends "res://tests/_support/arsenal.gd"
## D-169: apoio dos testes dos kits por armadura (cada armadura troca Q, W, E, R e a passiva inteiros;
## o Traje da Mare fica com o kit de hoje; D Flash e F Curar iguais em todas).
## Contrato: tests/CONTRATO_kits_d169.md. Nao e teste (nao comeca com test_).
## Os numeros vem de armors[<id>].params (res://data/arsenal.tres): os da decisao sao exatos, os
## escolhidos pelo testador ficam numa faixa (o balanceamento por robos pode mexer dentro dela).

const VENTO: String = "armadura_vento"
const PEDRA: String = "armadura_pedra"
const RELAMPAGO: String = "armadura_relampago"
const TRAJE: String = "traje_mare"
const NEW_ARMORS: PackedStringArray = ["armadura_vento", "armadura_pedra", "armadura_relampago"]
const SLOTS: PackedStringArray = ["q", "w", "e", "r"]
## Grupo dos nos de efeito visual dos kits (meta "ability_id" = id do icone da habilidade).
const KIT_VFX_GROUP: StringName = &"kit_vfx"
const ICONS_PATH: String = "res://data/icones_habilidades.tres"

## Nomes da D-169 por armadura (q, w, e, r, passive).
const NAMES: Dictionary = {
	"armadura_vento": {"q": "Rajada", "w": "Redemoinho", "e": "Passo do Vento", "r": "Tornado", "passive": "Corrente de Ar"},
	"armadura_pedra": {"q": "Muralha", "w": "Pele de Pedra", "e": "Tremor", "r": "Avalanche", "passive": "Firmeza"},
	"armadura_relampago": {"q": "Salto Relâmpago", "w": "Corrente", "e": "Sobrecarga", "r": "Tempestade", "passive": "Carga"},
}
## Ids de icone (e de efeito visual) por armadura (q, w, e, r).
const ICON_IDS: Dictionary = {
	"armadura_vento": {"q": "rajada", "w": "redemoinho", "e": "passo_vento", "r": "tornado"},
	"armadura_pedra": {"q": "muralha", "w": "pele_pedra", "e": "tremor", "r": "avalanche"},
	"armadura_relampago": {"q": "salto_relampago", "w": "corrente", "e": "sobrecarga", "r": "tempestade"},
}
## Traje da Mare: kit de hoje (D-031/D-069/D-105/D-121), sem mudar.
const TRAJE_NAMES: Dictionary = {"q": "Deslize", "w": "Correnteza", "e": "Escudo da Maré", "r": "Hora da Cheia",
	"passive": "Ressaca"}
const TRAJE_ICONS: Dictionary = {"q": "deslize", "w": "correnteza", "e": "escudo_mare", "r": "hora_cheia"}

## Parametros de cada armadura: chave -> valor exato (float) ou faixa [min, max].
const PARAMS: Dictionary = {
	"armadura_vento": {
		"q_cooldown": [3.0, 10.0], "q_distance": [2.0, 4.0], "q_seconds": [0.1, 0.4],
		"q_push_radius": [1.5, 3.5], "q_push_distance": [1.5, 4.0], "q_push_seconds": [0.1, 0.5],
		"w_cooldown": [8.0, 18.0], "w_range": [4.0, 10.0], "w_radius": [2.0, 4.0],
		"w_pull_seconds": [0.2, 1.0], "w_pull_distance": [0.8, 3.0], "w_slow_factor": 0.6, "w_slow_seconds": 2.0,
		"e_cooldown": [8.0, 20.0], "e_seconds": 2.0, "e_speed_mult": 1.3,
		"r_cooldown": [40.0, 90.0], "r_seconds": 4.0, "r_speed": [2.5, 6.0], "r_radius": [1.0, 2.5],
		"r_knock_distance": [2.0, 5.0], "r_knock_seconds": [0.2, 0.6], "r_damage_mult": [0.5, 3.0],
		"passive_stack_seconds": [0.5, 2.0], "passive_speed_per_stack": [0.02, 0.08],
		"passive_max_stacks": [3.0, 6.0], "passive_idle_reset_seconds": [0.2, 1.5],
	},
	"armadura_pedra": {
		"q_cooldown": [8.0, 18.0], "q_range": [4.0, 8.0], "q_length": 4.0, "q_thickness": [0.5, 1.2], "q_seconds": 3.0,
		"w_cooldown": [10.0, 20.0], "w_seconds": 3.0, "w_damage_taken_mult": 0.5, "w_speed_mult": 0.8,
		"e_cooldown": [6.0, 16.0], "e_radius": 3.0, "e_stun_seconds": 1.0,
		"r_cooldown": [45.0, 100.0], "r_range": [5.0, 10.0], "r_radius": [3.0, 5.0], "r_delay": 1.0,
		"r_damage_mult": [2.5, 6.0], "r_slow_factor": [0.4, 0.7], "r_slow_seconds": [1.0, 3.0],
		"passive_still_seconds": [0.2, 1.0], "passive_still_damage_mult": [0.6, 0.9],
	},
	"armadura_relampago": {
		"q_cooldown": [5.0, 12.0], "q_distance": [4.0, 6.0], "q_trail_seconds": [1.0, 3.0], "q_trail_width": [0.6, 1.5],
		"q_trail_tick": [0.25, 1.0], "q_trail_damage_mult": [0.2, 1.0],
		"w_cooldown": [6.0, 14.0], "w_range": [5.0, 10.0], "w_chain_count": 4.0, "w_chain_radius": [3.0, 5.0],
		"w_damage_mult": [0.6, 2.0],
		"e_cooldown": [8.0, 20.0], "e_charges": 3.0, "e_stun_seconds": 0.5, "e_expire_seconds": [4.0, 12.0],
		"r_cooldown": [45.0, 100.0], "r_seconds": 6.0, "r_interval": 0.5, "r_bolt_damage_mult": [0.4, 1.5],
		"passive_hits": 3.0, "passive_radius": [1.5, 3.5], "passive_damage_mult": [0.3, 1.0],
	},
}


## Confere todos os parametros de `armor_id` contra PARAMS.
func check_params(armor_id: String) -> void:
	var want: Dictionary = PARAMS[armor_id]
	for k: String in want:
		var v: float = aparam(armor_id, k)
		if is_nan(v):
			continue
		var w: Variant = want[k]
		if w is Array:
			assert_between(v, float(w[0]), float(w[1]), "D-169 %s.params.%s na faixa %s" % [armor_id, k, str(w)])
		else:
			assert_almost_eq(v, float(w), EPS, "D-169 %s.params.%s = %s" % [armor_id, k, str(w)])


## D-170: so o Survivor vai existir (Misto/Range/Melee saem). Todo modo destes testes roda no Survivor
## (os inimigos colocados pelo cenario entram uma vez, no lugar dado; a curva so solta outros fora da
## visao e nao com 3+ vivos). `cfg` ainda pode sobrescrever.
func armored(armor_id: String, cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"submode": "survivor"}
	full.merge(cfg, true)
	return await super(armor_id, full)


## Kiting no Survivor (acerto nao reinicia fase: da para medir vida) sem inimigos, ou com `enemies`.
func survivor(armor_id: String, enemies: Array = []) -> Node:
	return await armored(armor_id, {"submode": "survivor", "enemies": enemies})


## Nos de efeito visual do kit (grupo kit_vfx, meta ability_id) dentro do modo `m`.
func kit_vfx(m: Node, ability_id: String = "") -> Array[Node3D]:
	var out: Array[Node3D] = []
	if m == null or not m.is_inside_tree():
		return out
	for n: Node in m.get_tree().get_nodes_in_group(KIT_VFX_GROUP):
		if not m.is_ancestor_of(n):
			continue
		if ability_id != "" and str(n.get_meta(&"ability_id", "")) != ability_id:
			continue
		var n3: Node3D = n as Node3D
		if n3 != null:
			out.append(n3)
	return out


func kit_vfx_visible(m: Node, ability_id: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node3D in kit_vfx(m, ability_id):
		if n.is_visible_in_tree():
			out.append(n)
	return out


## Dano de jogador por evento (amount) que `e` recebe, junto com o numero do quadro.
func frames_of_damage(e: Node, clock: Array[int]) -> Array[float]:
	var out: Array[float] = []
	if e == null or not e.has_signal(&"damaged"):
		fail_test("contrato: inimigo precisa do sinal damaged(amount, by_player)")
		return out
	e.connect(&"damaged", func(amount: float, by_player: bool) -> void:
		if by_player:
			out.append(amount)
			clock.append(Engine.get_physics_frames()))
	return out


func atk(p: Node) -> float:
	return float(p.call(&"attack_damage"))


func frames_for(seconds: float) -> int:
	return int(ceil(seconds * 60.0))


## A recarga de cada slot Q/W/E/R e a da armadura (params.<slot>_cooldown).
func check_cooldowns(armor_id: String) -> void:
	var m: Node = await armored(armor_id)
	var p: Node3D = hero(m)
	if p == null:
		return
	for s: String in SLOTS:
		assert_almost_eq(float(p.call(&"cooldown_duration", s)), aparam(armor_id, "%s_cooldown" % s), EPS,
			"D-169 %s: recarga do %s vem de params.%s_cooldown" % [armor_id, s.to_upper(), s])


## Cada slot lanca de verdade (sinal ability_cast + log combat/ability com o id da habilidade) e entra
## em recarga, tambem chamado sem ponto (cast_w()/cast_r() sem argumento: mira na direcao dela).
func check_casts_log(armor_id: String) -> void:
	var m: Node = await armored(armor_id, {"enemies": [[3, 0, 0], [5, 0, 1]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 60.0)
	var casts: Array[String] = []
	p.connect(&"ability_cast", func(slot: String) -> void: casts.append(slot))
	var o: Vector3 = p.global_position
	p.call(&"cast_q", o + Vector3(3.0, 0.0, 0.0))
	await step(30)
	p.call(&"cast_w")
	await step(10)
	p.call(&"cast_e")
	await step(10)
	p.call(&"cast_r")
	await step(10)
	for s: String in SLOTS:
		assert_true(casts.has(s), "D-169 %s: %s lancado (ability_cast), tambem sem ponto" % [armor_id, s.to_upper()])
		assert_gt(float(p.call(&"cooldown_remaining", s)), 0.0, "D-169 %s: %s em recarga depois de lancado" % [armor_id, s.to_upper()])
	var seen: Dictionary = {}
	for ev: Dictionary in Log.find("combat", "ability"):
		var d: Dictionary = ev.get("data", {}) as Dictionary
		seen[str(d.get("slot", ""))] = str(d.get("ability", ""))
	for s: String in SLOTS:
		assert_eq(str(seen.get(s, "")), str(ICON_IDS[armor_id][s]),
			"D-169 %s: log combat/ability {slot:%s, ability:%s}" % [armor_id, s, ICON_IDS[armor_id][s]])
