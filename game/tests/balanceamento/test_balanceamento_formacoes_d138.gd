extends "res://tests/_support/contract_test.gd"
## D-138 + D-136/D-055: as partidas do balanceamento (BalanceRunner) ja trazem as formacoes;
## as suites travadas de tests/balanceamento/ (Misto, Range, Melee, chefe, mundo aberto)
## continuam com as mesmas metas e orcamentos, agora com formacoes (o implementador reajusta os
## dados de formacoes.tres, nunca os testes). Este arquivo so prova que as formacoes estao ativas
## no runner (uma por fase, do plano, e a escolta no chefe), que o robo perfeito vence com elas
## e que o KitingBot nao tem codigo de formacao (ele enfrenta com a logica que ja tem).
## Nao duplica as suites de balanceamento. Contrato: tests/CONTRATO_formacoes_d138.md.

const KITING_SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const KITING_BOT: String = "res://src/sim/kiting_bot.gd"
const FORMATIONS_SCRIPT: String = "res://src/core/enemy_formations.gd"
const SUBS: PackedStringArray = ["misto", "range", "melee"]
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
## Mesmo teto medio por partida dos testes travados.
const MEAN_WALL_SECONDS_MAX: float = 3.0
const BOT_FORBIDDEN: PackedStringArray = ["formation", "formacao", "formação", "cerco", "barreira", "cunha", "pinca", "escolta"]

var _ids: PackedStringArray = PackedStringArray()
var _hooked: bool = false


func _on_node_added(n: Node) -> void:
	if n.scene_file_path != KITING_SCENE:
		return
	if n.has_signal(&"formation_started"):
		_hooked = true
		n.connect(&"formation_started", func(id: String) -> void: _ids.append(id))


func test_partidas_do_runner_entram_em_formacao() -> void:
	var s: GDScript = need_script(FORMATIONS_SCRIPT)
	if s == null:
		return
	var runner: BalanceRunner = BalanceRunner.new()
	var tree: SceneTree = get_tree()
	tree.node_added.connect(_on_node_added)
	var wall: float = 0.0
	for sub: String in SUBS:
		_ids = PackedStringArray()
		_hooked = false
		var t0: int = Time.get_ticks_usec()
		var r: Dictionary = runner.run_kiting(self, "medio", PERFECT_REACTION_MS, PERFECT_ACCURACY, 1, sub)
		wall += float(Time.get_ticks_usec() - t0) / 1.0e6
		assert_true(_hooked, "contrato: o modo do runner emite formation_started(id)")
		assert_true(bool(r.get("won", false)), "%s: robo perfeito vence com as formacoes (fase %d, %d reinicios)" % [
			sub, int(r.get("phase", 0)), int(r.get("restarts", 0))])
		for p: int in range(1, KitingRun.LAST_PHASE + 1):
			var want: String = str(s.call(&"formation_for_phase", p, sub))
			assert_true(_ids.has(want), "%s fase %d: a leva entrou em %s (vistas: %s)" % [sub, p, want, _ids])
		assert_true(_ids.has("escolta"), "%s: os chefes entraram com escolta" % sub)
	tree.node_added.disconnect(_on_node_added)
	assert_lt(wall / float(SUBS.size()), MEAN_WALL_SECONDS_MAX,
		"orcamento por partida com formacoes: media %.2f s (< %.1f s)" % [wall / float(SUBS.size()), MEAN_WALL_SECONDS_MAX])


func test_robo_nao_tem_codigo_de_formacao() -> void:
	var s: GDScript = need_script(KITING_BOT)
	if s == null:
		return
	var src: String = s.source_code.to_lower()
	for w: String in BOT_FORBIDDEN:
		assert_false(src.contains(w), "o KitingBot nao trata formacoes a parte (achou '%s')" % w)
