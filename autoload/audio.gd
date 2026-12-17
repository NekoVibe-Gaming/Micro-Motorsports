extends Node
## Prozedurales Audio (keine Asset-Dateien, lizenzfrei): Lo-Fi-Musikschleife + SFX, synthetisiert beim Start.
## Busse aus Settings. Spielereignisse werden hier direkt an Signale gehängt. Audio.play("click") für UI.
const RATE := 22050
const POOL := 8
var sfx := {}
var music := AudioStreamPlayer.new()
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _tier := 1
var _thread := Thread.new()
## 0.9.1: Motorengeräusch – eine Schleife (Bus "Engine"), Lautstärke nach Fahrzeugen nahe dem Kamera-Blickpunkt, Tonhöhe nach Tempo.
var engine := AudioStreamPlayer.new()
var engine_near := 0
var _eng_frame := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new(); p.bus = "SFX"; add_child(p); _pool.append(p)
	music.bus = "Music"; add_child(music)
	var ed := _engine(); var es := _wav(ed); es.loop_mode = AudioStreamWAV.LOOP_FORWARD; es.loop_end = ed.size() / 2
	engine.stream = es; engine.bus = "Engine"; engine.volume_db = -60.0; add_child(engine); engine.play()
	sfx = {"click": _wav(_tone([[1300.0, 0.0]], 0.04, 0.003, 0.35)), "build": _wav(_build()),
		"deliver": _wav(_tone([[1046.5, 0.0], [1318.5, 0.09], [1568.0, 0.18]], 0.55, 0.15, 0.3)),
		"cash": _wav(_tone([[1975.5, 0.0], [2637.0, 0.06]], 0.3, 0.08, 0.25)),
		"error": _wav(_tone([[196.0, 0.0], [185.0, 0.08]], 0.22, 0.1, 0.3, true)),
		"unlock": _wav(_tone([[523.3, 0.0], [659.3, 0.1], [784.0, 0.2], [1046.5, 0.3]], 1.0, 0.35, 0.3)),
		"cheer": _wav(_cheer())}
	OrderManager.delivered.connect(func(o): play("cash" if o.to.kind == "city" else "deliver"))
	TrafficSim.network_changed.connect(func(): play("build"))
	EventManager.race_finished.connect(func(_r): play("cheer"))
	Progress.region_unlocked.connect(func(_id): play("unlock"))
	Progress.changed.connect(func():
		if Progress.tier > _tier: play("unlock")
		_tier = Progress.tier)
	_tier = Progress.tier
	_thread.start(_music)

func _process(_dt: float) -> void:
	_eng_frame += 1
	if _eng_frame % 6 == 0: _update_engine()
	if _thread.is_started() and not _thread.is_alive():
		var d: PackedByteArray = _thread.wait_to_finish()
		var s := _wav(d); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = d.size() / 2
		music.stream = s; music.play()

func _update_engine() -> void:
	var cam := get_viewport().get_camera_3d()
	engine_near = 0
	if cam != null and GameClock.speed > 0:
		var hit = Plane.PLANE_XZ.intersects_ray(cam.global_position, -cam.global_basis.z)
		var c: Vector3 = hit if hit != null else cam.global_position
		var r2 := pow(clampf(cam.global_position.distance_to(c) * 0.6, 15.0, 60.0), 2)
		for v in Fleet.vehicles:
			if is_instance_valid(v) and Vector2(v.position.x - c.x, v.position.z - c.z).length_squared() < r2: engine_near += 1
	var target := -60.0 if engine_near == 0 else linear_to_db(clampf(0.25 + engine_near / 16.0, 0.25, 1.0) * 0.55)
	engine.volume_db = lerpf(engine.volume_db, target, 0.3)
	engine.pitch_scale = clampf(0.85 + 0.12 * GameClock.speed + engine_near * 0.004, 0.8, 1.4)

## Motorschleife 1 s: Grundton 45 Hz + Obertöne (ganzzahlig → nahtlos), Zündpulse, leichtes Rauschen.
static func _engine() -> PackedByteArray:
	var f := PackedFloat32Array(); f.resize(RATE)
	var r := RandomNumberGenerator.new(); r.seed = 7
	for i in RATE:
		var t := float(i) / RATE
		var ph := TAU * 45.0 * t
		var w := sin(ph) + 0.6 * sin(2.0 * ph + 0.3) + 0.35 * sin(3.0 * ph) + 0.2 * sin(5.0 * ph + 1.0)
		w *= 0.75 + 0.25 * sin(TAU * 4.0 * t) # Lastwechsel
		w += r.randf_range(-0.15, 0.15) * (0.5 + 0.5 * maxf(sin(ph * 2.0), 0.0))
		f[i] = w * 0.22
	return _pcm(f)

func _exit_tree() -> void:
	if _thread.is_started(): _thread.wait_to_finish()

func play(id: String, pitch := 1.0) -> void:
	if not sfx.has(id): return
	var p := _pool[_next]; _next = (_next + 1) % POOL
	p.stream = sfx[id]; p.pitch_scale = pitch * randf_range(0.97, 1.03); p.play()

static func _wav(d: PackedByteArray) -> AudioStreamWAV:
	var s := AudioStreamWAV.new(); s.format = AudioStreamWAV.FORMAT_16_BITS; s.mix_rate = RATE; s.data = d
	return s

static func _pcm(f: PackedFloat32Array) -> PackedByteArray:
	var b := PackedByteArray(); b.resize(f.size() * 2)
	for i in f.size(): b.encode_s16(i * 2, int(clampf(f[i], -1.0, 1.0) * 32000.0))
	return b

## Glockige Töne: [[Hz, Start-s], ...], exponentieller Ausklang. square = brummiger Fehlerton.
static func _tone(notes: Array, len: float, decay: float, amp: float, square := false) -> PackedByteArray:
	var f := PackedFloat32Array(); f.resize(int(len * RATE))
	for n in notes:
		var s0 := int(n[1] * RATE)
		for i in range(s0, f.size()):
			var t := float(i - s0) / RATE
			var ph: float = TAU * n[0] * t
			var w := signf(sin(ph)) * 0.5 if square else sin(ph) + 0.3 * sin(2.0 * ph)
			f[i] += w * amp * exp(-t / decay) * minf(t * 400.0, 1.0)
	return _pcm(f)

## Bau: dumpfer Schlag + Holzklick.
static func _build() -> PackedByteArray:
	var f := PackedFloat32Array(); f.resize(int(0.25 * RATE))
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for i in f.size():
		var t := float(i) / RATE
		f[i] = sin(TAU * (90.0 + 120.0 * exp(-t * 30.0)) * t) * exp(-t * 18.0) * 0.6 + rng.randf_range(-1, 1) * exp(-t * 120.0) * 0.25
	return _pcm(f)

## Jubel: gefiltertes Rauschen an-/abschwellend + vereinzelte Klatscher.
static func _cheer() -> PackedByteArray:
	var f := PackedFloat32Array(); f.resize(int(2.2 * RATE))
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	var lp := 0.0
	var claps: Array[int] = []
	for k in 40: claps.append(rng.randi_range(0, f.size() - 2000))
	for i in f.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1, 1) - lp) * 0.18
		f[i] = lp * 0.9 * minf(t * 3.0, 1.0) * clampf((2.2 - t) / 0.9, 0.0, 1.0)
	for c in claps:
		for j in 600: f[c + j] += rng.randf_range(-1, 1) * exp(-j / 90.0) * 0.18
	return _pcm(f)

## Lo-Fi-Schleife, 85 BPM, 8 Takte: Fmaj7 – Em7 – Dm7 – Cmaj7 (je 2 Takte), E-Piano, Bass, Kick/Snare/Hihat, Knistern.
static func _music() -> PackedByteArray:
	const BPM := 85.0
	var beat := 60.0 / BPM
	var n := int(beat * 32.0 * RATE)
	var f := PackedFloat32Array(); f.resize(n)
	var chords := [[53, 57, 60, 64], [52, 55, 59, 62], [50, 53, 57, 60], [48, 52, 55, 59]]
	var rng := RandomNumberGenerator.new(); rng.seed = 85
	for c in 4:
		for hit in [0.0, 2.5, 4.0, 6.5]: # Akkord-Anschläge pro 2 Takte
			var s0 := int((c * 8.0 + hit) * beat * RATE)
			var ln := int(2.2 * beat * RATE)
			for m in chords[c]:
				var hz := 440.0 * pow(2.0, (m - 69) / 12.0)
				for i in ln:
					var t := float(i) / RATE
					var idx := (s0 + i) % n
					f[idx] += (sin(TAU * hz * t) + 0.25 * sin(TAU * hz * 2.0 * t) * exp(-t * 6.0)) * 0.05 * exp(-t * 1.4) * minf(t * 200.0, 1.0)
		var root: int = chords[c][0] - 24
		for b in 4: # Bass: Grundton auf 1 und 3
			var s0 := int((c * 8.0 + b * 2.0) * beat * RATE)
			var hz := 440.0 * pow(2.0, (root + (7 if b % 2 else 0) - 69) / 12.0)
			for i in int(1.6 * beat * RATE):
				var t := float(i) / RATE
				f[s0 + i] += sin(TAU * hz * t) * 0.18 * exp(-t * 1.8) * minf(t * 300.0, 1.0)
	for b in 32:
		var s0 := int(b * beat * RATE)
		if b % 2 == 0: # Kick
			for i in int(0.3 * RATE):
				var t := float(i) / RATE
				f[s0 + i] += sin(TAU * (50.0 + 90.0 * exp(-t * 40.0)) * t) * exp(-t * 12.0) * 0.32
		else: # Snare (weich)
			var lp := 0.0
			for i in int(0.2 * RATE):
				lp += (rng.randf_range(-1, 1) - lp) * 0.35
				f[s0 + i] += lp * exp(-float(i) / RATE * 22.0) * 0.16
		for h in 2: # Hihat Achtel, leicht geswingt
			var hs := s0 + int((h * 0.58) * beat * RATE)
			for i in int(0.04 * RATE):
				f[(hs + i) % n] += rng.randf_range(-1, 1) * exp(-float(i) / RATE * 120.0) * 0.05
	var lp2 := 0.0
	for i in n: # Vinyl-Knistern + sanfter Tiefpass gegen Härte
		if rng.randi() % 3000 == 0: f[i] += rng.randf_range(-0.15, 0.15)
		lp2 += (f[i] - lp2) * 0.45
		f[i] = lp2
	return _pcm(f)
