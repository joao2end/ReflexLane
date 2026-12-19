class_name Miniaturas
extends RefCounted
## D-162: the pre-rendered thumbnail of each Loja/Montagem piece (res://assets/miniaturas/<id>.png,
## made by harness/miniaturas/gerar_miniaturas.gd via scripts/miniaturas.ps1). Loaded through the
## ResourceLoader cache: the same Texture2D instance on every call and screen, nothing rendered or
## created when a screen opens. Contract: tests/CONTRATO_imagens_loja_d162.md, "Classe Miniaturas".

const DIR: String = "res://assets/miniaturas/"


static func path_for(id: String) -> String:
	return DIR + id + ".png"


## The thumbnail of `id`; null when the piece has none (no placeholder).
static func texture_for(id: String) -> Texture2D:
	var p: String = path_for(id)
	if id.is_empty() or not ResourceLoader.exists(p):
		return null
	return load(p) as Texture2D
