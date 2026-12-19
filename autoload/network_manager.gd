extends Node
## Lobby & Verbindung (host-authoritative P2P über ENet; SteamMultiplayerPeer später am selben Slot).
## SP = OfflineMultiplayerPeer ohne Lobby, gleiche Renn-/Fahrzeuglogik.
## Lobby-Konfig je Spieler (einmalig + bei Teilewechsel): {"name", "parts": [ids], "color", "suit", "helmet"}.

signal lobby_changed(players: Dictionary)
## Host hat das Rennen gestartet: Menschen sortiert nach peer_id, rng_seed für identische KI-Aufstellung.
signal race_start(humans: Array[Dictionary], rng_seed: int)
## Disziplin des laufenden/letzten Rennstarts (&"kart" | &"hillclimb"), vom Host per RPC gesetzt.
var event: StringName = &"kart"
signal status_changed(text: String)

const DEFAULT_PORT := 7777
const DEFAULT_IP := "127.0.0.1"
const GRID_SIZE := 6
const NAME_MAX := 16

## peer_id -> bereinigte Lobby-Konfig (beim Host maßgeblich, an Clients gespiegelt).
var players: Dictionary[int, Dictionary] = {}
var local_config: Dictionary = {}
var online: bool = false


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func() -> void:
		status_changed.emit("Verbunden")
		_submit_config.rpc_id(1, local_config))
	multiplayer.connection_failed.connect(func() -> void:
		leave()
		status_changed.emit("Verbindung fehlgeschlagen"))
	multiplayer.server_disconnected.connect(func() -> void:
		leave()
		status_changed.emit("Host hat die Lobby geschlossen"))


func is_host() -> bool:
	return online and multiplayer.is_server()


func host(port: int = DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, GRID_SIZE - 1)
	if err != OK:
		status_changed.emit("Port %d belegt (Fehler %d)" % [port, err])
		return err
	multiplayer.multiplayer_peer = peer
	online = true
	players[1] = sanitize(local_config)
	lobby_changed.emit(players)
	status_changed.emit("Lobby offen auf Port %d" % port)
	return OK


func join(ip: String = DEFAULT_IP, port: int = DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges() if not ip.strip_edges().is_empty() else DEFAULT_IP, port)
	if err != OK:
		status_changed.emit("Beitritt fehlgeschlagen (Fehler %d)" % err)
		return err
	multiplayer.multiplayer_peer = peer
	online = true
	status_changed.emit("Verbinde mit %s …" % ip)
	return OK


func leave() -> void:
	if online and multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	players.clear()
	lobby_changed.emit(players)


## Eigene Konfig setzen; online sofort an den Host (Host: an alle) schicken.
func set_local_config(cfg: Dictionary) -> void:
	local_config = cfg
	if not online:
		return
	if multiplayer.is_server():
		players[1] = sanitize(cfg)
		_broadcast()
	elif multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_submit_config.rpc_id(1, cfg)


## Menschliche Fahrer sortiert nach peer_id, jeweils mit "peer_id".
func humans() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids := players.keys()
	ids.sort()
	for id: int in ids:
		var c: Dictionary = players[id].duplicate()
		c["peer_id"] = id
		out.append(c)
	return out


## Nur Host: alle Peers starten mit gleicher Aufstellung + Seed.
func start_race(ev: StringName = &"kart") -> bool:
	if not is_host():
		return false
	_begin_race.rpc(players, randi(), ev)
	return true


## Fremde Konfig nur mit bekannten Teil-IDs (eine je Kategorie) und gültigen Farben übernehmen.
static func sanitize(cfg: Dictionary) -> Dictionary:
	var parts: Array[StringName] = []
	var cats: Array[int] = []
	var raw: Variant = cfg.get("parts", [])
	if raw is Array:
		for id: Variant in raw:
			if not (id is String or id is StringName):
				continue
			var p := KartFactory.find_part(StringName(id))
			if p and p.category in KartFactory.SLOT_CATEGORIES and not cats.has(p.category):
				cats.append(p.category)
				parts.append(p.id)
	var out := {"name": str(cfg.get("name", "Fahrer")).strip_edges().left(NAME_MAX), "parts": parts}
	# Klasse 2 (Rallye/Hillclimb): eigene Teileliste
	var rally: Array[StringName] = []
	var rcats: Array[int] = []
	var rraw: Variant = cfg.get("rally", [])
	if rraw is Array:
		for id: Variant in rraw:
			var rp := RallyFactory.find_part(StringName(id)) if (id is String or id is StringName) else null
			if rp and not rcats.has(rp.category):
				rcats.append(rp.category)
				rally.append(rp.id)
	out["rally"] = rally
	for k in ["color", "suit", "helmet"]:
		if cfg.get(k) is Color:
			out[k] = cfg[k]
	if out.name.is_empty():
		out.name = "Fahrer"
	return out


func _broadcast() -> void:
	lobby_changed.emit(players)
	_lobby_update.rpc(players)


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server() and players.erase(id):
		_broadcast()


@rpc("any_peer", "reliable")
func _submit_config(cfg: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	players[multiplayer.get_remote_sender_id()] = sanitize(cfg)
	_broadcast()


@rpc("authority", "reliable")
func _lobby_update(p: Dictionary) -> void:
	players.assign(p)
	lobby_changed.emit(players)


@rpc("authority", "call_local", "reliable")
func _begin_race(p: Dictionary, rng_seed: int, ev: StringName = &"kart") -> void:
	players.assign(p)
	event = ev
	race_start.emit(humans(), rng_seed)
