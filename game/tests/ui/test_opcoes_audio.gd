extends "res://tests/_support/musica.gd"
## D-080: volume da musica e dos efeitos com controle nas Opcoes, mais um mudo. Salvos num
## ConfigFile (AudioSettings, mesmo molde de GraphicsSettings) e aplicados nos barramentos
## Music, SFX e Master. Contrato: tests/CONTRATO_musica.md (secoes 4 e 7).
## Isolamento: o caminho padrao vai para um arquivo deste processo (nunca o user://audio.cfg real).

const OPCOES: String = "res://src/ui/opcoes.tscn"
const SILENT_DB: float = -60.0

var _iso_audio_file: String = "user://test_audio_iso_%d.cfg" % OS.get_process_id()


func before_each() -> void:
	super.before_each()
	_remove(_iso_audio_file)
	if ResourceLoader.exists(AUDIO_SETTINGS):
		(load(AUDIO_SETTINGS) as GDScript).call(&"set_default_path", _iso_audio_file)


func after_each() -> void:
	super.after_each()
	_remove(_iso_audio_file)
	if ResourceLoader.exists(AUDIO_SETTINGS):
		(load(AUDIO_SETTINGS) as GDScript).call(&"set_default_path", _iso_audio_file)
	# Barramentos de volta ao neutro (outros testes nao herdam volume/mudo).
	for bus: String in [BUS_MASTER, BUS_MUSIC, BUS_SFX]:
		var idx: int = AudioServer.get_bus_index(bus)
		if idx >= 0:
			AudioServer.set_bus_mute(idx, false)
			AudioServer.set_bus_volume_db(idx, 0.0)


static func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _script() -> GDScript:
	return need_script(AUDIO_SETTINGS)


func _const(s: GDScript, name: String) -> String:
	var cm: Dictionary = s.get_script_constant_map()
	if not cm.has(name):
		fail_test("contrato: AudioSettings precisa de const %s" % name)
		return ""
	return str(cm[name])


func _settings(path: String = "") -> Object:
	var s: GDScript = _script()
	if s == null:
		return null
	var o: Object = s.new(path)
	for meth: String in ["get_volume", "set_volume", "is_muted", "set_muted", "save", "reload", "apply", "get_path"]:
		if not need_method(o, meth):
			return null
	return o


func _bus_db(bus: String) -> float:
	var idx: int = AudioServer.get_bus_index(bus)
	if idx < 0:
		fail_test("contrato: falta o barramento %s" % bus)
		return NAN
	return AudioServer.get_bus_volume_db(idx)


func _bus_muted(bus: String) -> bool:
	var idx: int = AudioServer.get_bus_index(bus)
	if idx < 0:
		fail_test("contrato: falta o barramento %s" % bus)
		return false
	return AudioServer.is_bus_mute(idx)


# --- AudioSettings ----------------------------------------------------------------

func test_padroes() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	assert_eq(_const(s, "DEFAULT_PATH"), "user://audio.cfg")
	var music: String = _const(s, "MUSIC")
	var sfx: String = _const(s, "SFX")
	var o: Object = _settings()
	if o == null:
		return
	assert_eq(str(o.call(&"get_path")), _iso_audio_file, "set_default_path vale para new()")
	for key: String in [music, sfx]:
		var v: float = float(o.call(&"get_volume", key))
		assert_gt(v, 0.0, "volume padrao de %s audivel" % key)
		assert_lte(v, 1.0)
	assert_false(bool(o.call(&"is_muted")), "padrao sem mudo")


func test_volume_limitado_e_chave_desconhecida() -> void:
	var s: GDScript = _script()
	var o: Object = _settings()
	if s == null or o == null:
		return
	var music: String = _const(s, "MUSIC")
	o.call(&"set_volume", music, 1.7)
	assert_almost_eq(float(o.call(&"get_volume", music)), 1.0, 1e-6, "limitado a 1")
	o.call(&"set_volume", music, -0.5)
	assert_almost_eq(float(o.call(&"get_volume", music)), 0.0, 1e-6, "limitado a 0")
	assert_false(bool(o.call(&"set_volume", "nao_existe", 0.5)), "chave desconhecida = false")


func test_salva_e_le_de_novo() -> void:
	var s: GDScript = _script()
	var o: Object = _settings()
	if s == null or o == null:
		return
	var music: String = _const(s, "MUSIC")
	var sfx: String = _const(s, "SFX")
	o.call(&"set_volume", music, 0.3)
	o.call(&"set_volume", sfx, 0.8)
	o.call(&"set_muted", true)
	assert_true(bool(o.call(&"save")), "save() grava")
	var again: Object = _settings()
	if again == null:
		return
	assert_almost_eq(float(again.call(&"get_volume", music)), 0.3, 1e-4, "volume da musica salvo")
	assert_almost_eq(float(again.call(&"get_volume", sfx)), 0.8, 1e-4, "volume dos efeitos salvo")
	assert_true(bool(again.call(&"is_muted")), "mudo salvo")


func test_arquivo_corrompido_vira_padrao() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	var f: FileAccess = FileAccess.open(_iso_audio_file, FileAccess.WRITE)
	f.store_string("isso nao e um ConfigFile {{{\n")
	f.close()
	var o: Object = _settings()
	if o == null:
		return
	assert_gt(float(o.call(&"get_volume", _const(s, "MUSIC"))), 0.0, "corrompido = padroes")
	assert_false(bool(o.call(&"is_muted")))


func test_apply_ajusta_os_barramentos() -> void:
	var s: GDScript = _script()
	var o: Object = _settings()
	if s == null or o == null:
		return
	var music: String = _const(s, "MUSIC")
	var sfx: String = _const(s, "SFX")
	o.call(&"set_volume", music, 0.5)
	o.call(&"set_volume", sfx, 0.25)
	o.call(&"set_muted", false)
	o.call(&"apply")
	assert_almost_eq(_bus_db(BUS_MUSIC), linear_to_db(0.5), 0.01, "barramento Music = linear_to_db(volume)")
	assert_almost_eq(_bus_db(BUS_SFX), linear_to_db(0.25), 0.01, "barramento SFX = linear_to_db(volume)")
	assert_false(_bus_muted(BUS_MASTER))
	o.call(&"set_muted", true)
	o.call(&"apply")
	assert_true(_bus_muted(BUS_MASTER), "mudo liga o mute do Master")
	o.call(&"set_muted", false)
	o.call(&"apply")
	assert_false(_bus_muted(BUS_MASTER), "tirar o mudo desfaz")
	o.call(&"set_volume", music, 0.0)
	o.call(&"apply")
	assert_true(_bus_muted(BUS_MUSIC) or _bus_db(BUS_MUSIC) <= SILENT_DB, "volume 0 = musica calada")


# --- tela de Opcoes -----------------------------------------------------------------

func _opcoes() -> Control:
	var packed: PackedScene = need_scene(OPCOES)
	if packed == null:
		return null
	var c: Control = packed.instantiate() as Control
	c.set(&"auto_navigate", false)
	add_child_autofree(c)
	if not need_method(c, "get_volume_slider") or not need_method(c, "get_mute_toggle"):
		return null
	return c


func test_opcoes_tem_sliders_com_o_valor_salvo() -> void:
	var s: GDScript = _script()
	var o: Object = _settings()
	if s == null or o == null:
		return
	var music: String = _const(s, "MUSIC")
	var sfx: String = _const(s, "SFX")
	o.call(&"set_volume", music, 0.4)
	o.call(&"set_volume", sfx, 0.9)
	o.call(&"save")
	s.call(&"set_default_path", _iso_audio_file)  # shared() le o arquivo de novo
	var c: Control = _opcoes()
	if c == null:
		return
	await wait_process_frames(1)
	for pair: Array in [[music, 0.4], [sfx, 0.9]]:
		var r: Range = c.call(&"get_volume_slider", pair[0]) as Range
		assert_not_null(r, "get_volume_slider(%s) devolve um Range" % pair[0])
		if r == null:
			continue
		assert_true(r.is_visible_in_tree(), "slider de %s visivel" % pair[0])
		var frac: float = (r.value - r.min_value) / (r.max_value - r.min_value)
		assert_almost_eq(frac, float(pair[1]), 0.02, "slider de %s comeca no valor salvo" % pair[0])
	var b: BaseButton = c.call(&"get_mute_toggle") as BaseButton
	assert_not_null(b, "get_mute_toggle() devolve um botao")
	if b != null:
		assert_true(b.toggle_mode, "o mudo e um botao de liga/desliga")
		assert_false(b.button_pressed, "comeca sem mudo")


func test_mover_slider_aplica_e_salva() -> void:
	var s: GDScript = _script()
	if s == null:
		return
	var music: String = _const(s, "MUSIC")
	var sfx: String = _const(s, "SFX")
	var c: Control = _opcoes()
	if c == null:
		return
	await wait_process_frames(1)
	for pair: Array in [[music, 0.25, BUS_MUSIC], [sfx, 0.6, BUS_SFX]]:
		var r: Range = c.call(&"get_volume_slider", pair[0]) as Range
		if r == null:
			fail_test("sem slider de %s" % pair[0])
			continue
		r.value = r.min_value + (r.max_value - r.min_value) * float(pair[1])
		await wait_process_frames(1)
		var shared: Object = s.call(&"shared") as Object
		assert_almost_eq(float(shared.call(&"get_volume", pair[0])), float(pair[1]), 0.02,
			"mover o slider muda AudioSettings.shared() (%s)" % pair[0])
		assert_almost_eq(_bus_db(str(pair[2])), linear_to_db(float(pair[1])), 0.2,
			"e aplica no barramento %s na hora" % pair[2])
		var disk: Object = _settings()
		if disk != null:
			assert_almost_eq(float(disk.call(&"get_volume", pair[0])), float(pair[1]), 0.02,
				"e salva no arquivo (%s)" % pair[0])


func test_mudo_aplica_e_salva() -> void:
	var c: Control = _opcoes()
	if c == null:
		return
	await wait_process_frames(1)
	var b: BaseButton = c.call(&"get_mute_toggle") as BaseButton
	if b == null:
		fail_test("sem botao de mudo")
		return
	b.button_pressed = true
	await wait_process_frames(1)
	assert_true(_bus_muted(BUS_MASTER), "mudo cala o Master na hora")
	var disk: Object = _settings()
	if disk != null:
		assert_true(bool(disk.call(&"is_muted")), "mudo salvo")
	b.button_pressed = false
	await wait_process_frames(1)
	assert_false(_bus_muted(BUS_MASTER), "tirar o mudo volta o som")
