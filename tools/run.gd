extends SceneTree
## Startet ein Werkzeug-/Test-Node-Skript nach dem Laden der Autoloads: godot -s tools/run.gd -- <name> [args]
## Sucht res://tools/<name>.gd, dann res://tests/<name>.gd.
func _initialize() -> void:
	var n: String = OS.get_cmdline_user_args()[0]
	var p := "res://tools/%s.gd" % n
	if not ResourceLoader.exists(p): p = "res://tests/%s.gd" % n
	var s = load(p)
	if s == null or not s.can_instantiate(): push_error("Skript fehlerhaft: " + p); quit(2); return
	root.add_child.call_deferred(s.new())
	if n.ends_with("_test") or n == "move_audit": create_timer(900.0, true, false, true).timeout.connect(func(): print("TIMEOUT"); quit(3))
