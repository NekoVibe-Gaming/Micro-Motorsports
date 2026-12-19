# Gemeinsames Welt-Layout (Godot-Weltkoordinaten x/z, y = oben), ohne bpy importierbar.
# Genutzt von world_island.py (Insel, Hauptstraße, Vorplätze, Deko) und track_hillclimb.py (Sperrzonen, Inselrand).
import math

GARAGE = (12.0, 37.0)            # DioramaWorld.garage_position
MOUNTAIN = (0.0, -660.0)         # DioramaWorld.mountain_position (Region 2 am Nordrand)
WORKSHOP = (MOUNTAIN[0] - 64.0, MOUNTAIN[1] + 14.0)   # DioramaWorld.workshop_position
ROAD_HW = 3.5                    # halbe Breite Landstraße / Stadtstraßen (2 x 3.5 m)
LANE = 1.75                      # Spurmitte ab Mittellinie
ROAD_Y = 0.06
SIDEWALK = 2.5                   # Gehwegbreite (Bordstein 0.15 m)
CURB_H = 0.15
# Landstraße: Fähranleger Süd -> Heim-Garage/Kartbahn -> Wiesen -> Flussbrücke -> Kleinstadt (Hauptstraße x = 20)
# -> Küste an der Bucht -> Schotter-Tuner am Bergfuß (Nordrand).
TOWN_X = 20.0
ROAD_CTRL = [(40, 79), (40, 68), (35, 57), (24, 52.5), (0, 52), (-30, 51), (-44, 44), (-48, 28), (-48, 0),
	(-50, -30), (-62, -70), (-84, -110), (-90, -150), (-70, -190), (-30, -218), (8, -232), (TOWN_X, -252), (TOWN_X, -280),
	(TOWN_X, -315), (TOWN_X, -350), (TOWN_X, -385), (30, -414), (70, -442), (128, -462), (158, -528), (212, -586),
	(200, -628), (130, -634), (60, -636), (MOUNTAIN[0] - 20, MOUNTAIN[1] + 4.5),
	(MOUNTAIN[0] - 46.5, MOUNTAIN[1] + 3.8)]
# Asphalt-Vorplätze (x0, z0, x1, z1)
GARAGE_LOT = (14.8, 26.0, 36.0, 48.6)
PIT_LANE = (9.2, 20.9, 14.8, 27.2)      # Garagen-Vorplatz -> Start/Ziel-Gerade
WORKSHOP_LOT = (MOUNTAIN[0] - 86.0, MOUNTAIN[1] + 3.0, MOUNTAIN[0] - 49.0, MOUNTAIN[1] + 36.0)   # großer Vorplatz im Bergdorf
PADDOCK = (-6.0, 27.0, 6.5, 43.0)       # Fahrerlager (Zelte) westlich der Garage
# Wendekreise des Deko-Verkehrs in den Vorplätzen
TURN_R = 4.6
GARAGE_TURN = (23.5, 40.0)
WORKSHOP_TURN = (MOUNTAIN[0] - 56.0, MOUNTAIN[1] + 24.0)
# Verkehrsroute: Garagen-Vorplatz -> Landstraße -> Werkstatt-Vorplatz
ROUTE_CTRL = [GARAGE_TURN, (23.5, 46.5), (18, 52.2)] + ROAD_CTRL[4:-2] + [(MOUNTAIN[0] - 40, MOUNTAIN[1] + 6.5),
	(MOUNTAIN[0] - 49, MOUNTAIN[1] + 12), (MOUNTAIN[0] - 53, MOUNTAIN[1] + 18), WORKSHOP_TURN]
# Welt: abgerundetes Rechteck (860 x 1000 m, Gebirge am Nordrand) mit Bucht im Osten; Tablett (Wasser) ragt TRAY m darüber hinaus
ISLAND_C = (0.0, -420.0)
ISLAND_HALF = (430.0, 500.0)
ISLAND_R = 90.0
TRAY = 40.0
BAY_C = (310.0, -430.0)
BAY_R = 160.0
# Fluss: aus den West-Hügeln unter der Landstraße hindurch in die Bucht (Brücken automatisch an Kreuzungen)
RIVER_CTRL = [(-440, -330), (-330, -300), (-240, -240), (-160, -175), (-100, -158), (-40, -168), (30, -195),
	(80, -215), (125, -245), (165, -285), (200, -330)]
RIVER_HW = 7.0
# Kleinstadt "Talhausen": Querstraßen S1 (Süd) / S2 (Nord), West- und Hafenstraße; Hauptstraße = Landstraße
TOWN_S1, TOWN_S2 = -280.0, -350.0
TOWN_W, TOWN_E = -60.0, 130.0
MARKET = (-22.0, -336.0, 14.0, -294.0)         # Marktplatz (gepflastert)
GAS = (-22.0, -276.0, 14.0, -252.0)            # Tankstelle
POLICE = (28.0, -300.0, 52.0, -286.0)
FIRE = (60.0, -304.0, 90.0, -286.0)
TOWN_RECT = (-75.0, -400.0, 150.0, -240.0)     # Bauland (Terrain eben, keine Bäume)
KART_RECT = (-100.0, -80.0, 100.0, 100.0)      # Club-Tal (eben, Kartbahn 12 m breit bis z = -72)
MOUNTAIN_RECT = (MOUNTAIN[0] - 205.0, MOUNTAIN[1] - 265.0, MOUNTAIN[0] + 205.0, MOUNTAIN[1] + 40.0)   # Gebirgspass (Blender-lokal x ±205, y -40..265)


def town_streets():
	"""Stadtstraßen (ohne Hauptstraße) als Polylinien (x, z)."""
	return [[(TOWN_W, TOWN_S1), (TOWN_E, TOWN_S1)], [(TOWN_W, TOWN_S2), (TOWN_E, TOWN_S2)],
		[(TOWN_W, TOWN_S1), (TOWN_W, TOWN_S2)], [(TOWN_E, TOWN_S1), (TOWN_E, TOWN_S2)]]


JUNCTIONS = [(TOWN_X, TOWN_S1), (TOWN_X, TOWN_S2)]


def island_d(x, z):
	"""Signierte Distanz zur Küstenlinie (< 0 = Land), inkl. Bucht."""
	b = BAY_R - math.hypot(x - BAY_C[0], z - BAY_C[1]) + 3.0 * math.sin(math.atan2(z - BAY_C[1], x - BAY_C[0]) * 7)
	return max(rect_d(x, z), b)


def rect_d(x, z):
	"""Signierte Distanz zum abgerundeten Welt-Rechteck (ohne Bucht, sternförmig -> Tablett-Kontur)."""
	qx, qz = abs(x - ISLAND_C[0]) - (ISLAND_HALF[0] - ISLAND_R), abs(z - ISLAND_C[1]) - (ISLAND_HALF[1] - ISLAND_R)
	d = math.hypot(max(qx, 0), max(qz, 0)) + min(max(qx, qz), 0) - ISLAND_R
	a = math.atan2(z - ISLAND_C[1], x - ISLAND_C[0])
	return d + 2.4 * math.sin(a * 11) + 1.2 * math.sin(a * 29 + 1.3)


def catmull(ctrl, step=1.0):
	"""Offene Catmull-Rom-Kurve durch alle Punkte, ~step m Abstand."""
	p = [ctrl[0]] + list(ctrl) + [ctrl[-1]]
	out = []
	for i in range(1, len(p) - 2):
		p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
		n = max(2, int(math.dist(p1, p2) / step))
		for k in range(n):
			t = k / n
			out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t * t
				+ (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t ** 3) for j in (0, 1)))
	out.append(tuple(ctrl[-1]))
	return out


def frames(pts):
	"""(Punkt, Richtung, rechts) je Punkt; rechts in Fahrtrichtung bei Godot -Z = vorn: (-dz, dx)."""
	res = []
	for i, p in enumerate(pts):
		a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
		dx, dz = b[0] - a[0], b[1] - a[1]
		l = math.hypot(dx, dz) or 1.0
		res.append((p, (dx / l, dz / l), (-dz / l, dx / l)))
	return res


def road_pts():
	return catmull(ROAD_CTRL, 1.0)


def dist_to_poly(x, z, pts, stride=1):
	return min(math.hypot(x - p[0], z - p[1]) for p in pts[::stride])


def in_rect(x, z, r, pad=0.0):
	return r[0] - pad <= x <= r[2] + pad and r[1] - pad <= z <= r[3] + pad


def keep_out(x, z, pad=1.5):
	"""True, wenn (x, z) auf Straße, Vorplätzen oder Gebäuden liegt (für Bäume/Felsen)."""
	if any(in_rect(x, z, r, pad) for r in (GARAGE_LOT, PIT_LANE, WORKSHOP_LOT, PADDOCK)):
		return True
	if in_rect(x, z, (GARAGE[0] - 4, GARAGE[1] - 10, GARAGE[0] + 4, GARAGE[1] + 3), pad):
		return True
	return ROAD_IDX.dist(x, z) < ROAD_HW + 1.0 + pad


class PolyIndex:
	"""Schnelle Punkt-zu-Polylinie-Distanz (Raster-Buckets, Punkte <= 2 m Abstand)."""

	def __init__(self, polys, cell=24.0):
		self.cell, self.b = cell, {}
		for pts in polys:
			for p in pts:
				self.b.setdefault((int(p[0] // cell), int(p[1] // cell)), []).append(p)

	def dist(self, x, z, far=60.0):
		cx, cz, best = int(x // self.cell), int(z // self.cell), far
		for i in (-1, 0, 1):
			for j in (-1, 0, 1):
				for p in self.b.get((cx + i, cz + j), ()):
					best = min(best, math.hypot(x - p[0], z - p[1]))
		return best


def traffic_loop(step=2.0):
	"""Geschlossene Verkehrsschleife: rechte Spur hin, Wendekreis, rechte Spur zurück, Wendekreis."""
	route = catmull(ROUTE_CTRL, 1.0)
	h = math.sqrt(TURN_R ** 2 - LANE ** 2)
	n_cut = int(h) + 1
	core = route[n_cut:-n_cut]

	def lane(pts, s):
		return [(p[0] + r[0] * s, p[1] + r[1] * s) for p, _, r in frames(pts)]

	def bulb(c, d):
		r = (-d[1], d[0])
		t1, t2 = -math.asin(h / TURN_R), math.pi + math.asin(h / TURN_R)
		n = 14
		return [(c[0] + TURN_R * (r[0] * math.cos(t) + d[0] * math.sin(t)), c[1] + TURN_R * (r[1] * math.cos(t) + d[1] * math.sin(t)))
			for t in (t1 + (t2 - t1) * k / n for k in range(1, n))]

	f = frames(core)
	d_end, d_start = f[-1][1], (-f[0][1][0], -f[0][1][1])
	loop = lane(core, LANE) + bulb(route[-1], d_end) + lane(core[::-1], LANE) + bulb(route[0], d_start)
	out = [loop[0]]
	for p in loop[1:]:
		if math.dist(p, out[-1]) >= step:
			out.append(p)
	return out


_ROAD2 = catmull(ROAD_CTRL, 2.0)
ROAD_IDX = PolyIndex([catmull(ROAD_CTRL, 1.5)] + [catmull(t, 1.5) for t in town_streets()])
RIVER_IDX = PolyIndex([catmull(RIVER_CTRL, 1.5)])
