extends "res://tests/_support/contract_test.gd"
## Bug do usuario (D-080/D-081): "As habilidades do campeao nao estao com nenhum som".
## Medida: Sfx.play() e chamado e um AudioStreamPlayer3D do pool toca o .wav certo no barramento
## SFX (nada falha em silencio). Mas o que SAI no barramento SFX e quase nada: medindo o audio
## mixado (AudioEffectCapture no barramento SFX, driver Dummy do headless mixa em tempo real),
## os sons da heroina saem 10 a 25 dB abaixo dos outros efeitos. Somam-se:
##   1. volume do banco -15 dB (volume_db -6 + volumes -9, regra da D-080);
##   2. som posicional (AudioStreamPlayer3D) com o ouvinte na camera a 30 m (Arena.CAMERA_DISTANCE)
##      e unit_size 18: atenuacao por distancia;
##   3. o filtro de atenuacao padrao do AudioStreamPlayer3D (5 kHz, -24 dB) corta os agudos, e a
##      bateria suave da D-081 e quase toda aguda (hi-hat, shaker, crash, brush: 70-80% da energia
##      acima de 5 kHz) -> W, R, hero_shot e q_dash ficam entre -35 e -40 dBFS de pico.
## Com a trilha e os disparos inimigos por cima, nao se ouve nada.
## Os medidores usam o nivel antes do fader do barramento (as Opcoes do jogador nao mudam a medida)
## e as opcoes padrao do AudioSettings (sem tocar no arquivo do jogador). Nada sai no alto-falante
## (headless usa o driver Dummy).
## Contrato: tests/CONTRATO_som.md, secao "Sons da heroina audiveis".

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const REFLEXO: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const SONS_DATA: String = "res://data/sons.tres"
const BUS_SFX: StringName = &"SFX"
const BUS_MASTER: StringName = &"Master"
const HERO_EVENTS: PackedStringArray = ["hero_shot", "player_attack", "ability_q", "q_dash", "ability_w",
	"ability_e", "ability_r", "flash", "heal"]
## Pico minimo (dBFS, no barramento SFX antes do fader) de cada acao da heroina.
const MIN_PEAK_DB: float = -25.0
## Barramento SFX com as opcoes padrao: acima disto.
const MIN_BUS_DB: float = -30.0
## Tempo real (ms) para o som anterior acabar e janela de medida depois do comando.
const DRAIN_MS: int = 1100
const MEASURE_MS: int = 700
const FRAME_MS: int = 16
const NO_SETTINGS_FILE: String = "user://test_audio_padrao_inexistente_%d.cfg"

var _cap: AudioEffectCapture
var _cap_bus: int = -1


func before_each() -> void:
	super()
	# Opcoes padrao (arquivo inexistente: nada e lido nem gravado do jogador).
	var path: String = NO_SETTINGS_FILE % OS.get_process_id()
	var a: AudioSettings = AudioSettings.new(path)
	a.apply()
	_cap_bus = AudioServer.get_bus_index(BUS_SFX)
	if _cap_bus >= 0:
		_cap = AudioEffectCapture.new()
		_cap.buffer_length = 2.0
		AudioServer.add_bus_effect(_cap_bus, _cap)


func after_each() -> void:
	if _cap_bus >= 0 and _cap != null:
		for i: int in AudioServer.get_bus_effect_count(_cap_bus):
			if AudioServer.get_bus_effect(_cap_bus, i) == _cap:
				AudioServer.remove_bus_effect(_cap_bus, i)
				break
	_cap = null
	AudioSettings.shared().apply()
	super()


## Pico (dBFS) mixado no barramento SFX durante `ms` de tempo real.
func _peak_db(ms: int) -> float:
	if _cap == null:
		return -200.0
	_cap.clear_buffer()
	var t0: int = Time.get_ticks_msec()
	var peak: float = 0.0
	while Time.get_ticks_msec() - t0 < ms:
		# O mixer (driver Dummy) anda em tempo real e o jogo em --fixed-fps: segura cada quadro
		# ~1/60 s para o tempo do jogo andar junto com o do audio.
		OS.delay_msec(FRAME_MS)
		await get_tree().process_frame
		var k: int = _cap.get_frames_available()
		if k > 0:
			for v: Vector2 in _cap.get_buffer(k):
				peak = maxf(peak, maxf(absf(v.x), absf(v.y)))
	return linear_to_db(peak) if peak > 0.0 else -200.0


func _drain() -> float:
	return await _peak_db(DRAIN_MS)


func _hero(m: Node) -> Node3D:
	if not need_method(m, "get_player"):
		return null
	var p: Node3D = m.call(&"get_player") as Node3D
	if p == null:
		fail_test("get_player() devolveu null")
	return p


## Mede o pico depois de `action` (Callable sem argumentos) e confere o piso.
func _check(mode_name: String, label: String, action: Callable) -> float:
	await _drain()
	var before: float = await _peak_db(150)
	action.call()
	await get_tree().process_frame
	var voices: String = _voices()
	var peak: float = await _peak_db(MEASURE_MS)
	assert_ne(voices, "", "%s: '%s' foi usado (alguma voz do Sfx comecou a tocar)" % [mode_name, label])
	assert_gte(peak, MIN_PEAK_DB,
		"%s: '%s' tem de ser audivel: pico no barramento SFX %.1f dBFS (minimo %.1f; antes do comando %.1f; vozes: %s)" %
		[mode_name, label, peak, MIN_PEAK_DB, before, voices])
	return peak


func test_opcoes_padrao_deixam_o_barramento_sfx_audivel() -> void:
	var sfx: int = AudioServer.get_bus_index(BUS_SFX)
	assert_gte(sfx, 0, "existe o barramento SFX")
	if sfx < 0:
		return
	assert_false(AudioServer.is_bus_mute(sfx), "SFX nao fica mudo com as opcoes padrao")
	assert_gt(AudioServer.get_bus_volume_db(sfx), MIN_BUS_DB, "SFX acima de %.0f dB com as opcoes padrao" % MIN_BUS_DB)
	var master: int = AudioServer.get_bus_index(BUS_MASTER)
	assert_false(AudioServer.is_bus_mute(master), "Master nao fica mudo com as opcoes padrao")
	assert_eq(AudioServer.get_bus_send(sfx), BUS_MASTER, "SFX vai para o Master")


func test_wavs_da_heroina_importam_com_dados() -> void:
	var bank: Resource = load(SONS_DATA)
	assert_not_null(bank, "sons.tres carrega")
	if bank == null:
		return
	var sounds: Dictionary = bank.get("sounds") as Dictionary
	for ev: String in HERO_EVENTS:
		var path: String = str(sounds.get(ev, ""))
		assert_ne(path, "", "%s esta mapeado em sons.tres" % ev)
		if path == "":
			continue
		assert_true(ResourceLoader.exists(path), "%s: %s existe (importado)" % [ev, path])
		var s: AudioStream = load(path) as AudioStream
		assert_not_null(s, "%s: %s carrega como AudioStream" % [ev, path])
		if s == null:
			continue
		assert_gt(s.get_length(), 0.05, "%s: %s tem duracao" % [ev, path])
		var w: AudioStreamWAV = s as AudioStreamWAV
		if w != null:
			assert_gt(w.data.size(), 0, "%s: %s tem amostras" % [ev, path])


## O comando da heroina chega ao pool: uma voz do Sfx toca o stream do evento no barramento SFX,
## com pitch > 0 e volume acima do piso. (Hoje passa: o problema e o nivel que sai, abaixo.)
func test_cada_habilidade_poe_uma_voz_tocando_no_sfx() -> void:
	var m: Node = spawn_mode(KITING, {"elo": "bronze", "player_pos": [0, 0, 0],
		"enemies": [[3, 0, 0]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(3)
	var p: Node3D = _hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 999.0)
	var bank: Resource = load(SONS_DATA)
	var sounds: Dictionary = bank.get("sounds") as Dictionary
	var casts: Dictionary = {
		"ability_q": func() -> void: p.call(&"cast_q", p.global_position + Vector3(-3, 0, 0)),
		"ability_w": func() -> void: p.call(&"cast_w"),
		"ability_r": func() -> void: p.call(&"cast_r"),
		"flash": func() -> void: p.call(&"cast_flash", p.global_position + Vector3(0, 0, -2)),
		"heal": func() -> void: p.call(&"cast_heal"),
	}
	for ev: String in casts:
		(casts[ev] as Callable).call()
		await wait_physics_frames(1)
		var found: bool = false
		for v: Node in Sfx.get_children():
			var stream: AudioStream = v.get(&"stream") as AudioStream
			if stream == null or not bool(v.get(&"playing")):
				continue
			if stream.resource_path != str(sounds.get(ev, "")):
				continue
			found = true
			assert_eq(StringName(v.get(&"bus")), BUS_SFX, "%s toca no barramento SFX" % ev)
			assert_gt(float(v.get(&"pitch_scale")), 0.0, "%s com pitch > 0" % ev)
			assert_gt(float(v.get(&"volume_db")), MIN_BUS_DB, "%s com volume_db > %.0f" % [ev, MIN_BUS_DB])
		assert_true(found, "%s: uma voz do Sfx esta tocando %s" % [ev, sounds.get(ev, "")])


func test_habilidades_e_ataque_audiveis_no_kiting() -> void:
	# Inimigos longe e parados seguram a fase aberta (matar o de perto nao encerra a partida).
	var m: Node = spawn_mode(KITING, {"elo": "bronze", "player_pos": [0, 0, 0],
		"enemies": [[3, 0, 0], [-20, 0, 20], [20, 0, -20]], "enemies_passive": true})
	if m == null:
		return
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	await wait_physics_frames(3)
	var p: Node3D = _hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 999.0)
	var enemies: Array = m.get("_enemies") as Array if "_enemies" in m else []
	var target: Node3D = enemies[0] as Node3D if not enemies.is_empty() else null
	assert_not_null(target, "inimigo para o ataque basico e o E")
	# Ataque basico primeiro (o E empurra o alvo para longe): disparo (hero_shot) + acerto (player_attack).
	if target != null:
		await _check("Kiting", "ataque basico", func() -> void: p.call(&"command_attack", target))
		p.call(&"stop")
	if target != null and is_instance_valid(target) and not bool(target.call(&"is_dead")):
		await _check("Kiting", "E", func() -> void: p.call(&"cast_e", target))
	await _check("Kiting", "Q", func() -> void: p.call(&"cast_q", p.global_position + Vector3(-3, 0, 0)))
	await _check("Kiting", "W", func() -> void: p.call(&"cast_w"))
	await _check("Kiting", "R", func() -> void: p.call(&"cast_r"))
	await _check("Kiting", "Flash", func() -> void: p.call(&"cast_flash", p.global_position + Vector3(0, 0, -2)))
	await _check("Kiting", "Heal", func() -> void: p.call(&"cast_heal"))


func test_habilidades_audiveis_no_reflexo() -> void:
	var m: Node = spawn_mode(REFLEXO, {"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0],
		"max_hits": 999, "augments": "off", "round_seconds": 600.0})
	if m == null:
		return
	await wait_physics_frames(3)
	var p: Node3D = _hero(m)
	if p == null:
		return
	p.call(&"grant_invulnerability", 999.0)
	await _check("Reflexo", "Q", func() -> void: p.call(&"cast_q", p.global_position + Vector3(-3, 0, 0)))
	await _check("Reflexo", "W", func() -> void: p.call(&"cast_w"))
	await _check("Reflexo", "R", func() -> void: p.call(&"cast_r"))
	await _check("Reflexo", "Flash", func() -> void: p.call(&"cast_flash", p.global_position + Vector3(0, 0, -2)))
	await _check("Reflexo", "Heal", func() -> void: p.call(&"cast_heal"))


## Streams que as vozes do Sfx estao tocando agora ("" = nenhuma).
func _voices() -> String:
	var parts: PackedStringArray = []
	for v: Node in Sfx.get_children():
		var s: AudioStream = v.get(&"stream") as AudioStream
		if s != null and bool(v.get(&"playing")):
			parts.append("%s%s" % [s.resource_path.get_file(), " (3D)" if v is Node3D else ""])
	return ", ".join(parts)

