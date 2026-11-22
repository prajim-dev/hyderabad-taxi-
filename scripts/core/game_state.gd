extends Node
## The whole career in one place. Everything here is saved by SaveSystem.

signal money_changed(cash: int)
signal stats_changed
signal message(text: String, kind: String)
signal story_flag_set(flag: String)

const SAVE_VERSION := 1

var difficulty := "medium"        # easy | medium | hard
var cash := 1500
var reputation := 0              # street cred
var xp := 0
var level := 1
var day := 1
var time_of_day := 8.0           # hours, 0..24
var fuel := 100.0                # percent of tank
var energy := 100.0              # driver energy percent
var condition := 100.0           # car condition 0..100
var current_vehicle := "ambassador_classic"
var owned_vehicles := ["ambassador_classic"]
var installed_parts := {}        # vehicle_id -> {segment: part_id}
var insurance := false
var district := "old_city"
var position := Vector3.ZERO
var rivals_beaten: Array = []
var story_flags: Array = []
var chapter := 0
var fares_completed := 0
var total_earned := 0
var regulars := {}               # regular passenger id -> {rides, day}
var ride_ratings: Array = []     # star ratings of the last 20 rides
var cosmetics := {}             # vehicle_id -> {paint, extras: []}
var police_heat := {}            # district -> heat 0..100
var treat := ""                  # a dish bought for the next passenger
var alert_until := -1.0          # game hour until which chai keeps Sameer sharp
var stats := {"distance_km": 0.0, "races_won": 0, "races_lost": 0, "crashes": 0}

var rank_names := ["Rookie", "Rising Driver", "City Challenger", "Hyderabad Legend"]


func reset_new_game(diff: String) -> void:
	difficulty = diff
	cash = {"easy": 3000, "medium": 1500, "hard": 800}.get(diff, 1500)
	reputation = 0
	xp = 0
	level = 1
	day = 1
	time_of_day = 7.5
	fuel = 70.0
	energy = 90.0
	condition = 100.0
	current_vehicle = "ambassador_classic"
	owned_vehicles = ["ambassador_classic"]
	installed_parts = {}
	insurance = false
	district = "old_city"
	position = Vector3.ZERO
	rivals_beaten = []
	story_flags = []
	chapter = 0
	fares_completed = 0
	total_earned = 0
	regulars = {}
	ride_ratings = []
	cosmetics = {}
	treat = ""
	alert_until = -1.0
	police_heat = {}
	stats = {"distance_km": 0.0, "races_won": 0, "races_lost": 0, "crashes": 0}
	stats_changed.emit()
	money_changed.emit(cash)


func rank() -> String:
	var i := clampi(int(reputation / 250), 0, rank_names.size() - 1)
	return rank_names[i]


func add_cash(amount: int, reason := "") -> void:
	cash += amount
	if amount > 0:
		total_earned += amount
	money_changed.emit(cash)
	if reason != "":
		message.emit(("+₹%d  %s" if amount >= 0 else "−₹%d  %s") % [absi(amount), reason], "money")


func can_afford(amount: int) -> bool:
	return cash >= amount


func spend(amount: int, reason: String) -> bool:
	if cash < amount:
		message.emit("Not enough cash for %s (₹%d)" % [reason, amount], "warn")
		return false
	add_cash(-amount, reason)
	return true


func add_xp(amount: int) -> void:
	xp += amount
	var need := level * 400
	while xp >= need:
		xp -= need
		level += 1
		message.emit("Driver level %d" % level, "level")
		need = level * 400
	stats_changed.emit()


func add_reputation(amount: int, reason := "") -> void:
	reputation = maxi(0, reputation + amount)
	if reason != "":
		message.emit(("+%d street cred  %s" if amount >= 0 else "%d street cred  %s") % [amount, reason], "rep")
	stats_changed.emit()


func set_flag(flag: String) -> void:
	if not story_flags.has(flag):
		story_flags.append(flag)
		story_flag_set.emit(flag)


func has_flag(flag: String) -> bool:
	return story_flags.has(flag)


## Average passenger rating (1 to 5 stars) over the last 20 rides, 5.0 to start.
func driver_rating() -> float:
	if ride_ratings.is_empty():
		return 5.0
	var t := 0.0
	for r in ride_ratings:
		t += float(r)
	return t / ride_ratings.size()


func add_ride_rating(stars: int) -> void:
	ride_ratings.append(stars)
	while ride_ratings.size() > 20:
		ride_ratings.pop_front()
	stats_changed.emit()


func parts_for(vehicle_id: String) -> Dictionary:
	return installed_parts.get(vehicle_id, {})


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION, "difficulty": difficulty, "cash": cash, "reputation": reputation,
		"xp": xp, "level": level, "day": day, "time_of_day": time_of_day, "fuel": fuel,
		"energy": energy, "condition": condition, "current_vehicle": current_vehicle,
		"owned_vehicles": owned_vehicles, "installed_parts": installed_parts, "insurance": insurance,
		"district": district, "position": [position.x, position.y, position.z],
		"rivals_beaten": rivals_beaten, "story_flags": story_flags, "chapter": chapter,
		"fares_completed": fares_completed, "total_earned": total_earned, "regulars": regulars,
		"police_heat": police_heat, "stats": stats, "ride_ratings": ride_ratings, "cosmetics": cosmetics,
		"treat": treat, "alert_until": alert_until,
	}


func from_dict(d: Dictionary) -> void:
	# Older saves keep working: every field falls back to its current value.
	for key in d:
		if key == "position" and d[key] is Array and d[key].size() == 3:
			position = Vector3(d[key][0], d[key][1], d[key][2])
		elif key != "version" and key in self:
			set(key, d[key])
	stats_changed.emit()
	money_changed.emit(cash)


## Add-ons fitted to a car (garage extras), by id.
func addons_for(vehicle_id: String) -> Array:
	return cosmetics.get(vehicle_id, {}).get("extras", [])


func has_addon(id: String) -> bool:
	return id in addons_for(current_vehicle)


## Sum of a bonus field over the current car's add-ons (tip, comfort, calm...).
func addon_sum(key: String) -> float:
	var t := 0.0
	for id in addons_for(current_vehicle):
		t += float(DataDB.addon(id).get(key, 0.0))
	return t


func livery_for(vehicle_id: String) -> String:
	return String(cosmetics.get(vehicle_id, {}).get("livery", "none"))


func paint_for(vehicle_id: String) -> String:
	return String(cosmetics.get(vehicle_id, {}).get("paint", ""))
