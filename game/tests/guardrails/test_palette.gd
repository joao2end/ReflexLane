extends GutTest
## Guardrail: the color palette stays coherent (docs/arte.md).

const REQUIRED: PackedStringArray = [
	"time_aliado", "time_inimigo", "arena_chao", "vida", "dano", "alcance",
]


func test_cores_obrigatorias_existem() -> void:
	for name: String in REQUIRED:
		assert_true(Palette.ALL.has(name), "falta a cor %s" % name)


func test_cores_distintas_entre_si() -> void:
	var keys: Array = Palette.ALL.keys()
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			var a: Color = Palette.ALL[keys[i]]
			var b: Color = Palette.ALL[keys[j]]
			var d: float = Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
			assert_gt(d, Palette.TOLERANCE * 2.0, "%s e %s quase iguais" % [keys[i], keys[j]])


func test_times_bem_diferentes() -> void:
	# Ally vs enemy must read apart instantly (hue gap of at least 90 degrees).
	var gap: float = absf(Palette.TIME_ALIADO.h - Palette.TIME_INIMIGO.h)
	gap = minf(gap, 1.0 - gap)
	assert_gt(gap, 0.25)


func test_personagens_se_destacam_do_chao() -> void:
	for name: String in ["time_aliado", "time_inimigo", "agua_base", "cristal_base", "planta_base", "vazio_base"]:
		var c: Color = Palette.ALL[name]
		assert_gt(c.get_luminance() - Palette.ARENA_CHAO.get_luminance(), 0.2, "%s pouco contraste com o chao" % name)
