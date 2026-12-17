extends Node
## Playtest-Telemetrie: eine CSV-Zeile pro Spielwoche nach user://playtest.csv (Balancing-Auswertung).
const PATH := "user://playtest.csv"
var enabled := true

func _ready() -> void:
	EventManager.week_finished.connect(_log)

func _log(r: Dictionary) -> void:
	if not enabled: return
	var new := not FileAccess.file_exists(PATH)
	var f := FileAccess.open(PATH, FileAccess.READ_WRITE if not new else FileAccess.WRITE)
	if f == null: return
	f.seek_end()
	if new: f.store_line("time,week,money,rep,tiles,roundabouts,orders_done,orders_expired,fans,places,upkeep,tier,rent,sponsor")
	var fans := 0; var places := []
	for x in r.races: fans += x.fans; places += x.places
	f.store_line("%d,%d,%d,%d,%d,%d,%d,%d,%d,%s,%d,%d,%d,%d" % [Time.get_unix_time_from_system(), r.week, Economy.money, Economy.reputation,
		TrafficSim.edges.size(), TrafficSim.roundabouts.size(), OrderManager.done, OrderManager.expired, fans,
		"|".join(places.map(func(p): return str(p))), r.upkeep, Progress.tier, r.rent, r.sponsor])
