class_name DriveHints
extends Node
## First-drive tips: short cards that teach one thing at the moment it
## matters (a passenger waving nearby, fuel running low, the police on your
## tail). Each tip shows once per save and can be switched off in Settings.

signal hint(text: String)

var world: Node            # the city world (car, fares, races, police)
var _t := 0.0
var _played := 0.0
var _queue: Array[String] = []

const TIPS := {
	"drive": "W or ↑ to drive, S to brake and reverse, A and D to steer. Space is the handbrake.",
	"drive_touch": "Use the pedals on the right and the arrows on the left. Drag the right half of the screen to look around.",
	"passenger": "A teal beam is someone waving for a taxi. Follow the blue arrows on the road, then stop right beside them.",
	"board": "Slow right down and stop next to the passenger. They hop in once you're still.",
	"ride": "Take them to the gold beam. Drive smoothly and keep to the limit: safety sets your fare and tip.",
	"map": "M opens the city map. Pause, then Challenges and GPS, to set a route anywhere.",
	"fuel": "Fuel is getting low. Red dots on the map are fuel stations, and the GPS now leads to the nearest one.",
	"energy": "Sameer is getting tired. Yellow dots are chai and food stops. Drive onto the pad and press E.",
	"hotspot": "Orange rings on the map are hotspots: more people waving and fares up to 40% higher, for a few hours.",
	"race": "A coloured beam is a rival's challenge. Stop inside it to hear what they want.",
	"nitro": "Shift (or B) fires the nitro. It refills as you drive.",
	"police": "The police want a word! Get 200 m away and stay out of sight to lose them, or stop and pay the challan.",
	"damage": "The taxi is hurt. A garage (blue) or home (green) repairs it to 100, for a price.",
}


func setup(w: Node) -> void:
	world = w


func enabled() -> bool:
	return bool(Settings.data.get("hints", true))


## Queue a tip by id unless it has been shown before on this save.
func show_once(id: String) -> bool:
	if not enabled() or GameState.has_flag("hint:" + id) or id in _queue:
		return false
	_queue.append(id)
	return true


func _process(delta: float) -> void:
	if world == null:
		return
	_played += delta
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	_check()
	if _queue.is_empty() or get_tree().paused:
		return
	var id: String = _queue.pop_front()
	GameState.set_flag("hint:" + id)
	hint.emit(TIPS.get(id, id))
	_t = 8.0          # one tip at a time, with room to read it


func _check() -> void:
	var car: Vehicle = world.car
	if car == null:
		return
	if _played > 2.0:
		show_once("drive_touch" if Settings.touch_ui() else "drive")
	var fares: FareManager = world.fares
	if fares.busy():
		show_once("ride")
	else:
		var h := fares.nearest_hail(car.global_position)
		# only teach passengers when a passenger is what the arrows lead to
		var leads_to_hail: bool = not world.has_method("_gps_target") or String(world._gps_target().get("label", "")) == "Passenger waving"
		if h and leads_to_hail:
			var d := h.global_position.distance_to(car.global_position)
			if d < 160.0:
				show_once("passenger")
			if d < 22.0 and car.speed_kmh > 12.0:
				show_once("board")
	if _played > 75.0:
		show_once("map")
	if GameState.fuel < 30.0:
		show_once("fuel")
	if GameState.energy < 30.0:
		show_once("energy")
	if GameState.condition < 60.0:
		show_once("damage")
	if car.nitro_charge > 0.95 and car.speed_kmh > 40.0 and _played > 40.0:
		show_once("nitro")
	if not DataDB.hotspots_at(GameState.time_of_day).is_empty() and _played > 30.0:
		show_once("hotspot")
	if world.police.level() > 0:
		show_once("police")
	for r in world.races.marker_positions():
		if Vector3(r.pos).distance_to(car.global_position) < 120.0:
			show_once("race")
			break
