extends Node
## 0.11 Straßennetz: freie Knoten + kubische Bézier-Kanten (gerade Straßen in jedem Winkel, Kurven).
## Kreuzungen entstehen automatisch beim Überkreuzen bzw. beim Anschluss an bestehende Straßen (Kante wird geteilt).
## Rechtsverkehr, 2 Spuren je Straße. Wegfindung (Dijkstra) mit Staukosten.
signal changed
const LANE_OFF := 1.75 # Spurmitte von Straßenmitte
const HALF_W := 3.6 # halbe Fahrbahnbreite
const WALK := 1.7 # Gehwegbreite
const SAMPLE := 2.0 # Abtastabstand (m)
const JUNC := 8.5 # Kreuzungsradius (Straßen enden hier, Kreuzungsfläche füllt)
const BEND := 3.0 # Rückschnitt an Knoten mit 2 Straßen
const MIN_LEN := 8.0
const MIN_ANGLE := 28.0 # Grad zwischen Straßen am selben Knoten
const MIN_RADIUS := 9.0
const SNAP := 7.0 # Fangradius Knoten
const COST_M := 4 # € je Meter

var nodes := {} # id -> {p: Vector3, e: Array, anchor: String}
var edges := {} # id -> {a, b, c1, c2, pts, len, load}
var blockers: Array = [] # [{c: Vector2, h: Vector2, r: float (rot), id: String}]
var _nid := 1
var _eid := 1
var _lane_cache := {}
var free_build := false # Weltgenerierung: kostenlos, ohne Geldprüfung

func reset() -> void:
	nodes.clear(); edges.clear(); blockers.clear(); _nid = 1; _eid = 1; _lane_cache.clear()

# --- Geometrie -------------------------------------------------------------
static func bez(a: Vector3, c1: Vector3, c2: Vector3, b: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return a * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + b * t * t * t

static func sample(a: Vector3, c1: Vector3, c2: Vector3, b: Vector3) -> PackedVector3Array:
	var approx := (a.distance_to(c1) + c1.distance_to(c2) + c2.distance_to(b) + a.distance_to(b)) / 2.0
	var n := maxi(2, ceili(approx / SAMPLE))
	var out := PackedVector3Array()
	for i in n + 1: out.append(bez(a, c1, c2, b, float(i) / n))
	return out

static func _bb(pts: PackedVector3Array) -> Rect2:
	var r := Rect2(pts[0].x, pts[0].z, 0, 0)
	for p in pts: r = r.expand(Vector2(p.x, p.z))
	return r

static func plen(p: PackedVector3Array) -> float:
	var l := 0.0
	for i in p.size() - 1: l += p[i].distance_to(p[i + 1])
	return l

## Gerade a→b als Bézier.
static func straight(a: Vector3, b: Vector3) -> Array:
	return [a + (b - a) / 3.0, a + (b - a) * 2.0 / 3.0]

## Kurve über Kontrollpunkt q (quadratisch → kubisch).
static func curve(a: Vector3, q: Vector3, b: Vector3) -> Array:
	return [a + (q - a) * 2.0 / 3.0, b + (q - b) * 2.0 / 3.0]

## Teilt Bézier bei t: [[a,c1,c2,m], [m,c1,c2,b]].
static func split_bez(a: Vector3, c1: Vector3, c2: Vector3, b: Vector3, t: float) -> Array:
	var p01 := a.lerp(c1, t); var p12 := c1.lerp(c2, t); var p23 := c2.lerp(b, t)
	var p012 := p01.lerp(p12, t); var p123 := p12.lerp(p23, t)
	var m := p012.lerp(p123, t)
	return [[a, p01, p012, m], [m, p123, p23, b]]

static func _seg_x(p1: Vector3, p2: Vector3, q1: Vector3, q2: Vector3) -> Vector2:
	## Schnitt zweier XZ-Strecken: Rückgabe (s, t) in [0,1] oder (-1,-1).
	var r := Vector2(p2.x - p1.x, p2.z - p1.z); var s := Vector2(q2.x - q1.x, q2.z - q1.z)
	var d := r.cross(s)
	if absf(d) < 1e-6: return Vector2(-1, -1)
	var qp := Vector2(q1.x - p1.x, q1.z - p1.z)
	var t := qp.cross(s) / d; var u := qp.cross(r) / d
	if t < 0 or t > 1 or u < 0 or u > 1: return Vector2(-1, -1)
	return Vector2(t, u)

# --- Netz ------------------------------------------------------------------
func add_node(p: Vector3, anchor := "") -> int:
	var id := _nid; _nid += 1
	nodes[id] = {"p": Vector3(p.x, 0, p.z), "e": [], "anchor": anchor}
	return id

func degree(n: int) -> int:
	return nodes[n].e.size() if nodes.has(n) else 0

func _new_edge(a: int, b: int, c1: Vector3, c2: Vector3, id := -1) -> int:
	if id < 0: id = _eid; _eid += 1
	else: _eid = maxi(_eid, id + 1)
	var pa: Vector3 = nodes[a].p; var pb: Vector3 = nodes[b].p
	var pts := sample(pa, c1, c2, pb)
	edges[id] = {"a": a, "b": b, "c1": c1, "c2": c2, "pts": pts, "len": plen(pts), "load": 0, "bb": _bb(pts)}
	nodes[a].e.append(id); nodes[b].e.append(id)
	_lane_cache.clear()
	return id

func _drop_edge(e: int) -> void:
	var d: Dictionary = edges[e]
	nodes[d.a].e.erase(e); nodes[d.b].e.erase(e)
	edges.erase(e)
	_lane_cache.clear()

## Knoten in der Nähe (ohne ignore).
func find_node(p: Vector3, r := SNAP, ignore := -1) -> int:
	var best := -1; var bd := r
	for id in nodes:
		if id == ignore: continue
		var d := Vector2(p.x - nodes[id].p.x, p.z - nodes[id].p.z).length()
		if d < bd: bd = d; best = id
	return best

## Nächster Punkt auf einer Kante: {e, t, p, d} oder {}.
func find_edge(p: Vector3, r := 5.0) -> Dictionary:
	var best := {}; var bd := r
	var pr := Rect2(p.x - r, p.z - r, r * 2, r * 2)
	for e in edges:
		if not pr.intersects(edges[e].bb): continue
		var pts: PackedVector3Array = edges[e].pts
		var n := pts.size() - 1
		for i in n:
			var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), pts[i], pts[i + 1])
			var d := q.distance_to(Vector3(p.x, 0, p.z))
			if d < bd:
				var f := pts[i].distance_to(q) / maxf(pts[i].distance_to(pts[i + 1]), 0.001)
				bd = d; best = {"e": e, "t": (i + f) / n, "p": q, "d": d}
	return best

## Teilt Kante e bei Parameter t und gibt den neuen Knoten zurück.
func split_edge(e: int, t: float) -> int:
	var d: Dictionary = edges[e]
	var pa: Vector3 = nodes[d.a].p; var pb: Vector3 = nodes[d.b].p
	var s := split_bez(pa, d.c1, d.c2, pb, t)
	var a: int = d.a; var b: int = d.b
	var ld: int = d.load
	_drop_edge(e)
	var m := add_node(s[0][3])
	var e1 := _new_edge(a, m, s[0][1], s[0][2]); var e2 := _new_edge(m, b, s[1][1], s[1][2])
	edges[e1].load = ld / 2; edges[e2].load = ld / 2
	return m

## Tangente der Kante e am Knoten n (zeigt vom Knoten weg).
func tangent_at(e: int, n: int) -> Vector3:
	var d: Dictionary = edges[e]
	var pts: PackedVector3Array = d.pts
	var v: Vector3 = (pts[1] - pts[0]) if d.a == n else (pts[pts.size() - 2] - pts[pts.size() - 1])
	v.y = 0
	return v.normalized()

## Endpunkt-Spezifikation: {node: id} | {edge: id, t, p} | {p}
func resolve_spec(p: Vector3, ignore := -1) -> Dictionary:
	var n := find_node(p, SNAP, ignore)
	if n >= 0: return {"node": n, "p": nodes[n].p}
	var e := find_edge(p, 5.0)
	if not e.is_empty():
		var d: Dictionary = edges[e.e]
		var pts: PackedVector3Array = d.pts
		var ln: float = d.len
		# Nicht zu nah an den Kantenenden teilen → stattdessen Endknoten nehmen
		if e.t * ln < SNAP: return {"node": d.a, "p": nodes[d.a].p}
		if (1.0 - e.t) * ln < SNAP: return {"node": d.b, "p": nodes[d.b].p}
		return {"edge": e.e, "t": e.t, "p": e.p}
	return {"p": Vector3(p.x, 0, p.z)}

func _spec_dirs(s: Dictionary) -> Array:
	## Richtungen bestehender Straßen am Endpunkt.
	var out := []
	if s.has("node"):
		for e in nodes[s.node].e: out.append(tangent_at(e, s.node))
	elif s.has("edge"):
		var d: Dictionary = edges[s.edge]
		var p := bez(nodes[d.a].p, d.c1, d.c2, nodes[d.b].p, s.t)
		var p2 := bez(nodes[d.a].p, d.c1, d.c2, nodes[d.b].p, minf(1.0, s.t + 0.02))
		var tg := (p2 - p); tg.y = 0; tg = tg.normalized()
		out.append(tg); out.append(-tg)
	return out

## Prüft eine geplante Straße. Rückgabe {ok, why, cost, len, x: [Schnitte]}.
func check(sa: Dictionary, sb: Dictionary, c1: Vector3, c2: Vector3) -> Dictionary:
	var a: Vector3 = sa.p; var b: Vector3 = sb.p
	var pts := sample(a, c1, c2, b)
	var ln := plen(pts)
	var res := {"ok": false, "why": "", "cost": int(ln * COST_M), "len": ln, "x": [], "pts": pts}
	if ln < MIN_LEN: res.why = "Zu kurz"; return res
	if sa.has("node") and sb.has("node"):
		if sa.node == sb.node: res.why = "Gleicher Punkt"; return res
		for e in nodes[sa.node].e:
			var d: Dictionary = edges[e]
			if (d.a == sa.node and d.b == sb.node) or (d.b == sa.node and d.a == sb.node):
				if a.distance_to(b) > 0 and _same_shape(d, a, c1, c2, b): res.why = "Straße existiert"; return res
	if sa.has("edge") and sb.has("edge") and sa.edge == sb.edge: res.why = "Gleiche Straße"; return res
	# Kurvenradius
	for i in range(1, pts.size() - 1):
		var d1 := pts[i] - pts[i - 1]; var d2 := pts[i + 1] - pts[i]
		var ang := d1.angle_to(d2)
		if ang > 0.001 and (d1.length() + d2.length()) / 2.0 / ang < MIN_RADIUS: res.why = "Kurve zu eng"; return res
	# Winkel an den Enden
	var ta := (pts[1] - pts[0]).normalized(); var tb := (pts[pts.size() - 2] - pts[pts.size() - 1]).normalized()
	for pair in [[sa, ta], [sb, tb]]:
		for dv in _spec_dirs(pair[0]):
			if rad_to_deg(dv.angle_to(pair[1])) < MIN_ANGLE: res.why = "Winkel zu spitz"; return res
		if pair[0].has("node") and nodes[pair[0].node].anchor != "" and nodes[pair[0].node].e.size() >= 1:
			res.why = "Einfahrt schon angeschlossen"; return res
	# Gebäude
	for i in pts.size():
		var p := pts[i]
		if p.distance_to(a) < 4.0 or p.distance_to(b) < 4.0: continue
		if Vector2(p.x, p.z).length() > 1040.0: res.why = "Außerhalb der Karte"; return res
		var hit := blocker_at(p, HALF_W)
		if hit != "": res.why = "Gebäude im Weg"; return res
	# Schnitte mit bestehenden Straßen
	var xs := intersections(pts, sa, sb)
	for x in xs:
		if x.bad != "": res.why = x.bad; return res
	for i in range(1, xs.size()):
		if (xs[i].tn - xs[i - 1].tn) * ln < JUNC * 1.6: res.why = "Kreuzungen zu dicht"; return res
	if xs.size() > 0 and (xs[0].tn * ln < JUNC * 1.5 or (1.0 - xs[xs.size() - 1].tn) * ln < JUNC * 1.5): res.why = "Kreuzung zu nah am Ende"; return res
	res.x = xs
	res.cost += xs.size() * 40
	if free_build: res.cost = 0
	if not Economy.can_pay(res.cost): res.why = "Zu wenig Geld"; return res
	res.ok = true
	return res

func _same_shape(d: Dictionary, a: Vector3, c1: Vector3, c2: Vector3, b: Vector3) -> bool:
	var m1 := bez(a, c1, c2, b, 0.5)
	return bez(nodes[d.a].p, d.c1, d.c2, nodes[d.b].p, 0.5).distance_to(m1) < 3.0

func blocker_at(p: Vector3, margin := 0.0) -> String:
	for bl in blockers:
		var l: Vector2 = Vector2(p.x, p.z) - bl.c
		l = l.rotated(-bl.r)
		if absf(l.x) < bl.h.x + margin and absf(l.y) < bl.h.y + margin: return bl.id
	return ""

## Schnitte einer Polyline mit dem Netz. [{e, te, tn, p, bad}] nach tn sortiert.
func intersections(pts: PackedVector3Array, sa := {}, sb := {}) -> Array:
	var out := []
	var n := pts.size() - 1
	var a := pts[0]; var b := pts[n]
	var bb := _bb(pts).grow(1.0)
	for e in edges:
		var d: Dictionary = edges[e]
		if (sa.get("edge", -1) == e) or (sb.get("edge", -1) == e): continue
		if not bb.intersects(d.bb): continue
		var q: PackedVector3Array = d.pts
		var m := q.size() - 1
		for i in n:
			for j in m:
				var st := _seg_x(pts[i], pts[i + 1], q[j], q[j + 1])
				if st.x < 0: continue
				var p := pts[i].lerp(pts[i + 1], st.x)
				if p.distance_to(a) < 2.5 or p.distance_to(b) < 2.5: continue
				var x := {"e": e, "te": (j + st.y) / m, "tn": (i + st.x) / n, "p": p, "bad": ""}
				var ang := rad_to_deg((pts[i + 1] - pts[i]).angle_to(q[j + 1] - q[j]))
				if ang < MIN_ANGLE or ang > 180.0 - MIN_ANGLE: x.bad = "Kreuzungswinkel zu spitz"
				var de: float = x.te * d.len; var de2: float = (1.0 - x.te) * d.len
				if minf(de, de2) < JUNC * 1.5: x.bad = "Zu nah an Kreuzung"
				out.append(x)
	out.sort_custom(func(u, w): return u.tn < w.tn)
	return out

## Baut die Straße (nach check). Gibt die neuen Kanten zurück.
func build(sa: Dictionary, sb: Dictionary, c1: Vector3, c2: Vector3) -> Array:
	var r := check(sa, sb, c1, c2)
	if not r.ok: return []
	Economy.add(-r.cost)
	var na := _resolve_node(sa); var nb := _resolve_node(sb)
	var a: Vector3 = nodes[na].p; var b: Vector3 = nodes[nb].p
	# Schnittknoten anlegen (Kanten des Netzes teilen); te nach Teilung neu bestimmen
	var cuts := []
	for x in r.x:
		var f := find_edge(x.p, 1.0)
		if f.is_empty(): continue
		cuts.append([x.tn, split_edge(f.e, f.t)])
	var made := []
	var cur := [a, c1, c2, b]; var t0 := 0.0; var prev := na
	for c in cuts:
		var lt: float = (c[0] - t0) / (1.0 - t0)
		var s := split_bez(cur[0], cur[1], cur[2], cur[3], lt)
		var np: Vector3 = nodes[c[1]].p; var off: Vector3 = np - s[0][3]
		made.append(_new_edge(prev, c[1], s[0][1], s[0][2] + off))
		cur = [np, s[1][1] + off, s[1][2], b]; t0 = c[0]; prev = c[1]
	made.append(_new_edge(prev, nb, cur[1], cur[2]))
	changed.emit()
	return made

func _resolve_node(s: Dictionary) -> int:
	if s.has("node"): return s.node
	if s.has("edge"): return split_edge(s.edge, s.t)
	return add_node(s.p)

## Abriss: Kante entfernen, 50 % Erstattung. Knoten ohne Straßen (nicht Gebäude) verschwinden,
## Knoten mit genau 2 glatt verbundenen Kanten werden wieder zusammengeführt.
func remove(e: int, refund := true) -> void:
	if not edges.has(e): return
	var d: Dictionary = edges[e]
	if refund: Economy.add(int(d.len * COST_M * 0.5))
	_drop_edge(e)
	for n in [d.a, d.b]:
		if nodes.has(n) and nodes[n].e.is_empty() and nodes[n].anchor == "": nodes.erase(n)
		elif nodes.has(n): _merge(n)
	changed.emit()

func _merge(n: int) -> void:
	if nodes[n].anchor != "" or nodes[n].e.size() != 2: return
	var e1: int = nodes[n].e[0]; var e2: int = nodes[n].e[1]
	if tangent_at(e1, n).dot(tangent_at(e2, n)) > -0.995: return
	var d1: Dictionary = edges[e1]; var d2: Dictionary = edges[e2]
	var o1: int = d1.b if d1.a == n else d1.a; var o2: int = d2.b if d2.a == n else d2.a
	if o1 == o2: return
	var p1: Vector3 = nodes[o1].p; var p2: Vector3 = nodes[o2].p
	var k1: Vector3 = d1.c1 if d1.a == o1 else d1.c2 # Kontrollpunkt nahe o1
	var k2: Vector3 = d2.c1 if d2.a == o2 else d2.c2
	var l1: float = d1.len; var l2: float = d2.len; var s := (l1 + l2) / maxf(l1, 0.1)
	var s2 := (l1 + l2) / maxf(l2, 0.1)
	var ld: int = d1.load + d2.load
	_drop_edge(e1); _drop_edge(e2); nodes.erase(n)
	var ne := _new_edge(o1, o2, p1 + (k1 - p1) * s, p2 + (k2 - p2) * s2)
	edges[ne].load = ld

# --- Fahrspuren & Wege ----------------------------------------------------
func trim_at(n: int) -> float:
	var dg := degree(n)
	return JUNC if dg >= 3 else (BEND if dg == 2 else 0.0)

## Spur-Polyline der Kante e in Fahrtrichtung (fwd: a→b), auf Kreuzungen zurückgeschnitten.
func lane(e: int, fwd: bool) -> PackedVector3Array:
	var key := e * 2 + (1 if fwd else 0)
	if _lane_cache.has(key): return _lane_cache[key]
	var d: Dictionary = edges[e]
	var pts: PackedVector3Array = d.pts.duplicate()
	if not fwd: pts.reverse()
	var s := trim_at(d.a if fwd else d.b); var t := trim_at(d.b if fwd else d.a)
	pts = trim(pts, s, t)
	var out := PackedVector3Array()
	for i in pts.size():
		var tg := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]); tg.y = 0
		var r := tg.normalized().cross(Vector3.UP)
		out.append(pts[i] + r * LANE_OFF)
	_lane_cache[key] = out
	return out

## Polyline vorne um s und hinten um t Meter kürzen.
static func trim(pts: PackedVector3Array, s: float, t: float) -> PackedVector3Array:
	var ln := plen(pts)
	if s + t > ln - 1.0:
		var k := (ln - 1.0) / maxf(s + t, 0.01); s *= k; t *= k
	var out := PackedVector3Array()
	var acc := 0.0
	for i in pts.size() - 1:
		var seg := pts[i].distance_to(pts[i + 1])
		var a0 := acc; var a1 := acc + seg
		acc = a1
		if a1 < s or a0 > ln - t: continue
		if out.is_empty(): out.append(pts[i].lerp(pts[i + 1], clampf((s - a0) / maxf(seg, 0.001), 0, 1)))
		if a1 <= ln - t: out.append(pts[i + 1])
		else: out.append(pts[i].lerp(pts[i + 1], clampf((ln - t - a0) / maxf(seg, 0.001), 0, 1))); break
	if out.size() < 2: out = PackedVector3Array([pts[0], pts[pts.size() - 1]])
	return out

## Dijkstra: Liste [[edge, fwd], ...] von Knoten s zu t. Staukosten über edge.load.
func path(s: int, t: int) -> Array:
	if not (nodes.has(s) and nodes.has(t)): return []
	if s == t: return []
	var dist := {s: 0.0}; var prev := {}
	var open := [[0.0, s]]
	var done := {}
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if open[i][0] < open[bi][0]: bi = i
		var cur: Array = open[bi]; open.remove_at(bi)
		var u: int = cur[1]
		if done.has(u): continue
		done[u] = true
		if u == t: break
		for e in nodes[u].e:
			var d: Dictionary = edges[e]
			var v: int = d.b if d.a == u else d.a
			if done.has(v): continue
			if nodes[v].anchor != "" and v != t: continue # nicht durch Gebäude fahren
			var w: float = d.len * (1.0 + 0.6 * d.load * 8.0 / maxf(d.len, 8.0)) + (6.0 if degree(v) >= 3 else 0.0)
			var nd: float = dist[u] + w
			if nd < dist.get(v, INF):
				dist[v] = nd; prev[v] = [u, e]; open.append([nd, v])
	if not prev.has(t): return []
	var out := []
	var x := t
	while x != s:
		var p: Array = prev[x]
		out.push_front([p[1], edges[p[1]].a == p[0]])
		x = p[0]
	return out

func connected(s: int, t: int) -> bool:
	return s == t or not path(s, t).is_empty()

## Fahrweg als Polyline + Marken: {pts, marks: [[index, edge]]}. Kreuzungen als Bézier-Bögen.
func route_pts(steps: Array) -> Dictionary:
	var pts := PackedVector3Array(); var marks := []
	for i in steps.size():
		var ln := lane(steps[i][0], steps[i][1])
		if i > 0 and pts.size() >= 2:
			var p0 := pts[pts.size() - 1]; var d0 := (p0 - pts[pts.size() - 2]).normalized()
			var p1 := ln[0]; var d1 := (ln[1] - ln[0]).normalized()
			var L := p0.distance_to(p1)
			if L > 0.3:
				var k := L * 0.45
				var c1 := p0 + d0 * k; var c2 := p1 - d1 * k
				var m := maxi(3, ceili(L / 1.5))
				marks.append([pts.size(), -1])
				for j in range(1, m): pts.append(bez(p0, c1, c2, p1, float(j) / m))
		marks.append([pts.size(), steps[i][0]])
		pts.append_array(ln)
	return {"pts": pts, "marks": marks}

func node_pos(n: int) -> Vector3:
	return nodes[n].p if nodes.has(n) else Vector3.ZERO

# --- Speichern -------------------------------------------------------------
func snapshot() -> Dictionary:
	var ns := []; var es := []
	for n in nodes: ns.append([n, nodes[n].p.x, nodes[n].p.z, nodes[n].anchor])
	for e in edges:
		var d: Dictionary = edges[e]
		es.append([e, d.a, d.b, d.c1.x, d.c1.z, d.c2.x, d.c2.z])
	return {"n": ns, "e": es}

func restore(s: Dictionary) -> void:
	nodes.clear(); edges.clear(); _lane_cache.clear()
	for n in s.get("n", []):
		nodes[int(n[0])] = {"p": Vector3(n[1], 0, n[2]), "e": [], "anchor": n[3]}
		_nid = maxi(_nid, int(n[0]) + 1)
	for e in s.get("e", []):
		_new_edge(int(e[1]), int(e[2]), Vector3(e[3], 0, e[4]), Vector3(e[5], 0, e[6]), int(e[0]))
	changed.emit()
