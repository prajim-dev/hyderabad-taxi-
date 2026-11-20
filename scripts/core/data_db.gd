extends Node
## Loads every JSON data file under res://data once, so gameplay code reads
## cars, parts, rivals, passengers, districts and story beats as plain data.

var vehicles := {}
var upgrades := {}
var rivals := []
var crews := []
var passengers := {}
var districts := []
var services := []
var story := {}
var missions := []
var people := {}                # pedestrian types (data/city/people.json)
var addons := {}                # garage add-ons and paints


func _ready() -> void:
	vehicles = _load("res://data/vehicles/vehicles.json", {})
	upgrades = _load("res://data/upgrades/upgrades.json", {})
	var r: Dictionary = _load("res://data/rivals/rivals.json", {})
	crews = r.get("crews", [])
	rivals = r.get("rivals", [])
	passengers = _load("res://data/passengers/passengers.json", {})
	var c: Dictionary = _load("res://data/city/hyderabad.json", {})
	districts = c.get("districts", [])
	services = c.get("services", [])
	story = _load("res://data/story/story.json", {})
	missions = _load("res://data/missions/missions.json", [])
	people = _load("res://data/city/people.json", {})
	addons = _load("res://data/upgrades/addons.json", {})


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


func paint(id: String) -> Dictionary:
	for p in addons.get("paints", []):
		if p.id == id:
			return p
	return {}
