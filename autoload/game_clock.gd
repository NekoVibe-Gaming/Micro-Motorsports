extends Node
## Spielzeit: 1 Tag = DAY_SECONDS Echtzeit-Sekunden bei 1x.
signal day_passed(day: int)
signal week_passed(week: int)
const DAY_SECONDS := 20.0
var speed := 1.0 # 0 = Pause, 1/2/3
var day := 0
var _t := 0.0
func reset() -> void:
	day = 0; _t = 0.0; speed = 1.0
func _process(delta: float) -> void:
	_t += delta * speed
	if _t >= DAY_SECONDS:
		_t -= DAY_SECONDS
		day += 1
		day_passed.emit(day)
		if day % 7 == 0:
			week_passed.emit(day / 7)
