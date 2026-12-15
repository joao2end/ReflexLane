extends "res://tests/_support/balanceamento_arsenal.gd"
## D-116 etapa D: balanceamento por bots da Armadura do Vento com cada uma das 7 armas.
## Rodar sozinho: .\scripts\test.ps1 -Filter test_balanceamento_arsenal_vento
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Balanceamento".


func test_vento_com_cada_arma() -> void:
	check_armor("armadura_vento")
