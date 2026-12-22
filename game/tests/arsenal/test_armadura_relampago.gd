extends "res://tests/_support/arsenal.gd"
## D-116 etapa C: Armadura do Relampago, parte que continua valendo depois da D-169.
## A D-169 trocou o kit inteiro (Q Salto Relampago, W Corrente, E Sobrecarga, R Tempestade, passiva
## Carga): o comportamento e os numeros das habilidades sairam daqui e estao em
## tests/arsenal/test_kit_relampago_d169.gd (contrato tests/CONTRATO_kits_d169.md). Ficam as regras
## da D-116 que nao dependem do kit: nomes/icones da barra pelos dados, D Flash de sempre + um Q que
## desloca (o Salto) e o detalhe na cor da armadura. (A Ressaca do Traje nunca vale aqui; como a
## passiva Carga da D-169 tambem conta 3 acertos, o "sem Ressaca" fica coberto pelo teste da Carga.)

const ID: String = "armadura_relampago"


func test_hud_com_os_nomes_do_relampago() -> void:
	await check_hud_names(ID)


func test_mantem_flash_e_q_que_desloca() -> void:
	await check_flash_and_q_move(ID)


func test_detalhe_na_cor_do_relampago() -> void:
	await check_detail(ID)
