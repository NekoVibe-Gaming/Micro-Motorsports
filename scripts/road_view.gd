class_name RoadView
extends Node3D
## Straßen-Mesh aus dem Raster: Gehweg + Asphalt, Bögen bei Kurven, Mittelstriche. Neubau gebündelt pro Frame.
const W := 2.9 ## Asphaltbreite
const WALK := 3.9
var _mi: MeshInstance3D
var _dirty := true

func _ready() -> void:
	_mi = MeshInstance3D.new(); _mi.material_override = Art.vmat(); add_child(_mi)
	GridManager.road_changed.connect(func(_c, _a): _dirty = true)

func _process(_dt: float) -> void:
	if _dirty: _dirty = false; rebuild()

func rebuild() -> void:
	var k := Kit.new()
	for c in GridManager.roads: _cell(k, c, WALK, 0.03, Art.PAL.walk)
	for c in GridManager.roads: _cell(k, c, W, 0.06, Art.PAL.asphalt)
	for c in GridManager.roads: _marks(k, c)
	_mi.mesh = k.commit()

func _dirv(i: int) -> Vector3:
	var d: Vector2i = GridManager.DIRS[i]
	return Vector3(d.x, 0, d.y)

func _is_bend(m: int) -> bool:
	return m in [3, 6, 12, 9]

## Bogen von Kantenmitte a nach Kantenmitte b um die gemeinsame Zellecke.
func _arc(c: Vector3, m: int) -> PackedVector3Array:
	var arms: Array[int] = []
	for i in 4: if m & (1 << i): arms.append(i)
	var da := _dirv(arms[0]); var db := _dirv(arms[1])
	var h := GridManager.CELL * 0.5
	var corner := c + (da + db) * h
	var p := PackedVector3Array()
	for s in 9:
		var t := s / 8.0 * PI * 0.5
		p.append(corner - da * h * sin(t) - db * h * cos(t))
	return p

func _cell(k: Kit, c: Vector2i, w: float, y: float, col: Color) -> void:
	var p := GridManager.to_world(c)
	var m := GridManager.mask(c)
	var h := GridManager.CELL * 0.5
	if _is_bend(m):
		var a := _arc(p, m)
		k.ribbon(a, -w * 0.5, w * 0.5, y, col)
		return
	k.box(p + Vector3(0, y - 0.03, 0), Vector3(w, 0.06, w), col)
	for i in 4:
		if m & (1 << i):
			var d := _dirv(i)
			var mid := p + d * (h + w * 0.5) * 0.5
			var sz := Vector3(w, 0.06, h - w * 0.5 + 0.001) if d.x == 0 else Vector3(h - w * 0.5 + 0.001, 0.06, w)
			k.box(mid + Vector3(0, y - 0.03, 0), sz, col)

func _marks(k: Kit, c: Vector2i) -> void:
	var p := GridManager.to_world(c)
	var m := GridManager.mask(c)
	var line: Color = Art.PAL.line
	if _is_bend(m):
		var a := _arc(p, m)
		for i in [1, 4, 7]:
			var d := (a[i + 1] - a[i - 1]).normalized()
			k.box(a[i] + Vector3(0, 0.07, 0), Vector3(0.12, 0.02, 0.7), line, atan2(d.x, d.z))
		return
	var arms := (m & 1) + (m >> 1 & 1) + (m >> 2 & 1) + (m >> 3 & 1)
	if m == 5 or m == 10:
		var vert := m == 5
		for o in [-1.0, 1.0]:
			k.box(p + (Vector3(0, 0, o) if vert else Vector3(o, 0, 0)) + Vector3(0, 0.07, 0), Vector3(0.12, 0.02, 0.9) if vert else Vector3(0.9, 0.02, 0.12), line)
	elif arms >= 3:
		# Zebrastreifen an jedem Arm
		for i in 4:
			if not m & (1 << i): continue
			var d := _dirv(i); var r := d.cross(Vector3.UP)
			for j in 5:
				var q := p + d * 1.75 + r * (j - 2) * 0.55
				k.box(q + Vector3(0, 0.07, 0), Vector3(0.4, 0.02, 0.3) if d.x != 0 else Vector3(0.3, 0.02, 0.4), line)
