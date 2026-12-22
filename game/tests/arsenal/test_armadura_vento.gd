extends "res://tests/_support/arsenal.gd"
## D-116 etapa C: Armadura do Vento, parte que continua valendo depois da D-169.
## A D-169 trocou o kit inteiro (Q Rajada, W Redemoinho, E Passo do Vento, R Tornado, passiva Corrente
## de Ar): o comportamento e os numeros das habilidades sairam daqui e estao em
## tests/arsenal/test_kit_vento_d169.gd (contrato tests/CONTRATO_kits_d169.md). Ficam as regras da
## D-116 que nao dependem do kit: nomes/icones da barra pelos dados, D Flash de sempre + um Q que
## desloca (duas ferramentas de desvio), sem a Ressaca do Traje e o detalhe na cor da armadura.

const ID: String = "armadura_vento"


func test_hud_com_os_nomes_do_vento() -> void:
	await check_hud_names(ID)


func test_mantem_flash_e_q_que_desloca() -> void:
	await check_flash_and_q_move(ID)


func test_sem_ressaca() -> void:
	await check_no_ressaca(ID)


func test_detalhe_na_cor_do_vento() -> void:
	await check_detail(ID)
