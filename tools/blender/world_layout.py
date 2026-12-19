# Gemeinsames Welt-Layout (Godot-Weltkoordinaten x/z, y = oben), ohne bpy importierbar.
# Genutzt von world_island.py (Insel, Hauptstraße, Vorplätze, Deko) und track_hillclimb.py (Sperrzonen, Inselrand).
import math

GARAGE = (12.0, 37.0)            # DioramaWorld.garage_position
WORKSHOP = (-64.0, -46.0)        # DioramaWorld.workshop_position
MOUNTAIN = (0.0, -60.0)          # DioramaWorld.mountain_position
ROAD_HW = 3.5                    # halbe Breite Hauptstraße (2 x 3.5 m)
LANE = 1.75                      # Spurmitte ab Mittellinie
ROAD_Y = 0.06
# Hauptstraße: Küsten-Zufahrt (Fähranleger Süd) -> Heim-Garage/Kartbahn -> Schotter-Tuner -> Start Bergrennen
ROAD_CTRL = [(40, 79), (40, 68), (35, 57), (24, 52.5), (0, 52), (-30, 51), (-44, 44), (-48, 28), (-48, 0),
	(-48, -18), (-47.5, -38), (-46.8, -51), (-46.5, -56.2)]
# Asphalt-Vorplätze (x0, z0, x1, z1)
GARAGE_LOT = (14.8, 26.0, 36.0, 48.6)
PIT_LANE = (9.2, 20.9, 14.8, 27.2)      # Garagen-Vorplatz -> Start/Ziel-Gerade
WORKSHOP_LOT = (-76.0, -57.0, -51.4, -30.0)
PADDOCK = (-6.0, 27.0, 6.5, 43.0)       # Fahrerlager (Zelte) westlich der Garage
# Wendekreise des Deko-Verkehrs in den Vorplätzen
TURN_R = 4.6
GARAGE_TURN = (23.5, 40.0)
WORKSHOP_TURN = (-56.0, -36.0)
# Verkehrsroute: Garagen-Vorplatz -> Hauptstraße -> Werkstatt-Vorplatz (Kontrollpunkte wie ROAD_CTRL dazwischen)
ROUTE_CTRL = [GARAGE_TURN, (23.5, 46.5), (18, 52.2), (0, 52), (-30, 51), (-44, 44), (-48, 28), (-48, 0),
	(-48, -18), (-49, -28), (-53, -34), WORKSHOP_TURN]
# Insel: abgerundetes Rechteck + leichte Küsten-Welle; Tablett (Wasser) ragt TRAY m darüber hinaus
ISLAND_C = (0.0, -56.0)
ISLAND_HALF = (92.0, 136.0)
ISLAND_R = 34.0
TRAY = 30.0


def island_d(x, z):
	"""Signierte Distanz zur Küstenlinie (< 0 = Land)."""
	qx, qz = abs(x - ISLAND_C[0]) - (ISLAND_HALF[0] - ISLAND_R), abs(z - ISLAND_C[1]) - (ISLAND_HALF[1] - ISLAND_R)
	d = math.hypot(max(qx, 0), max(qz, 0)) + min(max(qx, qz), 0) - ISLAND_R
	a = math.atan2(z - ISLAND_C[1], x - ISLAND_C[0])
	return d + 1.6 * math.sin(a * 9) + 0.9 * math.sin(a * 23 + 1.3)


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
	return dist_to_poly(x, z, _ROAD2, 2) < ROAD_HW + 1.0 + pad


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
