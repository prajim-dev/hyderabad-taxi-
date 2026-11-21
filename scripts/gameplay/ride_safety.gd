class_name RideSafety
extends RefCounted
## Scores how safely a ride is driven, from 100 down. Passengers pay more
## for a safe ride and tip less (or complain) for a scary one.
##
## What counts, and why it is fair:
## - Speeding over the posted limit (30 Old City and Golconda lanes, 40 streets,
##   60 arterials, 80 expressway and ORR), with a little tolerance.
## - Harsh braking, flooring it, and cornering hard enough to throw people about.
## - Driving on the wrong (right-hand) side, or off the road.
## - Crashes, and hitting potholes or speed breakers fast.
## Clean driving slowly wins back lost points, so one mistake isn't the end.

signal event(kind: String, penalty: float, text: String)

const HARSH_BRAKE := 6.5        # m/s^2, about 0.66 g
const HARSH_ACCEL := 4.5
const HARSH_TURN := 6.0
const COOLDOWN := 2.5

var score := 100.0
var counts := {}                # kind -> how many times it happened
var sensitivity := 1.0          # passenger type x difficulty
var limit := 40                 # current posted limit (km/h)
var over_limit := false
var wrong_side := false
var off_road := false
var calm := 1.0                 # dashboard charm: points come back faster

var _prev_vel := Vector3.ZERO
var _have_prev := false
var _cool := {}
var _speeding_t := 0.0
var _wrong_t := 0.0
var _off_t := 0.0
var _clean_t := 0.0


static func difficulty_scale() -> float:
	return {"easy": 0.6, "medium": 1.0, "hard": 1.4}.get(GameState.difficulty, 1.0)


func setup(passenger_wants: String, comfort_k: float) -> void:
	sensitivity = difficulty_scale() * (0.7 + comfort_k * 0.6)
	if passenger_wants in ["safe", "gentle", "smooth"]:
		sensitivity *= 1.3
	elif passenger_wants in ["cheap", "on_time"]:
		sensitivity *= 0.85


## Call every physics frame while a passenger is aboard. `road` is
## RoadNet.road_info() for the car's position (refreshed a few times a second).
func update(car: Vehicle, road: Dictionary, delta: float) -> void:
	for k in _cool.keys():
		_cool[k] = float(_cool[k]) - delta
	var vel := car.linear_velocity
	if not _have_prev or delta <= 0.0:
		_prev_vel = vel
		_have_prev = true
		return
	var acc := (vel - _prev_vel) / delta
	_prev_vel = vel
	if acc.length() > 40.0:
		return   # a teleport or crash spike, handled elsewhere
	var basis := car.global_transform.basis
	var fwd := -basis.z
	var right := basis.x
	var lon := acc.dot(fwd) * signf(car.speed if absf(car.speed) > 0.5 else 1.0)
	var lat := absf(acc.dot(right))
	var kmh := car.speed_kmh
	var clean := true
	if car.on_ground and kmh > 15.0:
		if lon < -HARSH_BRAKE:
			_hit("brake", 4.0, "Harsh braking")
			clean = false
		elif lon > HARSH_ACCEL and car.nitro:
			_hit("accel", 2.0, "Too much throttle")
			clean = false
		if lat > HARSH_TURN:
			_hit("turn", 3.0, "Cornering too hard")
			clean = false
	# speed limit
	if not road.is_empty():
		limit = int(road.limit)
	over_limit = kmh > limit * 1.1 + 3.0
	if over_limit:
		_speeding_t += delta
		clean = false
		if _speeding_t > 2.0:
			_speeding_t = 0.0
			var big := kmh > limit * 1.4
			_hit("speed", 4.0 if big else 2.0, "Speeding: %d in a %d zone" % [int(kmh), limit], true)
	else:
		_speeding_t = maxf(0.0, _speeding_t - delta)
	# lane discipline: Hyderabad drives on the left
	wrong_side = false
	off_road = false
	if not road.is_empty() and kmh > 12.0:
		var half: float = road.half_width
		if float(road.dist) > half + 1.5 and car.global_position.y < 1.0:
			off_road = true
		else:
			var t: Vector3 = road.tangent
			var heading := signf(Vector3(vel.x, 0, vel.z).dot(t))
			if half >= 4.0 and float(road.side) * heading < -1.2:
				wrong_side = true
	if wrong_side:
		_wrong_t += delta
		clean = false
		if _wrong_t > 1.5:
			_wrong_t = 0.0
			_hit("wrong_side", 3.0, "Keep left!", true)
	else:
		_wrong_t = 0.0
	if off_road:
		_off_t += delta
		clean = false
		if _off_t > 1.0:
			_off_t = 0.0
			_hit("off_road", 3.0, "Off the road", true)
	else:
		_off_t = 0.0
	# clean, legal driving slowly wins back trust
	if clean and kmh > 5.0:
		_clean_t += delta
		if _clean_t > 3.0:
			score = minf(100.0, score + delta * 0.25 * calm)
	else:
		_clean_t = 0.0


func on_crash(strength: float) -> void:
	_hit("crash", clampf(strength * 1.6, 3.0, 25.0), "Crash!", true)


func on_hazard(kind: String, kmh: float) -> void:
	if kind == "pothole" and kmh > 25.0:
		_hit("pothole", clampf((kmh - 20.0) * 0.12, 1.0, 6.0), "Pothole at %d km/h" % int(kmh), true)
	elif kind == "breaker" and kmh > 20.0:
		_hit("breaker", clampf((kmh - 15.0) * 0.18, 2.0, 10.0), "Speed breaker at %d km/h" % int(kmh), true)
	elif kind == "puddle" and kmh > 40.0:
		_hit("puddle", 2.0, "Splashed through a puddle", true)
	elif kind == "cow":
		_hit("cow", clampf(kmh * 0.18, 3.0, 12.0), "Bumped into a cow at %d km/h" % int(kmh), true)
	elif kind == "cart":
		_hit("cart", clampf(kmh * 0.14, 2.0, 9.0), "Clipped a vendor's hand cart", true)
	elif kind == "crowd":
		_hit("crowd", clampf(kmh * 0.2, 4.0, 14.0), "Drove into a procession at %d km/h" % int(kmh), true)
	elif kind == "prop":
		_hit("prop", clampf(kmh * 0.08, 1.5, 6.0), "Knocked over a roadside stall item", true)


## Hitting someone on foot: the worst thing a cabbie can do with a fare aboard.
func on_pedestrian(kmh: float, severe: bool) -> void:
	if severe:
		_hit("pedestrian", clampf(10.0 + kmh * 0.35, 12.0, 35.0), "You hit someone!", true)
	else:
		_hit("pedestrian", 5.0, "Nudged a pedestrian", true)


func _hit(kind: String, penalty: float, text: String, ignore_cool := false) -> void:
	if not ignore_cool and float(_cool.get(kind, 0.0)) > 0.0:
		return
	_cool[kind] = COOLDOWN
	var p := penalty * sensitivity
	score = maxf(0.0, score - p)
	counts[kind] = int(counts.get(kind, 0)) + 1
	_clean_t = 0.0
	event.emit(kind, p, text)


func stars() -> int:
	return stars_for(score)


static func stars_for(s: float) -> int:
	if s >= 90.0:
		return 5
	if s >= 75.0:
		return 4
	if s >= 60.0:
		return 3
	if s >= 40.0:
		return 2
	return 1


## Fare multiplier: a perfect ride earns a 10% safety bonus, a terrible one
## loses up to a quarter (more on Hard).
func fare_multiplier() -> float:
	var low: float = {"easy": 0.85, "medium": 0.75, "hard": 0.6}.get(GameState.difficulty, 0.75)
	return lerpf(low, 1.1, score / 100.0)


## Tip share 0..1: scary rides get almost nothing.
func tip_factor() -> float:
	return pow(score / 100.0, 1.6)


## The worst habit this ride, for the summary card.
func worst() -> String:
	var names := {"speed": "speeding", "brake": "harsh braking", "turn": "hard cornering", "accel": "flooring it",
		"wrong_side": "wrong side of the road", "off_road": "leaving the road", "crash": "crashing",
		"pothole": "potholes", "breaker": "speed breakers", "puddle": "puddles", "pedestrian": "hitting people"}
	var best := ""
	var n := 0
	for k in counts:
		if int(counts[k]) > n:
			n = int(counts[k])
			best = k
	return names.get(best, "")


static func star_text(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(5 - n)
