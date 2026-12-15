extends "res://tests/_support/balanceamento_arsenal.gd"
## D-116 etapa D: balanceamento por bots do Traje da Mare com cada uma das 7 armas, e a guarda:
## Traje + Jato d'Agua pelo run_kiting_loadout == run_kiting de sempre (mesma partida).
## Rodar sozinho: .\scripts\test.ps1 -Filter test_balanceamento_arsenal_traje
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Balanceamento".


func test_traje_com_jato_igual_ao_kiting_de_sempre() -> void:
	var r: Object = _runner()
	if r == null:
		return
	for seed: int in [1, 2]:
		var base: Variant = r.call(&"run_kiting", self, "ouro", TYPICAL_REACTION_MS["ouro"], TYPICAL_ACCURACY, seed)
		var lo: Dictionary = run_combo("traje_mare", "jato_agua", "ouro", TYPICAL_REACTION_MS["ouro"], TYPICAL_ACCURACY, seed)
		if not (base is Dictionary) or lo.is_empty():
			return
		for k: String in ["won", "phase", "restarts", "hits", "steps"]:
			assert_eq(lo[k], (base as Dictionary)[k], "semente %d: %s igual (montagem padrao nao muda o Kiting)" % [seed, k])


func test_traje_com_cada_arma() -> void:
	check_armor("traje_mare")
