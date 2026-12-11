extends "res://tests/_support/animacoes.gd"
## D-072 (1) transicoes suaves entre parado, andar, correr e atacar e (5) variacao de parado.
## Contrato: tests/CONTRATO_animacoes.md. O AnimationPlayer continua sendo quem toca os
## clipes (os testes antigos leem AnimationPlayer.current_animation); o blend de cada troca
## vem de UnitModel.blend_seconds(from, to) e a ultima troca fica em last_blend_seconds().

const LOCOMOTION_HERO: Array = [
	[&"idle", &"walk"], [&"walk", &"idle"], [&"walk", &"run"], [&"run", &"walk"],
	[&"idle", &"run"], [&"run", &"idle"],
]
const LOCOMOTION_UNIT: Array = [[&"idle", &"walk"], [&"walk", &"idle"]]
const STEP: Vector3 = Vector3(0.05, 0.0, 0.0)


func test_d072_api_nova_do_unit_model() -> void:
	for name: String in UNIT_MODELS:
		var r: Array = rig(name)
		assert_true(model_api(r[1]), "%s: UnitModel sem a API do D-072" % name)


func test_d072_tabela_de_blend_por_par_de_estados() -> void:
	for name: String in UNIT_MODELS:
		var um: UnitModel = rig(name)[1]
		if not model_api(um):
			return
		var pairs: Array = LOCOMOTION_HERO if name == "heroina" else LOCOMOTION_UNIT
		var variants: PackedStringArray = um.call(&"idle_variants") as PackedStringArray
		for v: String in variants:
			if v != "idle":
				pairs = pairs + [[&"idle", StringName(v)], [StringName(v), &"idle"]]
		for p: Array in pairs:
			var b: float = float(um.call(&"blend_seconds", p[0], p[1]))
			assert_between(b, LOCOMOTION_BLEND_MIN, LOCOMOTION_BLEND_MAX,
				"%s: blend %s -> %s (locomocao/parado precisa ser suave, sem estalo)" % [name, p[0], p[1]])
		for from: StringName in [&"idle", &"walk"]:
			var b_in: float = float(um.call(&"blend_seconds", from, &"attack"))
			assert_gt(b_in, 0.0, "%s: %s -> attack sem blend (estalo)" % [name, from])
			assert_lte(b_in, ATTACK_BLEND_IN_MAX, "%s: %s -> attack lento demais (o wind-up precisa aparecer na hora)" % [name, from])
		for to: StringName in [&"idle", &"walk"]:
			assert_gte(float(um.call(&"blend_seconds", &"attack", to)), RETURN_BLEND_MIN,
				"%s: attack -> %s volta sem suavizar" % [name, to])
		for from: StringName in [&"idle", &"walk", &"attack"]:
			assert_gte(float(um.call(&"blend_seconds", from, &"death")), DEATH_BLEND_MIN,
				"%s: %s -> death sem blend" % [name, from])


## Rig do Imp: parado -> anda -> para -> ataca -> volta; cada troca usa o blend da tabela.
func test_d072_trocas_de_clipe_usam_o_blend() -> void:
	var r: Array = rig("imp")
	var owner: Node3D = r[0]
	var um: UnitModel = r[1]
	if not model_api(um):
		return
	run_ticks(owner, um, 10)
	assert_eq(str(um.current()), "idle")
	run_ticks(owner, um, 3, STEP)
	assert_eq(str(um.current()), "walk")
	assert_gte(fnum(um, &"last_blend_seconds"), LOCOMOTION_BLEND_MIN, "idle -> walk")
	run_ticks(owner, um, 3)
	assert_eq(str(um.current()), "idle")
	assert_gte(fnum(um, &"last_blend_seconds"), LOCOMOTION_BLEND_MIN, "walk -> idle")
	um.play_attack(0.5)
	run_ticks(owner, um, 1)
	assert_eq(str(um.current()), "attack")
	var b_in: float = fnum(um, &"last_blend_seconds")
	assert_gt(b_in, 0.0, "idle -> attack")
	assert_lte(b_in, ATTACK_BLEND_IN_MAX, "idle -> attack")
	run_ticks(owner, um, 60)
	assert_eq(str(um.current()), "idle", "o ataque terminou")
	assert_gte(fnum(um, &"last_blend_seconds"), RETURN_BLEND_MIN, "attack -> idle")


## Heroina: com o W (Correnteza, D-069) ativo ela corre (clipe "run", Sprint_Loop da UAL);
## sem o W anda ("walk"). A troca walk -> run usa o blend de locomocao.
func test_d072_heroina_corre_com_o_w() -> void:
	var anims: Array = manifest("heroina").get("animations", []) as Array
	assert_has(anims, "run", "heroina.manifest.json: falta o clipe run (D-072)")
	var m: Node = kiting_hero()
	if m == null:
		return
	await tick_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	var um: UnitModel = model_of(p)
	if um == null or not model_api(um):
		return
	p.call(&"command_move", Vector3(10, 0, 0))
	await tick_frames(6)
	assert_eq(str(um.current()), "walk", "andando sem W")
	p.call(&"cast_w")
	var blend_at_switch: float = -1.0
	for i: int in 20:
		await tick_frames(1)
		if str(um.current()) == "run":
			blend_at_switch = fnum(um, &"last_blend_seconds")
			break
	assert_eq(str(um.current()), "run", "com o W ativo ela corre")
	assert_gte(blend_at_switch, LOCOMOTION_BLEND_MIN, "walk -> run suave")


## (5) Pelo menos 2 variacoes de parado OU respiracao procedural visivel, em todo modelo.
## Nos primeiros IDLE_CALM_SECONDS de parado o clipe e "idle" (os testes antigos leem isso).
func test_d072_variacao_de_parado() -> void:
	for name: String in UNIT_MODELS:
		var r: Array = rig(name)
		var owner: Node3D = r[0]
		var um: UnitModel = r[1]
		var rest: Vector3 = r[2]
		if not model_api(um):
			return
		var variants: PackedStringArray = um.call(&"idle_variants") as PackedStringArray
		assert_gt(variants.size(), 0, "%s: idle_variants vazio" % name)
		if variants.size() > 0:
			assert_eq(variants[0], "idle", "%s: o primeiro parado e o idle" % name)
		var breath: float = fnum(um, &"breathing_amplitude")
		assert_true(variants.size() >= 2 or breath >= BREATH_MIN,
			"%s: precisa de >= 2 clipes de parado ou respiracao >= %.3f (veio %d clipes, %.4f)"
			% [name, BREATH_MIN, variants.size(), breath])
		assert_lte(breath, BREATH_MAX, "%s: respiracao exagerada" % name)
		for v: String in variants:
			assert_true(um.player != null and um.player.has_animation(StringName(v)), "%s: clipe %s nao existe" % [name, v])
		var seen: Dictionary = {}
		var lo: float = 1.0e9
		var hi: float = -1.0e9
		var calm_ticks: int = int(IDLE_CALM_SECONDS / DT)
		for i: int in int(IDLE_VARIANT_MAX_SECONDS / DT):
			um.tick(DT)
			var cur: String = str(um.current())
			seen[cur] = true
			if i < calm_ticks:
				assert_eq(cur, "idle", "%s: variacao cedo demais (%.2f s)" % [name, float(i) * DT])
				if cur != "idle":
					break
			var s: float = um.model.scale.y / rest.y
			lo = minf(lo, s)
			hi = maxf(hi, s)
		assert_eq(owner.position, Vector3.ZERO, "parado nao anda")
		if variants.size() >= 2:
			var shown: int = 0
			for v: String in variants:
				if seen.has(v):
					shown += 1
			assert_gte(shown, 2, "%s: em %.0f s de parado so tocou %s" % [name, IDLE_VARIANT_MAX_SECONDS, seen.keys()])
		else:
			assert_gte(hi - lo, BREATH_MIN, "%s: respiracao nao aparece na escala do Model (%.4f)" % [name, hi - lo])
