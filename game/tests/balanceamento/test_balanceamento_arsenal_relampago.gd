extends "res://tests/_support/balanceamento_arsenal.gd"
## D-116 etapa D: balanceamento por bots da Armadura do Relampago com cada uma das 7 armas.
## Rodar sozinho: .\scripts\test.ps1 -Filter test_balanceamento_arsenal_relampago
## Contrato: tests/CONTRATO_arsenal_d116.md, secao "Balanceamento".


func test_relampago_com_cada_arma() -> void:
	check_armor("armadura_relampago")
