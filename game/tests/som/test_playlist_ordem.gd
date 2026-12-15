extends "res://tests/_support/playlist.gd"
## D-124: ordem embaralhada sem repetir a faixa anterior (PlaylistOrder, puro e deterministico).
## Contrato: tests/CONTRATO_playlist_d124.md (secao 2).


func _order(count: int, seed: int) -> Object:
	var s: GDScript = need_script(ORDER_SCRIPT)
	if s == null:
		return null
	var o: Object = s.new(count, seed)
	for meth: String in ["next", "last", "reset", "avoid"]:
		if not need_method(o, meth):
			return null
	return o


func _picks(o: Object, n: int) -> Array[int]:
	var out: Array[int] = []
	if o == null:
		return out
	for i: int in n:
		out.append(int(o.call(&"next")))
	return out


func test_cada_bloco_e_uma_permutacao_e_nunca_repete_em_seguida() -> void:
	var o: Object = _order(8, 7)
	if o == null:
		return
	var p: Array[int] = _picks(o, 400)
	if p.size() < 400:
		return
	for b: int in 50:
		var seen: Dictionary = {}
		for i: int in 8:
			seen[p[b * 8 + i]] = true
		assert_eq(seen.size(), 8, "bloco %d usa as 8 faixas uma vez" % b)
	for i: int in range(1, p.size()):
		assert_ne(p[i], p[i - 1], "sem repeticao imediata (posicao %d)" % i)
	for v: int in p:
		assert_between(v, 0, 7)
	assert_eq(int(o.call(&"last")), p[p.size() - 1], "last() = ultima escolha")


func test_mesma_semente_mesma_ordem_e_ordens_diferentes() -> void:
	var a: Array[int] = _picks(_order(8, 11), 64)
	var b: Array[int] = _picks(_order(8, 11), 64)
	assert_eq(a, b, "mesma semente = mesma ordem")
	var different: bool = false
	var identity: bool = true
	for seed: int in 6:
		var x: Array[int] = _picks(_order(8, seed), 8)
		different = different or x != a.slice(0, 8)
		for i: int in x.size():
			identity = identity and x[i] == i
	assert_true(different, "sementes diferentes dao ordens diferentes")
	assert_false(identity, "a ordem e embaralhada, nao 0,1,2...")


func test_casos_pequenos() -> void:
	var one: Array[int] = _picks(_order(1, 3), 5)
	assert_eq(one, [0, 0, 0, 0, 0] as Array[int], "uma faixa so: repete (nao ha alternativa)")
	var two: Array[int] = _picks(_order(2, 3), 6)
	for i: int in range(1, two.size()):
		assert_ne(two[i], two[i - 1], "duas faixas alternam")
	var zero: Object = _order(0, 1)
	if zero != null:
		assert_eq(int(zero.call(&"next")), -1, "lista vazia: -1")


func test_avoid_e_reset() -> void:
	var o: Object = _order(8, 0)
	if o == null:
		return
	for seed: int in 40:
		o.call(&"reset", seed)
		var avoid: int = seed % 8
		o.call(&"avoid", avoid)
		assert_ne(int(o.call(&"next")), avoid, "a primeira escolha nunca e a faixa evitada (semente %d)" % seed)
	o.call(&"reset", 5)
	var a: Array[int] = _picks(o, 16)
	assert_eq(a, _picks(_order(8, 5), 16), "reset(semente) recomeca a mesma sequencia")
	var fresh: Object = _order(8, 1)
	if fresh != null:
		assert_eq(int(fresh.call(&"last")), -1, "sem escolhas, last() = -1")
