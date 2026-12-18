class_name PartsDepot
extends Site
## Teile-Depot: liefert Ersatzteil-Kisten per Lkw an Werkstätten. Begrenzte Lkw-Flotte.
const CRATE_COST := 35
var trucks := 2
var queue: Array = [] ## [{ws, n}]
var _t := 0.0

func site_name() -> String:
	return "Teile-Depot"

func _build() -> void:
	add_to_group("depots")
	var f := facing()
	Art.mesh_node(self, Props.warehouse(rect.size.x * GridManager.CELL * 0.7, 5.0, Color(0.25, 0.5, 0.85)), Vector3(sin(f), 0, cos(f)) * -2.6, f)
	var pad := Kit.new(); pad.box(Vector3(0, 0.02, 0), Vector3(rect.size.x * 4 - 0.6, 0.06, rect.size.y * 4 - 0.6), Art.PAL.concrete)
	Art.mesh_node(self, pad.commit())
	var side := Vector3(cos(f), 0, -sin(f))
	for i in 3:
		var c := Art.kmodel("city-kit-industrial/shipping-container-" + "abc"[i], 4.0, f + PI * 0.5)
		c.position = side * (rect.size.x * 1.6) + Vector3(sin(f), 0, cos(f)) * (i * 2.2 - 2.0); add_child(c)
	add_to_group("selectable")

func request(ws: Node3D, n: int) -> bool:
	if not PathManager.connected(entrance_cell(), ws.entrance_cell()): return false
	queue.append({"ws": ws, "n": n}); status_changed.emit()
	return true

func _process(dt: float) -> void:
	_t += dt * GameClock.speed
	if _t < 1.0: return
	_t = 0.0
	set_icon("ALLE LKW UNTERWEGS" if not queue.is_empty() and trucks == 0 else "", Color(1, 0.8, 0.4))
	if queue.is_empty() or trucks <= 0: return
	var o: Dictionary = queue[0]
	if not is_instance_valid(o.ws): queue.pop_front(); return
	var a := RoadAgent.spawn(get_parent(), entrance_cell(), o.ws.entrance_cell(), Art.kmodel("car-kit/delivery", 3.8, PI), o, 9.0)
	if a == null: return
	queue.pop_front(); trucks -= 1
	a.arrived.connect(_delivered)

func _delivered(a: RoadAgent) -> void:
	var ws: Node3D = a.payload.ws
	var n: int = a.payload.n
	var src := a.path[a.path.size() - 1]
	if is_instance_valid(ws):
		if EconomyManager.pay(n * CRATE_COST): ws.receive(n)
		else: ws.ordered = maxi(0, ws.ordered - n)
	var back := RoadAgent.spawn(get_parent(), src, entrance_cell(), Art.kmodel("car-kit/delivery", 3.8, PI), {}, 9.0)
	if back == null: trucks += 1; return
	back.arrived.connect(func(_b): trucks += 1)
