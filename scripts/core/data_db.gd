extends Node
## Loads every JSON data file under res://data once, so gameplay code reads
## cars, parts, rivals, passengers, districts and story beats as plain data.

var vehicles := {}
var upgrades := {}
var rivals := []
var crews := []
var passengers := {}
var personas := {}
var districts := []
var services := []
var story := {}
var missions := []
var people := {}                # pedestrian types (data/city/people.json)
var addons := {}                # garage add-ons and paints
var hotspots := []              # busy places by time of day
var events := {}                # festivals, baraats and VIP convoys (data/city/events.json)
var anecdotes := {}             # little true stories about each area (data/city/anecdotes.json)
var ramzan := {}                # Ramzan days and nights (data/city/ramzan.json)


func _ready() -> void:
	vehicles = _load("res://data/vehicles/vehicles.json", {})
	upgrades = _load("res://data/upgrades/upgrades.json", {})
	var r: Dictionary = _load("res://data/rivals/rivals.json", {})
	crews = r.get("crews", [])
	rivals = r.get("rivals", [])
	passengers = _load("res://data/passengers/passengers.json", {})
	personas = _load("res://data/passengers/personas.json", {})
	var c: Dictionary = _load("res://data/city/hyderabad.json", {})
	districts = c.get("districts", [])
	services = c.get("services", [])
	hotspots = c.get("hotspots", [])
	story = _load("res://data/story/story.json", {})
	missions = _load("res://data/missions/missions.json", [])
	people = _load("res://data/city/people.json", {})
	addons = _load("res://data/upgrades/addons.json", {})
	events = _load("res://data/city/events.json", {})
	ramzan = _load("res://data/city/ramzan.json", {})
	anecdotes = _load("res://data/city/anecdotes.json", {})


func _load(path: String, fallback):
	if not FileAccess.file_exists(path):
		push_warning("DataDB: missing %s" % path)
		return fallback
	var f := FileAccess.open(path, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed == null:
		push_error("DataDB: could not parse %s" % path)
		return fallback
	return parsed


func vehicle(id: String) -> Dictionary:
	return vehicles.get(id, vehicles.values()[0] if not vehicles.is_empty() else {})


func district(id: String) -> Dictionary:
	for d in districts:
		if d.id == id:
			return d
	return {}


## Hotspots that are busy at this game hour (0..24).
func hotspots_at(hour: float, day := -1) -> Array:
	var out := []
	var list := hotspots
	if is_ramzan(day if day >= 0 else GameState.day, hour):
		list = hotspots + Array(ramzan.get("hotspots", []))
	for h in list:
		var a := float(h.get("from", 0))
		var b := float(h.get("to", 0))
		if (a <= b and hour >= a and hour < b) or (a > b and (hour >= a or hour < b)):
			out.append(h)
	return out


static func _in_hours(hour: float, span: Array) -> bool:
	if span.size() < 2:
		return false
	var a := float(span[0])
	var b := float(span[1])
	return (a <= b and hour >= a and hour < b) or (a > b and (hour >= a or hour < b))


## Is this a Ramzan day? The small hours after midnight belong to the
## evening before, so a Ramzan night runs on until sehri.
func is_ramzan(day: int, hour := 12.0) -> bool:
	var days: Array = ramzan.get("days_mod7", [])
	if days.is_empty():
		return false
	var night: Array = ramzan.get("night", [19.0, 3.5])
	var d := day - 1 if hour < float(night[1]) else day
	return float(posmod(d, 7)) in days or posmod(d, 7) in days


## "iftar", "night" or "" for this day and hour.
func ramzan_phase(day: int, hour: float) -> String:
	if not is_ramzan(day, hour):
		return ""
	if _in_hours(hour, ramzan.get("iftar", [])):
		return "iftar"
	if _in_hours(hour, ramzan.get("night", [])):
		return "night"
	return ""
	if _in_hours(hour, ramzan.get("iftar", [])):
		return "iftar"
	if _in_hours(hour, ramzan.get("night", [])):
		# the small hours belong to the night that began the evening before
		if hour < 12.0 and not ((day - 1) % 7 in Array(ramzan.get("days_mod7", []))):
			return ""
		return "night"
	return ""


## The fare multiplier for picking someone up in this district right now.
func hotspot_pay(district_id: String, hour: float) -> float:
	for h in hotspots_at(hour):
		if h.district == district_id:
			return float(h.get("pay", 1.0))
	return 1.0


func rival(id: String) -> Dictionary:
	for rv in rivals:
		if rv.id == id:
			return rv
	return {}


func rivals_of_crew(crew_id: String) -> Array:
	return rivals.filter(func(rv): return rv.crew == crew_id)


func addon(id: String) -> Dictionary:
	for a in addons.get("addons", []):
		if a.id == id:
			return a
	return {}


func livery(id: String) -> Dictionary:
	for l in addons.get("liveries", []):
		if l.id == id:
			return l
	return {}


func paint(id: String) -> Dictionary:
	for p in addons.get("paints", []):
		if p.id == id:
			return p
	return {}
