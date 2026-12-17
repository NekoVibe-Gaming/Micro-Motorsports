extends Node
## 0.9.1: GodotSteam-Anbindung hinter Feature-Flag. Läuft ohne Plugin und ohne App-ID (dann nur lokale Buchführung).
## Aktiv nur, wenn ProjectSettings "steam/enabled" = true, "steam/app_id" > 0 und die GodotSteam-GDExtension (Singleton "Steam") geladen ist.
## Hooks: Achievements (Tier, Regionen, erstes Rennen, Saison), Cloud-Save (Upload nach jedem Speichern, Download falls lokal fehlt).
const ACHIEVEMENTS := ["TIER_2", "TIER_3", "TIER_4", "TIER_5", "FIRST_RACE", "FIRST_SEASON",
	"REGION_hills", "REGION_coast", "REGION_mountain", "REGION_steppe", "REGION_metro"]
const CLOUD_FILE := "save.json"
var active := false
var unlocked := {} # auch ohne Steam geführt (Tests, spätere Synchronisation)
var _s: Object = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var app_id: int = ProjectSettings.get_setting("steam/app_id", 0)
	if ProjectSettings.get_setting("steam/enabled", false) and app_id > 0 and Engine.has_singleton("Steam"):
		_s = Engine.get_singleton("Steam")
		OS.set_environment("SteamAppId", str(app_id)); OS.set_environment("SteamGameId", str(app_id))
		var r = _s.call("steamInitEx", true, app_id) if _s.has_method("steamInitEx") else _s.call("steamInit")
		active = (r is Dictionary and int(r.get("status", 1)) == 0) or r == true
		if not active: push_warning("Steam init fehlgeschlagen: %s" % [r])
	Progress.changed.connect(func():
		for t in range(2, Progress.tier + 1): unlock("TIER_%d" % t))
	Progress.region_unlocked.connect(func(id): unlock("REGION_%s" % id))
	EventManager.race_finished.connect(func(_r): unlock("FIRST_RACE"))
	EventManager.week_finished.connect(func(_w):
		if EventManager.season > 1: unlock("FIRST_SEASON"))
	SaveSystem.saved.connect(cloud_push)
	cloud_pull()

func _process(_dt: float) -> void:
	if active: _s.call("run_callbacks")

func unlock(id: String) -> void:
	if unlocked.has(id): return
	unlocked[id] = true
	if active:
		_s.call("setAchievement", id); _s.call("storeStats")

func cloud_push() -> void:
	if not active or not _s.call("isCloudEnabledForApp"): return
	var b := FileAccess.get_file_as_bytes(SaveSystem.PATH)
	if b.size() > 0: _s.call("fileWrite", CLOUD_FILE, b, b.size())

## Lädt den Cloud-Spielstand nur, wenn lokal keiner existiert (kein Überschreiben).
func cloud_pull() -> void:
	if not active or FileAccess.file_exists(SaveSystem.PATH) or not _s.call("fileExists", CLOUD_FILE): return
	var r = _s.call("fileRead", CLOUD_FILE, _s.call("getFileSize", CLOUD_FILE))
	var b: PackedByteArray = r.get("buf", PackedByteArray()) if r is Dictionary else PackedByteArray()
	if b.size() == 0: return
	var f := FileAccess.open(SaveSystem.PATH, FileAccess.WRITE)
	if f: f.store_buffer(b); f.close()
