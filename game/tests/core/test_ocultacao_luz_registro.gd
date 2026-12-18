extends "res://tests/_support/contract_test.gd"
## D-141 + D-144: registro de luzes (res://src/core/light_registry.gd, LightRegistry). E por ele
## que as luzes dos efeitos (D-144) entram no calculo de visibilidade: capacidade fixa, sem
## alocar ao acender/apagar/amostrar, soma das luzes pontuais pela distancia no chao (x, z).
## Contrato: tests/CONTRATO_ocultacao_luz_d141.md.

const OL = preload("res://tests/_support/ocultacao_luz.gd")

const CYCLES: int = 2000
const SAMPLES: int = 10000
const LIGHTS_FOR_TIMING: int = 16
## Generoso (PC compartilhado): media por amostra com 16 luzes acesas.
const MAX_SAMPLE_MS: float = 0.05


func _reg() -> Array:
	var s: GDScript = need_script(OL.REGISTRY_PATH)
	var c: GDScript = need_script(OL.SCRIPT_PATH)
	var p: Resource = OL.params()
	if s == null or c == null:
		return []
	if p == null:
		fail_test("contrato: falta %s" % OL.DATA_PATH)
		return []
	var r: Object = s.new(p)
	if r == null:
		fail_test("contrato: LightRegistry.new(params)")
		return []
	for m: String in OL.REGISTRY_API:
		if not need_method(r, m):
			return []
	return [r, c, p]


func test_vazio_e_capacidade() -> void:
	var a: Array = _reg()
	if a.is_empty():
		return
	var r: Object = a[0]
	assert_eq(int(r.call(&"get_count")), 0, "comeca vazio")
	assert_gte(int(r.call(&"get_capacity")), OL.CAPACITY_MIN, "cabe o pool de luzes da D-144")
	assert_almost_eq(float(r.call(&"sample", Vector3(3, 0, 4))), 0.0, OL.EPS, "sem luzes: nada")
	var s: GDScript = load(OL.REGISTRY_PATH) as GDScript
	var r2: Object = s.new()
	assert_not_null(r2, "LightRegistry.new() sem argumento usa os dados padrao")


func test_uma_luz_segue_a_queda_pura() -> void:
	var a: Array = _reg()
	if a.is_empty():
		return
	var r: Object = a[0]
	var c: GDScript = a[1]
	var p: Resource = a[2]
	var at: Vector3 = Vector3(10, 0, -5)
	var id: int = int(r.call(&"add_light", at, 6.0, 0.8))
	assert_gte(id, 0, "add_light devolve um id")
	assert_true(bool(r.call(&"is_active", id)), "ativa")
	assert_eq(int(r.call(&"get_count")), 1, "conta 1")
	assert_eq(r.call(&"get_light_position", id), at, "posicao")
	assert_almost_eq(float(r.call(&"get_light_radius", id)), 6.0, OL.EPS, "raio")
	assert_almost_eq(float(r.call(&"get_light_intensity", id)), 0.8, OL.EPS, "intensidade")
	for d: float in [0.0, 1.0, 2.5, 4.0, 5.5, 6.0, 9.0]:
		var want: float = OL.point(c, p, d, 6.0, 0.8)
		assert_almost_eq(float(r.call(&"sample", at + Vector3(d, 0, 0))), want, OL.EPS, "a %.1f m = point_light" % d)
	# Distancia no chao: a altura nao conta (a LuzHeroina fica acima da cabeca, D-104).
	assert_almost_eq(float(r.call(&"sample", at + Vector3(3, 7, 0))), OL.point(c, p, 3.0, 6.0, 0.8), OL.EPS, "altura ignorada")
	assert_eq(int(r.call(&"add_light", at, 0.0, 1.0)), -1, "raio <= 0: recusa (-1)")


func test_soma_limita_e_apaga() -> void:
	var a: Array = _reg()
	if a.is_empty():
		return
	var r: Object = a[0]
	var at: Vector3 = Vector3.ZERO
	var i1: int = int(r.call(&"add_light", at, 5.0, 0.4))
	var i2: int = int(r.call(&"add_light", at + Vector3(0.5, 0, 0), 5.0, 0.4))
	assert_almost_eq(float(r.call(&"sample", at)), 0.8, OL.EPS, "luzes somam")
	var i3: int = int(r.call(&"add_light", at, 5.0, 0.9))
	assert_almost_eq(float(r.call(&"sample", at)), 1.0, OL.EPS, "soma limitada a 1")
	r.call(&"remove_light", i3)
	r.call(&"remove_light", i2)
	assert_false(bool(r.call(&"is_active", i2)), "apagada")
	assert_almost_eq(float(r.call(&"sample", at)), 0.4, OL.EPS, "so a que sobrou")
	r.call(&"set_light", i1, Vector3(20, 0, 0), 5.0, 0.4)
	assert_almost_eq(float(r.call(&"sample", at)), 0.0, OL.EPS, "set_light move a luz")
	assert_almost_eq(float(r.call(&"sample", Vector3(20, 0, 0))), 0.4, OL.EPS, "na nova posicao")
	r.call(&"set_light_intensity", i1, 0.0)
	assert_almost_eq(float(r.call(&"sample", Vector3(20, 0, 0))), 0.0, OL.EPS, "intensidade 0 = apagada")
	r.call(&"remove_light", 999)
	r.call(&"remove_light", -1)
	r.call(&"clear")
	assert_eq(int(r.call(&"get_count")), 0, "clear apaga tudo (ids invalidos sem erro)")


func test_capacidade_cheia_recusa() -> void:
	var a: Array = _reg()
	if a.is_empty():
		return
	var r: Object = a[0]
	var cap: int = int(r.call(&"get_capacity"))
	var ids: Dictionary = {}
	for k: int in cap:
		var id: int = int(r.call(&"add_light", Vector3(k, 0, 0), 2.0, 0.5))
		assert_gte(id, 0, "luz %d cabe" % k)
		ids[id] = true
	assert_eq(ids.size(), cap, "ids distintos")
	assert_eq(int(r.call(&"add_light", Vector3.ZERO, 2.0, 0.5)), -1, "cheio: -1 (pool fixo, D-144)")
	assert_eq(int(r.call(&"get_count")), cap, "conta = capacidade")
	r.call(&"remove_light", ids.keys()[0])
	assert_gte(int(r.call(&"add_light", Vector3.ZERO, 2.0, 0.5)), 0, "depois de apagar uma, cabe de novo")


func test_luz_que_segue_um_no() -> void:
	var a: Array = _reg()
	if a.is_empty():
		return
	var r: Object = a[0]
	var c: GDScript = a[1]
	var p: Resource = a[2]
	var n: Node3D = Node3D.new()
	add_child(n)
	n.global_position = Vector3(4, 2, 4)
	var id: int = int(r.call(&"add_follow_light", n, 5.0, 1.0))
	assert_gte(id, 0, "add_follow_light devolve um id")
	assert_almost_eq(float(r.call(&"sample", Vector3(4, 0, 4))), 1.0, OL.EPS, "no no")
	n.global_position = Vector3(-6, 0, 1)
	assert_almost_eq(float(r.call(&"sample", Vector3(-6, 0, 1))), 1.0, OL.EPS, "segue o no sem chamar set_light")
	assert_almost_eq(float(r.call(&"sample", Vector3(4, 0, 4))), OL.point(c, p, Vector2(10, 3).length(), 5.0, 1.0), OL.EPS, "longe do no")
	n.free()
	assert_almost_eq(float(r.call(&"sample", Vector3(-6, 0, 1))), 0.0, OL.EPS, "no liberado nao ilumina (sem erro)")


func test_sem_alocacao_ao_acender_apagar_e_amostrar() -> void:
	var a: Array = _reg()
	if a.is_empty():
		return
	var r: Object = a[0]
	var keep: Node3D = Node3D.new()
	add_child_autofree(keep)
	r.call(&"add_follow_light", keep, 8.0, 1.0)
	# Aquecimento (primeira chamada de cada caminho).
	var w: int = int(r.call(&"add_light", Vector3.ZERO, 3.0, 0.5))
	r.call(&"sample", Vector3.ONE)
	r.call(&"remove_light", w)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var acc: float = 0.0
	for k: int in CYCLES:
		var id: int = int(r.call(&"add_light", Vector3(k % 7, 0, k % 5), 3.0, 0.5))
		r.call(&"set_light", id, Vector3(k % 3, 0, 1), 4.0, 0.7)
		acc += float(r.call(&"sample", Vector3(1, 0, 1)))
		r.call(&"remove_light", id)
	var after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_eq(after, before, "acender/mover/amostrar/apagar nao cria objetos (D-002)")
	assert_gt(acc, 0.0, "(usou o resultado)")


func test_amostrar_e_barato() -> void:
	var a: Array = _reg()
	if a.is_empty():
		return
	var r: Object = a[0]
	for k: int in LIGHTS_FOR_TIMING:
		r.call(&"add_light", Vector3(k * 2.0, 0, -k), 4.0, 0.6)
	r.call(&"sample", Vector3.ZERO)
	var t0: int = Time.get_ticks_usec()
	var acc: float = 0.0
	for k: int in SAMPLES:
		acc += float(r.call(&"sample", Vector3(k % 30, 0, -(k % 13))))
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / float(SAMPLES)
	assert_lt(ms, MAX_SAMPLE_MS, "amostra por inimigo barata (%.4f ms com %d luzes)" % [ms, LIGHTS_FOR_TIMING])
	assert_gt(acc, 0.0, "(usou o resultado)")
