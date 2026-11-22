class_name FlowState
extends Node
## "Flow": the dreamlike state a driver slips into when the taxi has been
## moving fast and clean for a while. Speed, drifts, near misses and the
## nitro fill a meter; when it is full the world softens into a dream (colour
## fringes, a glow round the lights, a violet and rose-gold grade, longer
## rainbow light trails and a slightly wider view). Slowing right down or a
## real crash breaks it.
##
## It is a look and a feeling only: pay, safety and physics never change.

signal changed(active: bool)

const SPEED_FROM := 55.0       # km/h where the meter starts to fill
const BREAK_CRASH := 5.0       # impact (m/s change) that ends the flow
const END_AT := 0.3            # the flow ends when the meter falls under this

var car: Vehicle
var rush: RushMode
var meter := 0.0               # 0..1
var active := false
var k := 0.0                   # smoothed look strength, 0..1
var entered := 0               # times the flow began (for tests)
var enabled := true


func setup(taxi: Vehicle, rush_mode: RushMode) -> void:
	car = taxi
	rush = rush_mode
	car.crashed.connect(_on_crash)
	if rush:
		rush.near_miss.connect(func(_c: int, _kind: String): feed(0.12))


func feed(amount: float) -> void:
	if not enabled:
		return
	meter = clampf(meter + amount, 0.0, 1.0)


func _on_crash(strength: float, _other: Node) -> void:
	if strength < BREAK_CRASH:
		return
	meter *= 0.3
	if active:
		_set_active(false)


func _process(delta: float) -> void:
	if car == null or not is_instance_valid(car):
		return
	if not enabled:
		meter = 0.0
		if active:
			_set_active(false)
	else:
		step(delta)
	k = move_toward(k, 1.0 if active else 0.0, delta * (0.8 if active else 1.6))


## One tick of the meter (separate so tests can drive it).
func step(delta: float) -> void:
	var kmh := car.speed_kmh
	var gain := 0.0
	if kmh > SPEED_FROM:
		gain += 0.05 * clampf((kmh - SPEED_FROM) / 60.0, 0.0, 1.5)
	if car.drifting and kmh > 30.0:
		gain += 0.14
	if car.nitro and car.nitro_charge > 0.0 and car.throttle > 0.1:
		gain += 0.04
	var loss := 0.0
	if kmh < 30.0:
		loss = 0.25
	elif kmh < SPEED_FROM:
		loss = 0.04
	if active:
		loss += 0.02   # the dream wears off unless you keep it going
	meter = clampf(meter + (gain - loss) * delta, 0.0, 1.0)
	if not active and meter >= 1.0:
		_set_active(true)
	elif active and meter < END_AT:
		_set_active(false)


func _set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	if on:
		entered += 1
		Audio.play("chime", -8.0, 0.75)
	changed.emit(on)
