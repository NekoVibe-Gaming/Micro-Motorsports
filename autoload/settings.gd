extends Node
## Einstellungen (user://settings.cfg): Lautstärken (Master/Musik/Effekte), Vollbild, VSync, Schatten, Tutorial-Status.
signal changed
const PATH := "user://settings.cfg"
const BUSES := ["Master", "Music", "SFX"]
var vol := {"Master": 0.8, "Music": 0.6, "SFX": 0.8}
var fullscreen := false
var vsync := true
var shadows := true
var daynight := true
var lang := "" # "" = Systemsprache, sonst "de"/"en"
var tutorial_done := false

func _ready() -> void:
	TranslationServer.add_translation(Loc.build())
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for b in BUSES: vol[b] = c.get_value("audio", b, vol[b])
		fullscreen = c.get_value("video", "fullscreen", fullscreen)
		vsync = c.get_value("video", "vsync", vsync)
		shadows = c.get_value("video", "shadows", shadows)
		daynight = c.get_value("video", "daynight", daynight)
		lang = c.get_value("game", "lang", lang)
		tutorial_done = c.get_value("game", "tutorial_done", tutorial_done)
	apply()

func set_value(key: String, v) -> void:
	if vol.has(key): vol[key] = v
	else: set(key, v)
	apply(); save()

func apply() -> void:
	for b in BUSES:
		var i := AudioServer.get_bus_index(b)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(vol[b], 0.0001)))
		AudioServer.set_bus_mute(i, vol[b] <= 0.001)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	TranslationServer.set_locale(lang if lang != "" else ("de" if OS.get_locale_language() == "de" or DisplayServer.get_name() == "headless" else "en")) # headless (Tests): Quelltexte
	var sc := get_tree().current_scene
	var sun := sc.get_node_or_null("Sun") as DirectionalLight3D if sc else null
	if sun: sun.shadow_enabled = shadows
	changed.emit()

func save() -> void:
	var c := ConfigFile.new()
	for b in BUSES: c.set_value("audio", b, vol[b])
	c.set_value("video", "fullscreen", fullscreen); c.set_value("video", "vsync", vsync); c.set_value("video", "shadows", shadows); c.set_value("video", "daynight", daynight)
	c.set_value("game", "lang", lang)
	c.set_value("game", "tutorial_done", tutorial_done)
	c.save(PATH)
