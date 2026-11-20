class_name RushMode
extends Node
## "Rush mode": the superpowers Sameer's taxi gets in story pickup runs and
## rival races, so the car can be thrown through Hyderabad traffic the way a
## real cabbie threads a gap between a bus and an auto.
##
## While active:
## - Grip x1.3 and sharper steering at speed, so the taxi can weave.
## - Nitro recharges six times faster, and every near miss tops it up.
## - Near misses chain into a combo (the thrill of Indian traffic): pass within
##   a whisker of a bus, truck or auto at speed and the combo climbs. Combos pay
##   street cred and cash when the run ends.
## - Traffic ahead squeezes to the kerb and slows, as if it heard you coming.
## - On story runs, people on foot always manage to leap clear.
## - A golden edge glow and a wider camera sell the speed.

signal changed(active: bool, reason: String)
signal near_miss(combo: int, kind: String)

var player: Vehicle
var traffic: TrafficManager
var peds: PedestrianManager
var active := false
var reason := ""
var combo := 0
var best_combo := 0
var total_misses := 0
var _combo_t := 0.0
var _seen := {}                 # instance id -> time of last near miss

const GRIP := 1.3
const STEER := 1.35
const NITRO_REGEN := 6.0
const COMBO_WINDOW := 3.5
const MISS_DIST := 3.4


func setup(p: Vehicle, t: TrafficManager, pm: PedestrianManager) -> void:
	player = p
	traffic = t
	peds = pm


func start(why: String) -> void:
	if active:
		reason = why
		return
	active = true
	reason = why
	combo = 0
	best_combo = 0
	total_misses = 0
	_apply(true)
	Audio.play("whoosh", 0.0, 0.8)
	changed.emit(true, why)


## Ends the run; returns {best, misses} so the caller can pay the bonus.
func stop() -> Dictionary:
	if not active:
		return {}
	active = false
	_apply(false)
	changed.emit(false, reason)
	return {"best": best_combo, "misses": total_misses}


func _apply(on: bool) -> void:
	if player == null:
		return
	player.grip_boost = GRIP if on else 1.0
	player.steer_boost = STEER if on else 1.0
	player.nitro_regen = NITRO_REGEN if on else 1.0
	TrafficCar.make_way_for = player if on else null
	if peds:
		# story runs keep people safe; races keep the paint-splat chaos
		peds.always_dodge = on and reason != "Race"


func _physics_process(delta: float) -> void:
	if not active or player == null or traffic == null:
		return
	if combo > 0:
		_combo_t -= delta
		if _combo_t <= 0.0:
			combo = 0
	if player.speed_kmh < 45.0:
		return
	var now := Time.get_ticks_msec()
	var p := player.global_position
	var v := player.linear_velocity
	for c in traffic._cars:
		if not is_instance_valid(c):
			continue
		var d := c.global_position - p
		d.y = 0
		# side-by-side and very close, at a real speed difference, without touching
		if d.length() > MISS_DIST + 2.0:
			continue
		var rel := (v - c.linear_velocity).length()
		if rel < 8.0:
			continue
		var id := c.get_instance_id()
		if now - int(_seen.get(id, 0)) < 2500:
			continue
		var side := absf(d.dot(player.global_transform.basis.x))
		var along := absf(d.dot(player.global_transform.basis.z))
		if side < MISS_DIST and along < 4.0 and _contacts_clear(c):
			_seen[id] = now
			combo += 1
			total_misses += 1
			best_combo = maxi(best_combo, combo)
			_combo_t = COMBO_WINDOW
			player.nitro_charge = minf(1.0, player.nitro_charge + 0.2)
			Audio.play_at("whoosh", player, -2.0, 1.0 + combo * 0.05)
			near_miss.emit(combo, c.kind)


func _contacts_clear(c: Node) -> bool:
	return not player.get_colliding_bodies().has(c)


## Rewards for a finished run: street cred and a little cash for daring driving.
static func bonus(result: Dictionary) -> Dictionary:
	var best := int(result.get("best", 0))
	var misses := int(result.get("misses", 0))
	return {"cred": mini(5, best / 3), "cash": misses * 40 + best * 60}
