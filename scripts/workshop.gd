class_name Workshop
extends Site
## Werkstatt: ein Kart (CarSetup), Ersatzteil-Kisten. Wartet verschlissene Teile, schickt das Kart per Teamtransporter
## zur Strecke, bestellt Nachschub beim Depot.
signal car_state_changed(state: String)
const SERVICE_TIME := 4.0 ## je Slot
const MAX_STOCK := 6
var car: CarSetup
var stock := 2
var state := "home" ## home, service, to_track, at_track, racing, to_home
var track: Node3D ## Ziel-RaceTrack
var ordered := 0
var _svc := 0.0
var _svc_slots: Array = []
var _bar: Sprite3D
var _parked: CustomizableCar
var _crates: Node3D
var _idle := 0.0

func site_name() -> String:
	return "Werkstatt"

func _build() -> void:
	add_to_group("workshops")
	var f := Vector3(sin(facing()), 0, cos(facing()))
	var pad := Kit.new(); pad.box(Vector3(0, 0.02, 0), Vector3(rect.size.x * 4 - 0.4, 0.06, rect.size.y * 4 - 0.4), Art.PAL.concrete)
	Art.mesh_node(self, pad.commit())
	var long := maxf(rect.size.x, rect.size.y) * GridManager.CELL
	Art.mesh_node(self, Props.garage(long * 0.62, 4.6, Color(0.86, 0.27, 0.22)), -f * 1.2, facing())
	for i in 3:
		Art.mesh_node(self, Props.tires(2 + i % 2), -f * 1.0 + f.cross(Vector3.UP) * (long * 0.38 + (i % 2) * 0.8) + f * (i * 0.8 - 1.0))
	_parked = CustomizableCar.new(); _parked.scale = Vector3.ONE * CustomizableCar.view_scale(car.car_class)
	_parked.position = f * (rect.size.y * 2.0 - 1.4) + f.cross(Vector3.UP) * 2.6
	_parked.rotation.y = facing() + PI * 0.5
	add_child(_parked); _parked.setup = car
	_crates = Node3D.new(); _crates.position = -f.cross(Vector3.UP) * 3.2 + f * (rect.size.y * 2.0 - 1.5); add_child(_crates)
	_bar = WorldFx.bar(self, Vector3(0, 7.2, 0))
	_update_crates()
	add_to_group("selectable")

func _update_crates() -> void:
	for c in _crates.get_children(): c.queue_free()
	for i in stock:
		var b := Art.kmodel("car-kit/box", 0.9); b.position = Vector3((i % 3) * 1.0 - 1.0, (i / 3) * 0.9, 0); _crates.add_child(b)

func receive(n: int) -> void:
	ordered = maxi(0, ordered - n)
	stock = mini(MAX_STOCK, stock + n); _update_crates()
	WorldFx.popup(get_parent(), global_position + Vector3(0, 6, 0), "+%d Teile" % n, Color(1.0, 0.75, 0.3))
	status_changed.emit()

func _set_state(s: String) -> void:
	state = s; car_state_changed.emit(s); status_changed.emit()
	_parked.visible = s in ["home", "service"]

func _process(dt: float) -> void:
	dt *= GameClock.speed
	if dt == 0.0: return
	_order_if_needed()
	match state:
		"home":
			# Verschlissen + Kisten da → warten; nur defekt blockiert (sonst fährt es mit Leistungsverlust)
			var worn := car.worn_slots(0.35)
			if not worn.is_empty() and stock > 0: _start_service(worn)
			elif car.worn_slots(0.95).size() > 0: set_icon("TEILE FEHLEN", Color(1, 0.55, 0.3))
			else: _try_dispatch(dt)
		"service":
			_svc += dt
			var total := SERVICE_TIME * _svc_slots.size()
			WorldFx.set_bar(_bar, _svc / total)
			if _svc >= total:
				for s in _svc_slots: car.repair(s)
				WorldFx.set_bar(_bar, 1.0); set_icon("")
				_set_state("home")

func _order_if_needed() -> void:
	if stock + ordered >= 3: return
	var d := _nearest_depot()
	if d == null: return
	var n := MAX_STOCK - stock - ordered
	if d.request(self, n): ordered += n

func _nearest_depot() -> Node3D:
	var best: Node3D = null; var bl := INF
	for s in get_tree().get_nodes_in_group("depots"):
		var p := PathManager.find_path(s.entrance_cell(), entrance_cell())
		if not p.is_empty() and p.size() < bl: bl = p.size(); best = s
	return best

func _start_service(worn: Array) -> void:
	var n := mini(worn.size(), stock)
	_svc_slots = worn.slice(0, n); stock -= n; _svc = 0.0; _update_crates()
	set_icon("WARTUNG", Color(0.6, 0.9, 1.0)); _set_state("service")

## Strecke wählen: verbunden, freigeschaltet, beste Prämie. Abfahrt nur, wenn Ankunft vor dem Start realistisch ist.
func _try_dispatch(dt: float) -> void:
	_idle += dt
	if _idle < 1.0: return
	_idle = 0.0
	var best: Node3D = null; var bp := -1
	for t in get_tree().get_nodes_in_group("tracks"):
		if not t.allows(self): continue
		var p := PathManager.find_path(entrance_cell(), t.entrance_cell())
		if p.is_empty(): continue
		var eta: float = p.size() * GridManager.CELL / 7.0 + 2.0
		if t.time_to_start() < eta: continue
		if t.prize_for(car.car_class) > bp: bp = t.prize_for(car.car_class); best = t
	if best == null:
		var any := get_tree().get_nodes_in_group("tracks").any(func(t): return PathManager.connected(entrance_cell(), t.entrance_cell()))
		set_icon("" if any else "KEINE STRECKE VERBUNDEN", Color(1, 0.8, 0.4))
		return
	set_icon("")
	track = best
	var a := RoadAgent.spawn(get_parent(), entrance_cell(), best.entrance_cell(), transporter(car), {"ws": self}, 8.0)
	if a == null: return
	a.add_to_group("selectable_car"); a.set_meta("car", car)
	a.arrived.connect(func(_a): best.arrive(self))
	_set_state("to_track")

static func transporter(c: CarSetup) -> Node3D:
	var root := Node3D.new()
	var big := c.car_class != "kart"
	root.add_child(Art.kmodel("car-kit/truck-flat", 3.2 if big else 3.0, PI))
	var k := CustomizableCar.new(); k.setup = c; k.scale = Vector3.ONE * (0.40 if big else 0.71); k.position = Vector3(0, 0.69 if big else 0.65, 0.57 if big else 0.55); root.add_child(k)
	return root

func at_track() -> void:
	_set_state("at_track")

func racing() -> void:
	_set_state("racing")

## Nach dem Rennen zurück zur Werkstatt (Service).
func return_home() -> void:
	if track == null or not is_instance_valid(track): _set_state("home"); return
	var a := RoadAgent.spawn(get_parent(), track.entrance_cell(), entrance_cell(), transporter(car), {"ws": self}, 8.0)
	if a == null: _set_state("home"); return
	a.add_to_group("selectable_car"); a.set_meta("car", car)
	a.arrived.connect(func(_a): _set_state("home"))
	_set_state("to_home")

## Klassen-Umbau (Rallye/GT): Werte/Modell ändern sich sofort, Verschleiß zurückgesetzt.
func upgrade_class(cls: String) -> bool:
	var c: Dictionary = CarSetup.CLASSES[cls]
	if EconomyManager.fame < c.fame or not state in ["home", "service"]: return false
	if not EconomyManager.pay(c.cost): return false
	car.car_name = car.car_name.replace("Kart", c.name).replace("Rallye", c.name)
	car.set_class(cls); _parked.scale = Vector3.ONE * CustomizableCar.view_scale(cls)
	EconomyManager.notify.emit("%s ist jetzt ein %s-Wagen" % [car.car_name, c.name], "record")
	return true

func status_text() -> String:
	return {"home": "In der Werkstatt", "service": "Wartung läuft", "to_track": "Unterwegs zur Strecke", "at_track": "Wartet im Fahrerlager",
		"racing": "Im Rennen", "to_home": "Rückfahrt"}.get(state, state)
