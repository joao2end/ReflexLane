extends "res://tests/_support/arsenal.gd"
## D-116 etapa C: Armadura de Pedra, parte que continua valendo depois da D-169.
## A D-169 trocou o kit inteiro (Q Muralha, W Pele de Pedra, E Tremor, R Avalanche, passiva Firmeza):
## o comportamento e os numeros das habilidades sairam daqui e estao em
## tests/arsenal/test_kit_pedra_d169.gd (contrato tests/CONTRATO_kits_d169.md). Ficam as regras da
## D-116 que nao dependem do kit: nomes/icones da barra pelos dados, D Flash de sempre, sem a Ressaca
## do Traje e o detalhe na cor da armadura. O "Q que desloca" da D-116 sai para a Pedra: pela D-169 o
## Q dela e a Muralha (parede que bloqueia tiros e inimigos), que com o Flash formam as duas
## ferramentas de desvio (leitura do testador, listada no relatorio).

const ID: String = "armadura_pedra"


func test_hud_com_os_nomes_da_pedra() -> void:
	await check_hud_names(ID)


func test_mantem_o_flash() -> void:
	var m: Node = await armored(ID)
	var p: Node3D = hero(m)
	if p == null:
		return
	var kit: Resource = load(KIT_PATH)
	var a: Vector3 = p.global_position
	p.call(&"cast_flash", a + Vector3(10.0, 0.0, 0.0))
	await step(1)
	assert_almost_eq(gdist(p.global_position, a), float(kit.get("flash_distance")), 0.1, "Flash de sempre")
	assert_almost_eq(float(p.call(&"cooldown_duration", "d")), float(kit.get("flash_cooldown")), EPS,
		"recarga do Flash de sempre")


func test_sem_ressaca() -> void:
	await check_no_ressaca(ID)


func test_detalhe_na_cor_da_pedra() -> void:
	await check_detail(ID)
