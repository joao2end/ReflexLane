extends "res://tests/_support/contract_test.gd"
## D-134 + D-055: as partidas do balanceamento (BalanceRunner) ja trazem os chefes; os testes
## travados de tests/balanceamento/ (Misto, Range, Melee) continuam com as mesmas metas e o mesmo
## orcamento de tempo, agora com chefes (o implementador reajusta os dados). O robo enfrenta o
## chefe com a logica que ja tem (nada de codigo especial para chefe no KitingBot).
## Contrato: tests/CONTRATO_chefe_d134.md.

const KITING_SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const KITING_BOT: String = "res://src/sim/kiting_bot.gd"
const SUBS: PackedStringArray = ["misto", "range", "melee"]
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
## Mesmo teto dos testes travados (tests/_support/balanceamento_submodo.gd, test_balanceamento.gd).
const MEAN_WALL_SECONDS_MAX: float = 2.5
## Palavras que o robo nao pode usar (ele nao sabe o que e chefe).
const BOT_FORBIDDEN: PackedStringArray = ["chefe", "boss"]

var _spawned: int = 0
var _defeated: int = 0
var _hooked: bool = false


func _on_node_added(n: Node) -> void:
	if n.scene_file_path != KITING_SCENE:
		return
	if n.has_signal(&"boss_spawned") and n.has_signal(&"boss_defeated"):
		_hooked = true
		n.connect(&"boss_spawned", func(_b: Node3D) -> void: _spawned += 1)
		n.connect(&"boss_defeated", func(_b: Node3D) -> void: _defeated += 1)


func test_partidas_do_runner_tem_um_chefe_por_fase() -> void:
	var runner: BalanceRunner = BalanceRunner.new()
	var tree: SceneTree = get_tree()
	tree.node_added.connect(_on_node_added)
	var wall: float = 0.0
	for sub: String in SUBS:
		_spawned = 0
		_defeated = 0
		_hooked = false
		var t0: int = Time.get_ticks_usec()
		var r: Dictionary = runner.run_kiting(self, "desafiante", PERFECT_REACTION_MS, PERFECT_ACCURACY, 1, sub)
		wall += float(Time.get_ticks_usec() - t0) / 1.0e6
		assert_true(_hooked, "contrato: o modo do runner emite boss_spawned/boss_defeated")
		assert_true(bool(r.get("won", false)), "%s: robo perfeito vence com os chefes (fase %d, %d reinicios)" % [
			sub, int(r.get("phase", 0)), int(r.get("restarts", 0))])
		assert_eq(_defeated, KitingRun.LAST_PHASE, "%s: vencer = derrubar o chefe de cada uma das 5 fases" % sub)
		assert_gte(_spawned, KitingRun.LAST_PHASE, "%s: um chefe surgiu em cada fase" % sub)
	tree.node_added.disconnect(_on_node_added)
	assert_lt(wall / float(SUBS.size()), MEAN_WALL_SECONDS_MAX,
		"orcamento por partida com chefes: media %.2f s (< %.1f s)" % [wall / float(SUBS.size()), MEAN_WALL_SECONDS_MAX])


func test_robo_enfrenta_o_chefe_com_a_logica_que_ja_tem() -> void:
	var s: GDScript = need_script(KITING_BOT)
	if s == null:
		return
	var src: String = s.source_code.to_lower()
	for w: String in BOT_FORBIDDEN:
		assert_false(src.contains(w), "o KitingBot nao trata o chefe a parte (achou '%s')" % w)
