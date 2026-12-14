extends "res://tests/_support/contract_test.gd"
## Dica de controles do HUD no Reflexo com a estrada ligada (D-085/D-091/D-092/D-099/D-083).
## Com a estrada, a camera sempre segue (nao existe centralizar com Espaco) e nao ha indicador de
## alcance nem attack-move (D-083): a dica nao pode citar "Espaço" nem "attack-move", e deve citar o
## dash do E ("E: investida") e o clique direito para mover. D-106: com a estrada a dica passa a citar
## "Espaço: pular" e "R: gancho" (sem centralizar). Decisao do testador: com terrain
## "off" o Reflexo segue como hoje (dica completa, ainda valida: Espaco centraliza a camera e o
## attack-move continua existindo; D-083 so esconde indicadores). Kiting inalterado (guarda).

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const REFLEXO: String = "res://src/modes/reflexo/reflexo_mode.tscn"


func _reflexo(terrain: String) -> Node:
	return spawn_mode(REFLEXO, {"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0], "max_hits": 999, "augments": "off", "terrain": terrain})


func _hint(m: Node) -> String:
	if m == null or not need_method(m, "get_hud"):
		return ""
	var h: Node = m.call(&"get_hud") as Node
	if h == null or not need_method(h, "get_controls_hint"):
		return ""
	return str(h.call(&"get_controls_hint"))


## D-106 (substitui o "sem Espaço" daqui): com a estrada, Espaço pula e R e o gancho. A dica cita
## "Espaço: pular" e "R: gancho", e continua sem centralizar camera e sem attack-move.
func test_estrada_sem_centralizar_nem_attack_move() -> void:
	var m: Node = _reflexo("auto")
	if m == null:
		return
	await wait_physics_frames(2)
	var hint: String = _hint(m)
	assert_ne(hint, "", "dica vazia")
	assert_false(hint.to_lower().contains("centraliz"), "dica cita centralizar camera com a estrada ligada: " + hint)
	assert_false(hint.to_lower().contains("attack-move"), "dica cita attack-move com a estrada ligada: " + hint)
	assert_string_contains(hint, "Espaço: pular", true)
	assert_string_contains(hint, "R: gancho", true)


func test_estrada_cita_dash_e_mover() -> void:
	var m: Node = _reflexo("auto")
	if m == null:
		return
	await wait_physics_frames(2)
	var hint: String = _hint(m)
	assert_string_contains(hint, "E: investida", true)
	assert_string_contains(hint, "Clique direito", true)


func test_reflexo_sem_estrada_mantem_dica_atual() -> void:
	var m: Node = _reflexo("off")
	if m == null:
		return
	await wait_physics_frames(2)
	var hint: String = _hint(m)
	for part: String in ["Clique direito", "attack-move", "S", "Espaço"]:
		assert_string_contains(hint, part, true)


func test_kiting_dica_inalterada() -> void:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(2)
	var hint: String = _hint(m)
	for part: String in ["Clique direito", "attack-move", "S: parar", "Espaço", "Y: travar/soltar câmera"]:
		assert_string_contains(hint, part, true)
