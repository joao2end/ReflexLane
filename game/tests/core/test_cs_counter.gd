extends "res://tests/_support/contract_test.gd"
## D-007: so o ultimo golpe do jogador conta CS. CS/min alimenta o elo (D-009).

const COUNTER: String = "res://src/core/cs_counter.gd"


func _counter() -> Object:
	var s: GDScript = need_script(COUNTER)
	if s == null:
		return null
	var c: Object = s.new()
	if not need_method(c, "register_kill") or not need_method(c, "cs_per_min"):
		return null
	return c


func test_comeca_em_zero() -> void:
	var c: Object = _counter()
	if c == null:
		return
	assert_eq(int(num(c, "cs")), 0)


func test_so_kill_do_jogador_conta() -> void:
	var c: Object = _counter()
	if c == null:
		return
	c.call(&"register_kill", true)
	c.call(&"register_kill", false)
	c.call(&"register_kill", false)
	c.call(&"register_kill", true)
	assert_eq(int(num(c, "cs")), 2)


func test_cs_por_minuto() -> void:
	var c: Object = _counter()
	if c == null:
		return
	for i: int in 10:
		c.call(&"register_kill", true)
	assert_almost_eq(float(c.call(&"cs_per_min", 150.0)), 4.0, 0.001)
	assert_almost_eq(float(c.call(&"cs_per_min", 60.0)), 10.0, 0.001)


func test_cs_por_minuto_no_tempo_zero_nao_divide_por_zero() -> void:
	var c: Object = _counter()
	if c == null:
		return
	c.call(&"register_kill", true)
	assert_almost_eq(float(c.call(&"cs_per_min", 0.0)), 0.0, 0.001)
