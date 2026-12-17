extends PanelContainer
## Einstiegs-Tutorial: Schritte mit Bedingung, prüft 4×/s. Startet bei neuem Spiel, solange Settings.tutorial_done false ist.
## Überspringen oder Abschluss setzt tutorial_done. Neustart über Einstellungen.
var hud: Node
var step := 0
var label := Label.new()
var _t := 0.0
var _delivered := false
var steps: Array = []

func _ready() -> void:
	var v := VBoxContainer.new(); add_child(v)
	var h := Label.new(); h.text = "Tutorial"; h.add_theme_font_size_override("font_size", 22); v.add_child(h)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; label.custom_minimum_size.x = 380; v.add_child(label)
	var skip := Button.new(); skip.text = "Überspringen"; skip.focus_mode = Control.FOCUS_NONE; skip.pressed.connect(finish); v.add_child(skip)
	OrderManager.delivered.connect(func(_o): _delivered = true)
	var roads := func(k: int): return get_tree().get_nodes_in_group("road").size() >= k
	steps = [
		["Willkommen! Du lieferst Teile zur Werkstatt und Rennwagen zur Strecke. Ziehe mit [R] eine Straße von „Teile Nord“ zur Werkstatt (Linksklick halten).", roads.bind(1)],
		["Gut. Verbinde jetzt auch „Teile Süd“ mit der Werkstatt.", roads.bind(2)],
		["Die Werkstatt baut Rennwagen. Verbinde sie mit der Kartbahn, damit Aufträge (rechts) erfüllt werden.", roads.bind(3)],
		["Zeit: Leertaste pausiert, [1] [2] [3] ändern das Tempo. Stell auf 2× oder 3×.", func(): return GameClock.speed >= 2.0],
		["Warte auf die erste Lieferung. Pünktlich liefern bringt Geld und Ruf.", func(): return _delivered],
		["Staus kosten Zeit. [H] zeigt die Verkehrs-Heatmap.", func(): return hud.heatmap.visible],
		["Mit [I] und Klick auf ein Gebäude siehst du Lager und Bedarf.", func(): return hud.selected != null and is_instance_valid(hud.selected)],
		["[L] öffnet Lizenzen: Mit Geld und Ruf schaltest du Tiers, Gebäude und Regionen frei. Viel Erfolg!", func(): return hud.license.visible]]
	_show()

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.25: return
	_t = 0.0
	if steps[step][1].call():
		step += 1
		Audio.play("deliver", 1.5)
		if step >= steps.size(): finish(); return
		_show()

func _show() -> void:
	label.text = "%d/%d · %s" % [step + 1, steps.size(), tr(steps[step][0])]

func finish() -> void:
	Settings.set_value("tutorial_done", true)
	queue_free()
