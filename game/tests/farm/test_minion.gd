extends "res://tests/_support/contract_test.gd"
## D-007: minion toma dano; o ultimo golpe define quem ganha o CS.
## Minion: max_hp, hp, take_damage(amount: float, by_player: bool) -> bool (true = matou),
## is_dead() -> bool, sinal died(by_player: bool).

const MINION: String = "res://src/modes/farm/minion.gd"


func _minion(max_hp: float = 100.0) -> Node:
	var s: GDScript = need_script(MINION)
	if s == null:
		return null
	var m: Node = s.new() as Node
	if m == null:
		fail_test("contrato: minion.gd deve estender Node")
		return null
	if not need_prop(m, "max_hp") or not need_method(m, "take_damage") or not need_method(m, "is_dead"):
		m.free()
		return null
	m.set("max_hp", max_hp)
	add_child_autofree(m)
	return m


func test_nasce_com_vida_cheia() -> void:
	var m: Node = _minion(100.0)
	if m == null:
		return
	assert_almost_eq(num(m, "hp"), 100.0, 0.001)


func test_dano_nao_letal() -> void:
	var m: Node = _minion(100.0)
	if m == null:
		return
	assert_false(bool(m.call(&"take_damage", 30.0, false)))
	assert_almost_eq(num(m, "hp"), 70.0, 0.001)
	assert_false(bool(m.call(&"is_dead")))


func test_ultimo_golpe_do_jogador() -> void:
	var m: Node = _minion(100.0)
	if m == null:
		return
	watch_signals(m)
	m.call(&"take_damage", 90.0, false)
	assert_true(bool(m.call(&"take_damage", 50.0, true)))
	assert_true(bool(m.call(&"is_dead")))
	assert_almost_eq(num(m, "hp"), 0.0, 0.001, "hp nao pode ficar negativo")
	assert_signal_emitted_with_parameters(m, "died", [true])


func test_morto_por_inimigo_nao_e_do_jogador() -> void:
	var m: Node = _minion(100.0)
	if m == null:
		return
	watch_signals(m)
	m.call(&"take_damage", 100.0, false)
	assert_signal_emitted_with_parameters(m, "died", [false])


func test_dano_depois_de_morto_e_ignorado() -> void:
	var m: Node = _minion(100.0)
	if m == null:
		return
	watch_signals(m)
	m.call(&"take_damage", 100.0, true)
	assert_false(bool(m.call(&"take_damage", 10.0, true)), "nao pode matar duas vezes")
	assert_signal_emit_count(m, "died", 1)
