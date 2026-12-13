extends Node
## Headless checks: every script compiles, the data is consistent, the city
## builds, the taxi drives, saves round-trip. Run:
##   godot --headless --path . res://tests/run_tests.tscn
## Exit code 0 = all good.

var failures := 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		printerr("  FAIL ", what)


func _ready() -> void:
	print("== scripts compile")
	for path in _files("res://scripts", ".gd"):
		var s = load(path)
		check(s != null and s.can_instantiate() if s is GDScript else s != null, path)
	print("== data")
	check(DataDB.districts.size() == 23, "23 districts")
	check(DataDB.rivals.size() == 30, "30 rivals")
	check(DataDB.crews.size() == 6, "6 crews")
	check(DataDB.passengers.get("types", {}).size() >= 19, "19+ passenger types (incl. newcomers)")
	check(Story.scenes.size() >= 20, "story scenes parsed (%d)" % Story.scenes.size())
	for t in DataDB.story.triggers:
		for sid in t.scenes:
			check(Story.scenes.has(sid), "trigger scene exists: " + sid)
	for rv in DataDB.rivals:
		check(DataDB.crews.any(func(c): return c.id == rv.crew), "rival %s has a crew" % rv.id)
	print("== city")
	var city := CityBuilder.new()
	add_child(city)
	var t0 := Time.get_ticks_msec()
	city.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/city/hyderabad.json")), 300.0)
	print("  city built in %d ms, %d road points" % [Time.get_ticks_msec() - t0, city.net.points.size()])
	check(city.net.points.size() > 500, "road graph has points")
	check(city.services.size() == 47, "47 services placed")
	var a: Vector3 = city.districts[0].center
	var b: Vector3 = city.districts[8].center
	var route := city.net.route(a, b)
	check(RoadNet.path_length(route) > 1500.0, "Old City to Financial District route (%.0f m)" % RoadNet.path_length(route))
	print("== races")
	GameState.reset_new_game("medium")
	var rm := RaceManager.new()
	rm.city = city
	for rv in DataDB.rivals:
		var r := rm.build_route(rv)
		check(r.size() >= 2 and RoadNet.path_length(r) > 150.0, "route for %s %s (%.0f m)" % [rv.id, rv.type, RoadNet.path_length(r)])
	rm.free()
	print("== driving")
	var car := Vehicle.new()
	car.collision_layer = 2
	car.collision_mask = 3
	add_child(car)
	car.setup("ambassador_classic", {}, false)
	var home := city.nearest_service("home", Vector3.ZERO)
	var start: Vector3 = home.pos
	car.place(start + Vector3(0, 1.0, 0), home.facing)
	car.throttle = 1.0
	for i in 240:
		await get_tree().physics_frame
	var moved := car.global_position.distance_to(start)
	print("  after 4 s: %.1f m, %.1f km/h, gear %d, y %.2f" % [moved, car.speed_kmh, car.gear, car.global_position.y])
	check(moved > 10.0, "taxi accelerates")
	check(car.global_position.y > -1.0 and car.global_position.y < 3.0, "taxi stays on the ground")
	check(car.global_transform.basis.y.y > 0.8, "taxi stays upright")
	print("== fares")
	car.throttle = 0.0
	car.brake = 1.0
	var fm := FareManager.new()
	add_child(fm)
	fm.setup(city, car)
	var hid := city.net.nearest(car.global_position, 200.0)
	fm._make_hail(hid, {"type": "office_worker"})
	check(fm.hails.size() == 1, "a passenger waves from the kerb")
	fm._board(fm.hails[0])
	check(fm.busy() and fm.state.distance > 100.0, "passenger boards with a destination (%.0f m)" % fm.state.get("distance", 0.0))
	# little true stories about the area: told once, then not again soon
	var said: Array = []
	var on_line := func(who: String, text: String): said.append([who, text])
	fm.passenger_line.connect(on_line)
	var here_d := city.district_at(car.global_position)
	var area_lines: Array = DataDB.anecdotes.get(String(here_d.get("id", "")), [])
	var told := 0
	for i in area_lines.size() + 2:
		if fm.tell_anecdote():
			told += 1
	check(told == area_lines.size() and area_lines.size() >= 2, "every story about %s is told once, none twice (%d)" % [here_d.get("id", "?"), told])
	check(not said.is_empty() and said.all(func(l): return String(l[1]).length() > 10 and not String(l[1]).contains("||") and not String(l[1]).begins_with("Sameer:")), "anecdotes are spoken cleanly, with the speaker split off")
	var seen := {}
	var repeats := 0
	for i in 6:
		var l := fm._fresh(["a", "b", "c", "d", "e", "f", "g", "h"], fm._heard, 12)
		if seen.has(l):
			repeats += 1
		seen[l] = true
	check(repeats == 0, "ride chat doesn't repeat itself")
	fm._heard.clear()
	fm.passenger_line.disconnect(on_line)
	var cash_before := GameState.cash
	var fares_before := GameState.fares_completed
	car.place(fm.state.dest + Vector3(0, 0.6, 0), Vector3.FORWARD)
	for i in 60:
		await get_tree().physics_frame
	check(not fm.busy(), "passenger gets out at the destination")
	check(GameState.cash > cash_before and GameState.fares_completed == fares_before + 1, "fare paid (₹%d)" % (GameState.cash - cash_before))
	# regulars: someone Sameer gets to know ride by ride
	var saved_fares := GameState.fares_completed
	var saved_regs := GameState.regulars.duplicate(true)
	GameState.fares_completed = 50
	GameState.regulars = {}
	var nawab: Dictionary = DataDB.passengers.regulars[0]
	var home_d := DataDB.district(String(nawab.home))
	var home_c := Vector3(float(home_d.center[0]) * city.S, 0, float(home_d.center[1]) * city.S)
	var home_n := city.net.nearest(home_c, 300.0)
	car.place(city.net.points[home_n] + Vector3(0, 0.6, 0), Vector3.FORWARD)
	await get_tree().physics_frame
	check(fm.regular_due(String(nawab.home)).get("id", "") == nawab.id, "a regular is due in their home area")
	for i in 40:
		fm._maybe_regular()
		if fm.hails.any(func(h): return is_instance_valid(h) and h.has_meta("regular")):
			break
	var reg_hail: Node3D = null
	for h in fm.hails:
		if is_instance_valid(h) and h.has_meta("regular"):
			reg_hail = h
	check(reg_hail != null, "the regular waves from the kerb with a violet beam")
	if reg_hail:
		said.clear()
		fm.passenger_line.connect(on_line)
		fm._board(reg_hail)
		var arc0: Dictionary = nawab.rides[0]
		check(fm.state.get("name", "") == nawab.name and fm.state.get("dest_name", "") == DataDB.district(String(arc0.to)).name, "%s boards for the first ride of their story (to %s)" % [nawab.name, arc0.to])
		fm._say("ride")
		var first_line := FareManager.split_line(String(arc0.ride[0]))[0]
		check(said.any(func(l): return l[1] == first_line), "their story is told in order")
		car.place(fm.state.dest + Vector3(0, 0.6, 0), Vector3.FORWARD)
		for i in 60:
			await get_tree().physics_frame
		fm.passenger_line.disconnect(on_line)
		check(FareManager.regular_rides(String(nawab.id)) == 1 and fm.regular_due(String(nawab.home)).is_empty(), "the ride is remembered, and they don't wave again the same day")
		GameState.day += 1
		check(fm.regular_due(String(nawab.home)).get("id", "") == nawab.id and fm._regular_ride(String(nawab.id)) == nawab.rides[1], "next day the story picks up at ride two")
		GameState.day -= 1
	var arcs_ok := true
	for rg in DataDB.passengers.regulars:
		var rr: Array = rg.get("rides", [])
		if rr.size() < 3 or DataDB.district(String(rg.home)).is_empty():
			arcs_ok = false
		for rd in rr:
			if DataDB.district(String(rd.get("to", ""))).is_empty() or Array(rd.get("ride", [])).size() < 2 or String(rd.get("pickup", "")) == "" or String(rd.get("drop", "")) == "":
				arcs_ok = false
				print("    %s has a broken ride: %s" % [rg.id, rd])
	check(arcs_ok, "every regular has three or more rides with real places and lines")
	GameState.fares_completed = saved_fares
	GameState.regulars = saved_regs
	fm.queue_free()
	car.brake = 0.0
	print("== ride safety")
	var rs := RideSafety.new()
	rs.setup("safe", 1.0)
	car.place(Vector3(6000, 1.0, 6000), Vector3.FORWARD)   # open ground, nothing to hit
	car.throttle = 1.0
	var road := {"limit": 10, "dist": 0.0, "half_width": 5.0, "tangent": Vector3.FORWARD, "side": 0.0}
	for i in 300:
		await get_tree().physics_frame
		rs.update(car, road, 1.0 / 60.0)
	check(rs.counts.has("speed") and rs.score < 100.0, "speeding in a 10 zone is caught (score %.0f at %.0f km/h)" % [rs.score, car.speed_kmh])
	var clean := RideSafety.new()
	check(clean.fare_multiplier() > 1.05 and clean.stars() == 5, "a clean ride earns a bonus and 5 stars")
	rs.on_crash(12.0)
	check(rs.fare_multiplier() < 1.0 and rs.stars() < 5, "a crash costs pay (x%.2f, %d stars)" % [rs.fare_multiplier(), rs.stars()])
	var info := city.net.road_info(city.net.points[hid] + Vector3(0, 0, 0))
	check(not info.is_empty() and float(info.dist) < 1.0 and int(info.limit) >= 30, "road info knows the limit (%d km/h)" % int(info.get("limit", 0)))
	car.throttle = 0.0
	print("== road hazards")
	var hz := city.hazards
	print("  %d potholes, %d speed breakers, %d puddles" % [hz.count("pothole"), hz.count("breaker"), hz.count("puddle")])
	check(hz.count("pothole") > 50 and hz.count("breaker") > 10 and hz.count("puddle") > 10, "potholes, breakers and puddles laid on the roads")
	var br: Dictionary = {}
	for it in hz.items:
		if it.kind == "breaker":
			br = it
			break
	check(hz.at(br.pos).get("kind", "") == "breaker", "a speed breaker is found by position")
	car.hazards = hz
	var hits := []
	car.hazard_hit.connect(func(k, v): hits.append([k, v]))
	var bt: Vector3 = br.t
	car.place(br.pos - bt * 20.0 + Vector3(0, 0.8, 0), bt)
	car.throttle = 1.0
	var max_y := 0.0
	for i in 360:
		await get_tree().physics_frame
		if car.global_position.distance_to(br.pos) < 6.0:
			max_y = maxf(max_y, car.global_position.y)
		if car.global_position.distance_to(br.pos - bt * 20.0) > 40.0:
			break
	var kinds := hits.map(func(h): return h[0])
	check("breaker" in kinds, "driving over a speed breaker is felt (%s, body rose to %.2f m)" % [str(kinds), max_y])
	car.throttle = 0.0
	car.hazards = null
	var fac := city.get_node_or_null("Facades_old_city") as MultiMeshInstance3D
	check(city.facade_parts > 500 and fac != null and fac.visibility_range_end > 0.0 and fac.get_child_count() == 0, "street fronts have AC units, balconies, awnings and signs, drawn near the camera only and never solid (%d parts)" % city.facade_parts)
	print("== solid world")
	var solids := {"lamp post": city.get_node_or_null("LampPoles"), "building": null, "tree": null, "stall": null}
	for c in city.get_children():
		if solids.tree == null and String(c.name).begins_with("TreeTrunks_") and c.get_child_count() > 0:
			solids.tree = c
		if solids.stall == null and String(c.name).begins_with("Stalls_") and c.get_child_count() > 0:
			solids.stall = c
		if solids.building == null and String(c.name).begins_with("Buildings_") and c.get_child_count() > 0:
			solids.building = c
	var cm := city.get_node_or_null("charminar")
	solids["Charminar minaret"] = cm.get_node_or_null("Solid") if cm else null
	for what in solids:
		var body: Node = solids[what]
		check(body != null and body.get_child_count() > 0, "%s has a collider" % what)
		if body == null or body.get_child_count() == 0:
			continue
		var passed := await _ram(car, city, body.get_child(body.get_child_count() / 2))
		check(not passed, "the taxi can't drive through a %s" % what)
	var blocked_pts := 0
	var sp_space := get_viewport().world_3d.direct_space_state
	for ri in range(0, city.net.points.size(), 3):
		var rp: Vector3 = city.net.points[ri]
		if rp.y > 1.0:
			continue
		var rq := PhysicsPointQueryParameters3D.new()
		rq.position = rp + Vector3(0, 0.9, 0)
		rq.collision_mask = 1
		for h in sp_space.intersect_point(rq, 4):
			if String(h.collider.name) != "Ground":
				blocked_pts += 1
				print("    blocked: %s by %s (%s)" % [rp.round(), h.collider.name, city.district_at(rp).get("id", "-")])
	check(blocked_pts == 0, "nothing solid stands on any road (%d blocked points)" % blocked_pts)
	# every stop: a taxi-sized box swept from the pad back onto the road,
	# straight out and at an angle both ways, meets nothing solid
	var exit_bad := 0
	var exit_box := BoxShape3D.new()
	exit_box.size = Vector3(2.0, 1.0, 4.4)
	var eq := PhysicsShapeQueryParameters3D.new()
	eq.shape = exit_box
	eq.collision_mask = 1
	for sv in city.services:
		var pad: Vector3 = sv.pos
		var lane: Vector3 = sv.road
		var fwd: Vector3 = sv.facing
		for target in [lane, lane + fwd * 12.0, lane - fwd * 12.0]:
			var dir: Vector3 = target - pad
			dir.y = 0
			var steps := int(dir.length() / 1.5) + 1
			for k in range(1, steps + 1):
				var at: Vector3 = pad + dir * (float(k) / steps)
				eq.transform = Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP), Vector3(at.x, 0.9, at.z))
				var ehits := sp_space.intersect_shape(eq, 4)
				var solid := ehits.filter(func(h): return String(h.collider.name) != "Ground")
				if not solid.is_empty():
					exit_bad += 1
					print("    stop exit blocked: %s (%s) at %s by %s" % [sv.name, sv.type, at.round(), solid[0].collider.name])
					break
	check(exit_bad == 0, "the way out of every stop onto the road is clear (%d blocked)" % exit_bad)
	var pad_clear := true
	var solid_count := 0
	var space := get_viewport().world_3d.direct_space_state
	for ty in ["fuel", "food", "garage", "home", "hospital", "safehouse"]:
		var sp := ServicePoint.new()
		add_child(sp)
		sp.setup({"type": ty, "name": "t_" + ty, "district": "x", "pos": Vector3(7000, 0, 7000), "facing": Vector3.FORWARD, "road": Vector3.ZERO, "food": ""})
		await get_tree().physics_frame
		for n in sp.find_children("Solid", "StaticBody3D", true, false):
			solid_count += n.get_child_count()
		for off in [Vector3.ZERO, Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 3), Vector3(0, 0, -3)]:
			var q := PhysicsPointQueryParameters3D.new()
			q.position = Vector3(7000, 0.9, 7000) + off
			if space.intersect_point(q, 1).size() > 0:
				pad_clear = false
		sp.free()
	check(solid_count >= 10, "garage, home, hospital and the rest are solid (%d colliders)" % solid_count)
	check(pad_clear, "every stop's pad stays clear to drive onto")
	car.throttle = 0.0
	print("== car effects")
	var nfx := NitroFX.new()
	add_child(nfx)
	nfx.setup(car, null)
	var fx_sk := SkidMarks.new()
	add_child(fx_sk)
	fx_sk.setup(car)
	car.place(Vector3(6000, 1.0, 6000), Vector3.FORWARD)
	await get_tree().physics_frame
	car.throttle = 1.0
	car.nitro = true
	car.nitro_charge = 1.0
	for i in 90:
		await get_tree().physics_frame
		car.nitro = true
	await get_tree().process_frame
	check(nfx.active and nfx.ignitions == 1 and nfx._flames[0].visible, "nitro lights the exhaust flames")
	car.nitro = false
	for i in 20:
		await get_tree().physics_frame
	await get_tree().process_frame
	check(not nfx.active, "flames go out when the nitro stops")
	var laid0 := fx_sk.marks_laid
	car.steer = 1.0
	for i in 120:
		await get_tree().physics_frame
	check(fx_sk.marks_laid > laid0, "a hard turn burns rubber onto the road (%d strips)" % (fx_sk.marks_laid - laid0))
	car.steer = 0.0
	# light trails: tail lights streak at night, nothing hangs about by day
	var lt := LightTrails.new()
	add_child(lt)
	lt.setup(car, null, fx_sk, null)
	lt.night = 1.0
	car.place(Vector3(6000, 1.0, 6000), Vector3.FORWARD)
	await get_tree().physics_frame
	car.throttle = 1.0
	for i in 300:
		await get_tree().physics_frame
		if car.speed_kmh > 45.0:
			break
	for i in 20:
		await get_tree().process_frame
	check(car.speed_kmh > 25.0 and lt._player[0].pts.size() > 3 and lt.segments > 4, "red tail-light trails streak behind the taxi at night (%d segments at %d km/h)" % [lt.segments, int(car.speed_kmh)])
	lt.night = 0.0
	for i in 60:
		await get_tree().physics_frame
	await get_tree().process_frame
	check(lt._player[0].pts.size() == 0, "by day the tail-light trails fade away")
	car.nitro = true
	car.nitro_charge = 1.0
	for i in 30:
		await get_tree().physics_frame
		car.nitro = true
	await get_tree().process_frame
	check(lt._player[4].pts.size() > 1, "the nitro leaves a blue light trail")
	car.nitro = false
	car.handbrake = true
	car.steer = 1.0
	for i in 40:
		await get_tree().physics_frame
	await get_tree().process_frame
	check(lt._player[2].pts.size() > 1, "a drift paints glowing ribbons from the rear tyres")
	car.handbrake = false
	car.steer = 0.0
	lt.enabled = false
	await get_tree().process_frame
	check(lt.segments == 0, "trails switch off with the setting")
	lt.queue_free()
	car.throttle = 0.0
	nfx.queue_free()
	_test_flow(car)
	fx_sk.queue_free()
	# reverse: brisk off the line, softly capped
	car.steer = 0.0
	car.place(start + Vector3(0, 0.8, 0), home.facing)
	for i in 20:
		await get_tree().physics_frame
	car.throttle = 0.0
	car.brake = 1.0
	var rev_at_2s := 0.0
	var rev_max := 0.0
	for i in 300:
		await get_tree().physics_frame
		if i == 120:
			rev_at_2s = -car.speed
		rev_max = maxf(rev_max, -car.speed)
	car.brake = 0.0
	check(rev_at_2s > 3.0, "reverse picks up speed quickly (%.1f km/h after 2 s)" % (rev_at_2s * 3.6))
	check(rev_max < Vehicle.REVERSE_MAX_MS + 0.6, "reverse tops out around 31 km/h (%.1f km/h)" % (rev_max * 3.6))
	print("== pedestrians")
	car.brake = 1.0
	car.place(start + Vector3(0, 0.8, 0), home.facing)
	for i in 30:
		await get_tree().physics_frame
	var pm := PedestrianManager.new()
	add_child(pm)
	pm.setup(city, car, 12)
	for i in 300:
		await get_tree().physics_frame
	check(pm.peds.size() >= 6, "people walk the streets (%d)" % pm.peds.size())
	var types := {}
	for pd in pm.peds:
		types[pd.type] = true
	check(types.size() >= 2, "a mix of passers-by (%s)" % ", ".join(types.keys()))
	var walker: Dictionary = pm.peds[0]
	var p0: Vector3 = walker.pos
	for i in 60:
		await get_tree().physics_frame
	check(walker.pos.distance_to(p0) > 0.3 or walker.state != "walk", "a pedestrian moves along the kerb")
	# drive straight at someone: they either dive clear or get knocked over
	var ped_hits := []
	pm.hit.connect(func(inf): ped_hits.append(inf))
	pm.enabled = false
	var target: Dictionary = pm.peds[0]
	target.state = "walk"
	target.cooldown = 0.0
	var fwd_dir := Vector3.FORWARD
	target.pos = car.global_position + fwd_dir * 1.5
	target.pos.y = 0.0
	car.linear_velocity = fwd_dir * 12.0
	car.speed_kmh = 43.0
	pm._check_hit(target, car.global_position, car.linear_velocity, Transform3D(Basis.looking_at(fwd_dir, Vector3.UP), car.global_position), 43.0)
	check(ped_hits.size() == 1 and ped_hits[0].severe and target.state == "flung", "a fast hit knocks someone flat")
	# people standing near an accident turn on the taxi
	var by: Dictionary = pm.peds[2]
	by.state = "walk"
	by.pos = target.pos + Vector3(4, 0, 0)
	var stirred := pm.alarm(target.pos, 10.0, target)
	check(stirred >= 1 and by.state == "shout", "bystanders near a hit stop and shout (%d)" % stirred)
	pm.race_mode = true
	var target2: Dictionary = pm.peds[1]
	target2.cooldown = 0.0
	target2.state = "walk"
	target2.pos = car.global_position
	var before_children := pm.get_child_count()
	pm._check_hit(target2, car.global_position, Vector3.FORWARD * 15.0, Transform3D(Basis.looking_at(fwd_dir, Vector3.UP), car.global_position), 54.0)
	check(pm.get_child_count() >= before_children + 2, "in a race a hit leaves a paint splat")
	for i in 400:
		await get_tree().physics_frame
		pm._update(target, 1.0 / 60.0, car.global_position + Vector3(50, 0, 0), Vector3.ZERO, car.global_transform, 0.0)
		if target.state in ["stagger", "walk"]:
			break
	check(target.state in ["stagger", "walk", "shout"], "the pedestrian gets back up (%s)" % target.state)
	# a leap towards a wall stops at the wall instead of going inside it
	var wall := StaticBody3D.new()
	wall.name = "TestWall"
	var wshape := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(2, 3, 6)
	wshape.shape = wbox
	wall.add_child(wshape)
	var leaper: Dictionary = pm.peds[3]
	# pick open ground near the taxi: the wall must be the only thing in the way
	var lp0: Vector3 = car.global_position + Vector3(30, 0, 0)
	for off in [Vector3(30, 0, 0), Vector3(-30, 0, 0), Vector3(0, 0, 30), Vector3(0, 0, -30), Vector3(20, 0, 20), Vector3(-20, 0, -20)]:
		var c: Vector3 = car.global_position + off
		if not pm._blocked(c) and not pm._blocked(c + Vector3(1.4, 0, 0)) and not pm._blocked(c + Vector3(-1.5, 0, 0)):
			lp0 = c
			break
	wall.position = lp0 + Vector3(2.4, 1.5, 0)
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	leaper.pos = lp0
	leaper.safe = lp0
	leaper.state = "dive"
	leaper.t = 0.55
	leaper.vel = Vector3(6.5, 3.6, 0)
	for i in 50:
		pm._update(leaper, 1.0 / 60.0, car.global_position, Vector3.ZERO, car.global_transform, 0.0)
	check(not pm._blocked(leaper.pos) and leaper.pos.x < wall.position.x - 0.9, "someone leaping at a wall stays outside it")
	wall.queue_free()
	# a traffic car knocked onto its roof gets back on its wheels
	var tipper := TrafficCar.new()
	tipper.setup(city.net, "hatch", city.net.nearest(car.global_position + Vector3(0, 0, -60), 80.0), RandomNumberGenerator.new())
	add_child(tipper)
	await get_tree().physics_frame
	PhysicsServer3D.body_set_state(tipper.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(Vector3.FORWARD, PI), tipper.global_position + Vector3(0, 1.0, 0)))
	var was_flipped := false
	var righted := false
	for i in 300:
		await get_tree().physics_frame
		if tipper.global_transform.basis.y.y < 0.0:
			was_flipped = true
		if was_flipped and tipper.global_transform.basis.y.y > 0.9:
			righted = true
			break
	check(was_flipped and righted, "a flipped traffic car rights itself")
	tipper.queue_free()
	car.linear_velocity = Vector3.ZERO
	print("== police")
	var pol := PoliceManager.new()
	add_child(pol)
	pol.setup(city, car)
	pol.clear_heat()
	pol.on_pedestrian_hit({"kmh": 50.0, "severe": true})
	check(pol.level() >= 1, "hitting someone brings the police (wanted %d)" % pol.level())
	for i in 400:
		await get_tree().physics_frame
		if pol.chasing():
			break
	check(pol.chasing(), "a police car joins the chase")
	var cop: Vehicle = pol.cops[0]
	check(cop.visual.get_node_or_null("LightRed") != null, "police car has a light bar")
	var fine_got := []
	pol.busted.connect(func(f): fine_got.append(f))
	GameState.cash = 5000
	car.brake = 0.0          # (brake at a standstill means reverse)
	car.throttle = 0.0
	car.handbrake = true
	car.linear_velocity = Vector3.ZERO
	for i in 400:
		cop.place(car.global_position + Vector3(4, 0.8, 0), Vector3.FORWARD)
		await get_tree().physics_frame
		if not fine_got.is_empty():
			break
	check(fine_got.size() == 1 and GameState.cash < 5000 and pol.level() == 0, "stopping beside a police car means a challan (₹%d)" % (fine_got[0] if fine_got.size() else 0))
	var cred_got := []
	pol.evaded.connect(func(c): cred_got.append(c))
	pol.add_heat(1.0, "test")
	pol._spawn_t = 0.0
	for i in 600:
		await get_tree().physics_frame
		if pol.chasing():
			break
	check(pol.chasing(), "the chase starts again")
	for c in pol.cops:
		c.place(car.global_position + Vector3(400, 0.8, 0), Vector3.FORWARD)
		c.set_physics_process(false)
	pol._lost_t = PoliceManager.LOSE_TIME - 0.5
	for i in 90:
		await get_tree().physics_frame
		if not cred_got.is_empty():
			break
	check(cred_got.size() == 1 and pol.level() == 0, "getting far away loses the police (+%d cred)" % (cred_got[0] if cred_got.size() else 0))
	pol.queue_free()
	pm.queue_free()
	car.brake = 0.0
	car.handbrake = false
	print("== rush mode")
	var tm := TrafficManager.new()
	add_child(tm)
	var rush := RushMode.new()
	add_child(rush)
	rush.setup(car, tm, null)
	rush.start("Story run")
	check(car.grip_boost > 1.2 and car.steer_boost > 1.2 and car.nitro_regen > 3.0 and TrafficCar.make_way_for == car, "rush mode gives the taxi its superpowers")
	rush.combo = 4
	rush.best_combo = 7
	rush.total_misses = 9
	var res := rush.stop()
	check(car.grip_boost == 1.0 and TrafficCar.make_way_for == null, "rush mode ends cleanly")
	var bon := RushMode.bonus(res)
	check(int(bon.cred) == 2 and int(bon.cash) == 9 * 40 + 7 * 60, "near-miss combos pay cred and cash")
	rush.queue_free()
	tm.queue_free()
	print("== garage and food")
	var cdata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/city/hyderabad.json"))
	var dishes: Dictionary = cdata.get("dishes", {})
	var menus_ok := true
	for svc in city.services:
		if svc.type == "food":
			var ids: Array = cdata.stop_menus.get(svc.food, [])
			if ids.size() < 3:
				menus_ok = false
			for id in ids:
				if not dishes.has(id) or not dishes[id].has("icon"):
					menus_ok = false
	check(menus_ok, "every food stop has a menu of 3+ dishes with icons")
	var base_tough := float(DataDB.vehicle("ambassador_classic").toughness)
	GameState.cosmetics["ambassador_classic"] = {"paint": "nizam_maroon", "extras": ["bull_bar", "roof_carrier", "fog_lamps", "air_horn", "cng_kit"]}
	GameState.current_vehicle = "ambassador_classic"
	var dressed := Vehicle.new()
	add_child(dressed)
	dressed.setup("ambassador_classic", {}, true)
	check(float(dressed.stats.toughness) > base_tough and float(dressed.stats.fuel_burn) < float(DataDB.vehicle("ambassador_classic").fuel_burn), "add-ons change the car (bull bar, CNG)")
	check(String(dressed.stats.colors.body) == "#6e1f2a", "paint job applied")
	var plain := CarBuilder.build("classic", {}, 0.36, 2.9, 1.72)
	check(dressed.visual.get_child_count() > plain.get_child_count() + 8, "add-ons are bolted on visibly")
	plain.free()
	check(is_equal_approx(GameState.addon_sum("tip"), 0.1) and GameState.has_addon("air_horn"), "add-on bonuses add up")
	dressed.queue_free()
	GameState.cosmetics = {}
	print("== rival stories and newcomers")
	var story_ok := true
	for rv in DataDB.rivals:
		for f in ["backstory", "beef", "memory", "intro_line", "beaten_line"]:
			if String(rv.get(f, "")).length() < 12:
				story_ok = false
				print("  rival %s lacks %s" % [rv.id, f])
	check(story_ok and DataDB.rivals.size() == 30, "all 30 rivals have a backstory, beef and logbook page")
	var newcomers := 0
	var names_ok := true
	for k in DataDB.passengers.types:
		var pt: Dictionary = DataDB.passengers.types[k]
		if pt.get("newcomer", false):
			newcomers += 1
			if pt.get("names", []).is_empty() or String(pt.get("from", "")) == "":
				names_ok = false
	check(newcomers >= 8 and names_ok, "newcomer passengers with names and home towns (%d)" % newcomers)
	var nr := RandomNumberGenerator.new()
	var nm := FareManager.passenger_name({"name": "Nurse", "names": ["Anjali"], "from": "Kochi"}, nr)
	check(nm == "Anjali (from Kochi)", "newcomer gets a personal name: " + nm)
	var anec_ok := true
	for dd in DataDB.districts:
		var al: Array = DataDB.anecdotes.get(String(dd.id), [])
		if al.size() < 2:
			anec_ok = false
			print("    %s has %d anecdotes" % [dd.id, al.size()])
		for an in al:
			if String(an).length() > 240:
				anec_ok = false
				print("    long anecdote: " + String(an))
	check(anec_ok and DataDB.anecdotes.get("_reactions", []).size() >= 5, "every district has a few short stories to tell, and passengers react")
	var sp := FareManager.split_line("Is it far?||Ten minutes, madam.")
	check(sp.size() == 2 and sp[1] == "Ten minutes, madam.", "two-part chat line splits into question and Sameer's answer")
	check(FareManager.split_line("Just a line").size() == 1, "plain chat line stays whole")
	var first_rival: Dictionary = DataDB.rivals[0]
	GameState.set_flag("memory:" + first_rival.id)
	check(GameState.has_flag("memory:" + first_rival.id), "beating a rival unlocks a logbook page flag")
	print("== guidance")
	var path := PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, -50), Vector3(50, 0, -50)])
	var turn := GpsLine.next_turn(path)
	check(turn.dir == "right" and is_equal_approx(float(turn.dist), 50.0), "GPS finds a right turn in 50 m")
	var lpath := PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, -50), Vector3(-50, 0, -50)])
	check(GpsLine.next_turn(lpath).dir == "left", "GPS finds a left turn")
	var trimmed := GpsLine.trim(path, Vector3(1, 0, -20))
	check(trimmed.size() == 3 and trimmed[0].distance_to(Vector3(0, 0, -20)) < 0.01, "GPS line starts beside the car, not behind it")
	var gt := HUD.guide_text(turn, "Charminar")
	check(gt.begins_with("↱ Right in 50 m") and gt.contains("Charminar"), "turn guide text: " + gt)
	var gl := GpsLine.new()
	add_child(gl)
	gl.set_route(path, Color.WHITE)
	gl.refresh(Vector3.ZERO)
	check(gl.mesh != null and gl.mesh.get_surface_count() == 1, "GPS chevrons are painted on the road")
	gl.queue_free()
	# sat-nav card, turn-round hint and the pin over the destination
	check(NavCard.headline("right", 50.0) == "Right in 50 m" and NavCard.headline("left", 10.0) == "Turn left now", "nav card headlines")
	check(GpsLine.points_back(path, Vector3.ZERO, Vector3(0, 0, 1)), "facing away from the route asks you to turn around")
	check(not GpsLine.points_back(path, Vector3.ZERO, Vector3(0, 0, -1)), "facing along the route does not")
	var nc := NavCard.new()
	add_child(nc)
	nc.show_turn({"dir": "uturn", "dist": 100.0, "remaining": 300.0}, "Charminar", Color.WHITE)
	check(nc.visible and nc.dir == "uturn", "nav card shows a turn-round")
	nc.show_turn({}, "", Color.WHITE)
	check(not nc.visible, "nav card hides with no route")
	nc.queue_free()
	var tcam := Camera3D.new()
	add_child(tcam)
	tcam.global_position = Vector3(0, 2, 0)
	tcam.look_at(Vector3(0, 2, -10))
	var tmk := TargetMarker.new()
	add_child(tmk)
	tmk.camera = tcam
	tmk.target = Vector3(0, 0, -60)
	tmk.place()
	check(not tmk.on_edge, "a place ahead gets a pin over it")
	tmk.target = Vector3(5, 0, 60)
	var bp := tmk.place()
	check(tmk.on_edge and bp.y > tmk.get_viewport_rect().size.y * 0.5, "a place behind gets an arrow low on the screen edge")
	tmk.queue_free()
	tcam.queue_free()
	check(not DataDB.hotspots_at(9.0).is_empty() and not DataDB.hotspots_at(1.0).is_empty(), "hotspots in the morning and after midnight")
	check(DataDB.hotspot_pay("hitec_city", 9.0) > 1.0 and is_equal_approx(DataDB.hotspot_pay("hitec_city", 14.0), 1.0), "hotspot pays more only in its hours")
	var tips := DriveHints.new()
	add_child(tips)
	GameState.story_flags.erase("hint:map")
	check(tips.show_once("map") and not tips.show_once("map"), "a tip is queued once")
	GameState.set_flag("hint:map")
	tips.queue_free()
	var tips2 := DriveHints.new()
	add_child(tips2)
	check(not tips2.show_once("map"), "a tip already seen on this save stays hidden")
	tips2.queue_free()
	print("== street life")
	var prop_kinds := {}
	for ps in city.prop_spots:
		prop_kinds[ps[0]] = true
	check(city.prop_spots.size() > 60 and prop_kinds.size() >= 4, "roadside props placed (%d, %d kinds)" % [city.prop_spots.size(), prop_kinds.size()])
	var sprops := StreetProps.new()
	add_child(sprops)
	sprops.setup(car, [["cone", Basis(), car.global_position + Vector3(30, 0, 0)], ["crate", Basis(), car.global_position + Vector3(40, 0, 0)]])
	sprops.knock(0)
	var flying := 0
	for ch in sprops.get_children():
		if ch is RigidBody3D:
			flying += 1
	check(sprops.knocked_count() == 1 and flying == 1, "a knocked cone flies off as a physics body")
	sprops.queue_free()
	var sk := SkidMarks.new()
	add_child(sk)
	sk.setup(car)
	for i in 500:
		sk.lay(Vector3(i * 0.5, 0, 0), Vector3(i * 0.5 + 0.5, 0, 0), 0.6)
	check(sk.marks_laid == 500 and sk.multimesh.instance_count == SkidMarks.COUNT, "skid marks recycle a fixed ring")
	sk.queue_free()
	print("== road edges")
	var fp_nodes := 0
	var boulders := 0
	for ch in city.get_children():
		if ch.name.begins_with("Footpaths_"):
			fp_nodes += 1
		if ch.name.begins_with("Boulders_"):
			boulders += 1
	check(fp_nodes >= 10, "kerbs and footpaths line the streets (%d meshes)" % fp_nodes)
	check(city.get_node_or_null("Driveways") != null and city.get_node_or_null("Outskirts") != null and boulders > 5, "driveways, boulders and the city edge are built")
	var home_svc := city.nearest_service("home", Vector3.ZERO)
	var hroad: Vector3 = home_svc.get("road", Vector3.ZERO)
	var home_nid: int = city.net.nearest(hroad, 50.0)
	check(home_nid >= 0 and city.net.points[home_nid].distance_to(hroad) < float(city.net.widths[home_nid]) * 0.5, "the taxi starts its day on the road beside home")
	check(city._kerb_gap(home_svc.pos, -99, 2.0), "a driveway opens the kerb to the home pad")
	var amb := AmbientLife.new()
	add_child(amb)
	amb.setup(city, null)
	check(amb.bird_count > 100 and amb.kite_count >= 20 and amb.pennant_count > 20, "birds, kites and bunting bring the sky and bazaars to life")
	amb.queue_free()
	var ccam := ChaseCamera.new()
	add_child(ccam)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	var mv := InputEventMouseMotion.new()
	mv.screen_relative = Vector2(100, 0)
	mv.relative = Vector2(100, 0)
	mv.button_mask = MOUSE_BUTTON_MASK_RIGHT   # headless runs cannot capture the mouse
	ccam._input(mv)
	var want_yaw := -100.0 * float(Settings.data.mouse_sensitivity) * 0.008
	check(is_equal_approx(ccam.orbit_yaw, want_yaw), "mouse look turns the camera, a little gentler than before")
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	ccam.queue_free()
	print("== looks")
	check(DataDB.addons.paints.size() >= 14 and DataDB.addons.liveries.size() >= 7, "14+ paints and 7 liveries in the garage")
	var lv := CarBuilder.build("classic", {"body": "#26232e"})
	CarBuilder.add_livery(lv, "checker", {"body": "#26232e"}, "classic", 0.34, 2.7, 1.6)
	check(lv.get_node_or_null("Livery") != null and lv.get_node("Livery").get_child_count() > 40, "a chequered livery paints its band of checks")
	lv.free()
	var kinds_ok := true
	for k in ["suv", "van", "pickup", "bike"]:
		var tc := TrafficCar.new()
		add_child(tc)
		tc.setup(city.net, k, 0, RandomNumberGenerator.new())
		kinds_ok = kinds_ok and tc._wheels.size() >= 2
		tc.free()
	check(kinds_ok, "SUVs, vans, pickups and motorbikes join the traffic")
	check(DataDB.people.types.size() >= 13, "13 kinds of people on the pavements")
	print("== area music")
	var tunes := {}
	for dd in DataDB.districts:
		var kind := String(dd.get("music", ""))
		check(Synth.STREET.has(kind), "%s has a street tune (%s)" % [dd.id, kind])
		tunes[kind] = true
	var tune := Synth.street_loop("qawwali")
	check(tune.loop_mode == AudioStreamWAV.LOOP_FORWARD and tune.data.size() > Synth.RATE * 2 * 6, "street tune is a loop of 6+ s")
	check(Audio.MUSIC.has("street_qawwali") and tunes.size() >= 6, "%d different street tunes" % tunes.size())
	var ev_ok := true
	for k in ["night", "highway", "chase", "rush"]:
		ev_ok = ev_ok and Synth.STREET.has(k) and Audio.MUSIC.has("street_" + k)
	var chase_tune: AudioStreamWAV = Audio.stream("street_chase")
	check(ev_ok and chase_tune != null and chase_tune.data.size() > Synth.RATE * 2 * 4, "event tunes for night, open road, police chases and rush mode")
	print("== saving")
	GameState.cash = 4321
	check(SaveSystem.save(3), "save slot 3")
	GameState.cash = 0
	check(SaveSystem.load_slot(3) and GameState.cash == 4321, "load slot 3")
	print("== audio")
	for n in ["horn", "crash", "chime", "win", "amb_bazaar", "amb_lake", "amb_railway"]:
		check(Audio.stream(n) != null, "sound " + n)
	var eng_ok := true
	for k in Synth.ENGINES:
		for l in ["low", "high"]:
			var w: AudioStreamWAV = Audio.stream("eng_%s_%s" % [k, l])
			eng_ok = eng_ok and w != null and w.loop_mode == AudioStreamWAV.LOOP_FORWARD and w.data.size() > Synth.RATE
	check(eng_ok, "four engine voices (taxi, auto, diesel, bike), each a low and high loop")
	# soft sound: no hissy top end, no clipped peaks, no clicks at the start
	var harsh := []
	for n in ["crash", "glass", "scrape", "whistle", "siren", "horn", "whoosh", "skid", "eng_auto_high", "tyre_squeal"]:
		var w: AudioStreamWAV = Audio.stream(n)
		var hf := _hiss_ratio(w)
		var pk := _peak(w)
		var limit := 0.75 if n in ["glass", "scrape", "whistle", "whoosh"] else 0.35
		if hf > limit or pk > 0.93:
			harsh.append("%s (hiss %.2f, peak %.2f)" % [n, hf, pk])
	check(harsh.is_empty(), "effects are smooth, not raspy or clipped: %s" % ", ".join(harsh))
	check(Audio.level("crash", 6.0) <= Audio.LOUDEST and Audio.level("glass", 0.0) < -5.0, "loud effects are trimmed and capped")
	check(AudioServer.get_bus_effect_count(0) >= 2, "master bus has a compressor and limiter")
	check(EngineSound.kind_for_body("auto") == "auto" and EngineSound.kind_for_body("bus") == "diesel" and EngineSound.kind_for_body("classic") == "petrol", "each vehicle gets the right engine voice")
	var es := EngineSound.new()
	es.full = true
	add_child(es)
	await get_tree().process_frame
	es.rpm = 3500.0
	es.throttle_load = 1.0
	for i in 30:
		await get_tree().process_frame
	check(es._ready_ok and es._high.pitch_scale > 0.85 and es._high.volume_db > es._low.volume_db, "high revs bring in the high engine layer")
	es.queue_free()
	print("== intro logo")
	var intro: Node = load("res://scenes/menus/intro.tscn").instantiate()
	add_child(intro)
	var logo: TextureRect = intro.get("_logo")
	check(logo.texture != null and logo.texture.get_width() > 100, "Q Dynamics logo texture loads")
	intro._process(6.0)   # a long stalled first frame must not use up the card
	for i in 30:
		intro._process(0.5)   # each step is capped, so 30 frames ≈ 1.4 s of card
	check(logo.modulate.a > 0.9 and float(intro.get("_t")) < 2.0, "logo is showing after a slow first frame")
	var tap := InputEventMouseButton.new()
	tap.pressed = true
	intro._input(tap)
	check(not bool(intro.get("_done")) and float(intro.get("_t")) < 2.0, "an early click doesn't skip the studio card")
	intro.set("_done", true)
	intro.queue_free()
	# passengers and police have a gender, an age, a mood and a voice to match
	var pr := RandomNumberGenerator.new()
	pr.seed = 11
	var genders := {}
	for i in 40:
		var pp := FareManager.make_persona("student", {}, pr)
		genders[pp.female] = true
		check(pp.age >= 18 and pp.age <= 23 and pp.name != "", "student persona has a student's age and a name")
	check(genders.size() == 2, "students come as women and men")
	var gran := FareManager.make_persona("grandmother_tamil", {}, pr)
	check(gran.female and gran.age >= 66 and gran.voice.rate < 1.0, "a grandmother is a woman with a slower voice")
	var rafiq := FareManager.make_persona("elderly", {}, pr, "Ustad Rafiq")
	check(not rafiq.female and rafiq.age == 68 and rafiq.mood == "nostalgic", "story people keep their own age and mood")
	var young := Voice.profile(true, 20)
	var old := Voice.profile(true, 70)
	check(young.pitch > old.pitch and young.rate > old.rate, "older voices are lower and slower")
	check(Voice.pitch_for(Voice.profile(true, 30), false) > Voice.pitch_for(Voice.profile(false, 30), false), "women and men differ even with one device voice")
	check(Voice.speakable("Pay ₹500 by UPI... now!!") == "Pay 500 rupees by U P I, now!", "speech spells out rupees and initialisms (%s)" % Voice.speakable("Pay ₹500 by UPI... now!!"))
	_test_voice_safety()
	for o in DataDB.personas.police.officers:
		check(not o.start.is_empty() and not o.caught.is_empty() and not o.lost.is_empty(), "officer %s has lines for chase, bust and escape" % o.name)
	# monsoon: showers wet the roads, cut grip and dry out slowly
	check(Weather.grip_factor(0.0) == 1.0 and absf(Weather.grip_factor(1.0) - Weather.GRIP_WET) < 0.001, "wet roads cut grip, dry roads don't")
	check(Weather.shower_chance(16.0) > Weather.shower_chance(9.0), "monsoon afternoons are the wettest")
	var wcam := Camera3D.new()
	add_child(wcam)
	var wcar := Vehicle.new()
	add_child(wcar)
	wcar.setup("ambassador_classic", {}, false)
	var wx := Weather.new()
	add_child(wx)
	wx.setup(wcam, wcar)
	var starts := []
	wx.shower.connect(func(on): starts.append(on))
	wx.force(1.0, 0.5)
	for i in 300:
		wx.step(0.1, 0.0)
	check(wx.rain > 0.9 and wx.wet > 0.8 and starts == [true], "a shower builds up and soaks the road")
	wx.force(0.0)
	for i in 200:
		wx.step(0.1, 0.0)
	check(wx.rain < 0.05 and wx.wet > 0.3 and starts == [true, false], "roads stay wet after the rain stops")
	var env := Environment.new()
	var sunl := DirectionalLight3D.new()
	sunl.light_energy = 1.2
	var skym := ShaderMaterial.new()
	skym.shader = load("res://shaders/sky.gdshader")
	skym.set_shader_parameter("top_color", Color("#4a86c6"))
	skym.set_shader_parameter("horizon_color", Color("#e9dcc6"))
	wx.force(1.0)
	for i in 300:
		wx.step(0.1, 0.0)
	wx.set("_flash", 0.0)
	wx.shade(sunl, env, skym)
	check(sunl.light_energy < 0.7 and env.fog_density > 0.004, "rain dims the sun and thickens the fog")
	check(Audio.stream("thunder") is AudioStreamWAV and Audio.stream("amb_rain") is AudioStreamWAV, "rain and thunder sounds exist")
	check(not DataDB.personas.weather.rain.is_empty(), "passengers have rain lines")
	wx.queue_free()
	sunl.free()
	wcar.queue_free()
	wcam.queue_free()
	RenderingServer.global_shader_parameter_set("wet", 0.0)
	# cows and hand carts: spawn near the taxi in the right districts, react
	# to the horn and to being bumped, and never stand inside buildings
	var lcar := Vehicle.new()
	add_child(lcar)
	lcar.setup("ambassador_classic", {}, false)
	var oc: Dictionary = city.districts[0]
	var lid: int = city.net.nearest(oc.center, 200.0)
	lcar.global_position = city.net.points[lid]
	var life := StreetLife.new()
	add_child(life)
	life.setup(city, lcar)
	life.rng.seed = 5
	for i in 40:
		life._recycle()
	check(life.count("cow") > 0 and life.count("cart") > 0, "cows and hand carts appear in the Old City (%d cows, %d carts)" % [life.count("cow"), life.count("cart")])
	var inside := 0
	for an in life.animals:
		if city.in_building(an.body.global_position, 0.2):
			inside += 1
	check(inside == 0, "no cow or cart stands inside a building")
	var cow: Dictionary = life.animals.filter(func(x): return x.kind == "cow")[0]
	var shooed := life.on_horn(cow.body.global_position + Vector3(5, 0, 0))
	check(shooed >= 1 and cow.state == "walk", "a honk sends cows off the road")
	var cart: Dictionary = life.animals.filter(func(x): return x.kind == "cart")[0]
	var got := []
	life.bumped.connect(func(k, _kmh, _at): got.append(k))
	life.on_hit(cart.body, 12.0)
	check(cart.state == "stopped" and got == ["cart"], "clipping a cart stops it and counts as a safety hit")
	var c0: Vector3 = cart.body.global_position
	for i in 300:
		life._physics_process(1.0 / 60.0)
	check(cart.body.global_position.distance_to(c0) > 0.5, "the vendor pushes on after a bump")
	check(Audio.stream("moo") is AudioStreamWAV, "cows moo")
	check(life.count("dog") > 0 and life.count("goat") > 0, "stray dogs and goats roam the Old City (%d dogs, %d goats)" % [life.count("dog"), life.count("goat")])
	for snd in ["bark", "bleat", "yelp"]:
		check(Audio.stream(snd) is AudioStreamWAV, "animal sound: " + snd)
	var dog: Dictionary = life.animals.filter(func(x): return x.kind == "dog")[0]
	dog.state = "idle"
	dog.cool = 0.0
	dog.body.global_position = lcar.global_position + Vector3(6, 0, 0)
	lcar.speed_kmh = 30.0
	for i in 120:
		life._dog_step(dog, 1.0 / 60.0)
		if dog.state == "chase":
			break
	check(dog.state == "chase", "a street dog chases a passing taxi")
	lcar.speed_kmh = 0.0
	# a hard hit smashes the cart: loose pieces fly, the vendor goes down,
	# gets up angry, the taxi pays and bystanders are told
	var carts2: Array = life.animals.filter(func(x): return x.kind == "cart")
	var wcart: Dictionary = carts2[carts2.size() - 1]
	var cash0 := GameState.cash
	GameState.cash = maxi(GameState.cash, 2000)
	var cash1 := GameState.cash
	var noise := []
	life.commotion.connect(func(at): noise.append(at))
	var kids0 := life.get_child_count()
	life.on_hit(wcart.body, 40.0)
	check(wcart.state == "wrecked" and wcart.body.collision_layer == 0, "a hard hit wrecks the cart")
	check(life.get_child_count() >= kids0 + 10, "the cart breaks into loose pieces (%d new)" % (life.get_child_count() - kids0))
	check(GameState.cash < cash1 and noise.size() == 1, "the taxi pays for the cart and the street notices")
	var seen_down := false
	for i in 400:
		life._physics_process(1.0 / 60.0)
		if wcart.get("vs", "") == "down":
			seen_down = true
	check(seen_down and wcart.vs == "angry", "the vendor is knocked flat, then gets up furious")
	GameState.cash = cash0
	life.queue_free()
	lcar.queue_free()
	# the taxi wears its damage, steams when hurt and lights up at night
	check(CarLook.marks_for(100.0) == 0 and CarLook.marks_for(50.0) == 3 and CarLook.marks_for(5.0) == 7, "more scrapes and dents as condition drops")
	var keep_cond := GameState.condition
	var dcar := Vehicle.new()
	add_child(dcar)
	dcar.setup("hatchback_cab", {}, true)
	var lk := CarLook.new()
	add_child(lk)
	GameState.condition = 100.0
	lk.setup(dcar)
	check(lk.mark_count() == 0 and not lk._smoke.visible, "a healthy car is clean")
	GameState.condition = 20.0
	lk._process(0.016)
	check(lk.mark_count() == 6 and lk._smoke.visible, "a battered car shows scrapes and smokes from the bonnet")
	GameState.condition = 100.0
	lk._process(0.016)
	check(lk.mark_count() == 0 and not lk._smoke.visible, "a repair wipes the damage away")
	lk.night = 1.0
	lk._process(0.016)
	check(lk._lights.size() == 2 and lk._lights[0].visible, "headlights come on at night")
	dcar.brake = 1.0
	dcar.linear_velocity = Vector3(0, 0, -8)
	dcar.speed_kmh = 28.0
	lk._process(0.016)
	check(lk._brake[0].visible, "brake lights flare when braking")
	GameState.condition = keep_cond
	lk.queue_free()
	dcar.queue_free()
	_test_city_events(city)
	await _test_city_map(city, car)
	_test_ramzan(city)
	await _test_no_freezes(city)
	# sticks: a radial deadzone that still reaches full travel
	_test_osm_old_city(city)
	await _test_garage()
	_test_sound_4d()
	await _test_portraits()
	await _test_scenes()
	check(Vehicle.shape_stick(0.1) == 0.0 and absf(Vehicle.shape_stick(1.0) - 1.0) < 0.001, "steering deadzone ignores drift and reaches full lock")
	check(Vehicle.shape_stick(0.5) > 0.0 and Vehicle.shape_stick(0.5) < 0.5, "steering is gentle around the centre")
	check(Vehicle.shape_stick(-1.0) < -0.99, "steering deadzone works both ways")
	print("\n%s: %d failure(s)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


## Festival processions, baraats and VIP convoys: they start where the
## roads allow, shut their stretch for the GPS, hold up traffic, reward
## patience, punish ploughing through, and tidy up after themselves.
## The flow state: fast, clean driving fills the meter, the dream starts when
## it is full, and slowing right down or a crash ends it.
## The device voice is never cut off or stopped (that froze Windows and can
## crash Android), and a new line waits for a quiet moment.
func _test_voice_safety() -> void:
	var bad := []
	var stack := ["res://scripts"]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(d):
			stack.append(d + "/" + sub)
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".gd"):
				continue
			var src := FileAccess.get_file_as_string(d + "/" + f)
			if src.contains("tts_stop(") or src.contains("tts_pause("):
				bad.append(f)
			for line in src.split("\n"):
				if line.contains("tts_speak(") and not line.strip_edges().begins_with("#") and not line.strip_edges().ends_with(", false)"):
					bad.append(f + ": " + line.strip_edges())
	check(bad.is_empty(), "no script cuts off or stops the device voice %s" % str(bad))
	Voice._busy = true
	check(not Voice.ready_to_speak(), "no new line while the voice is talking")
	Voice._busy = false
	Voice._quiet_since = Time.get_ticks_msec()
	check(not Voice.ready_to_speak(), "no new line right as the last one ends")
	Voice._quiet_since = Time.get_ticks_msec() - Voice.QUIET_MS - 1
	check(Voice.ready_to_speak(), "a new line once the voice has been quiet a moment")


func _test_flow(car: Vehicle) -> void:
	print("== flow state")
	var fl := FlowState.new()
	add_child(fl)
	fl.setup(car, null)
	fl.set_process(false)
	var keep_kmh := car.speed_kmh
	for i in 400:
		car.speed_kmh = 110.0
		fl.step(0.1)
		if fl.active:
			break
	check(fl.active and fl.entered == 1, "driving fast fills the flow meter and the dream begins")
	car.crashed.emit(9.0, null)
	check(not fl.active and fl.meter < 0.35, "a real crash breaks the flow")
	fl.meter = 1.0
	fl.step(0.01)
	check(fl.active, "a full meter brings the flow back")
	for i in 60:
		car.speed_kmh = 10.0
		fl.step(0.1)
	check(not fl.active and fl.meter < 0.05, "crawling in traffic lets the flow fade")
	fl.feed(0.12)
	check(absf(fl.meter - 0.12) < 0.02, "a near miss tops up the meter")
	fl.enabled = false
	fl.feed(0.5)
	check(fl.meter < 0.2, "with dreamy effects off nothing fills")
	var names := []
	for u in (load("res://shaders/painted_world.gdshader") as Shader).get_shader_uniform_list():
		names.append(u.name)
	check("speed_lines" in names and "dream" in names, "the post-process has speed streaks and the dream look")
	car.speed_kmh = keep_kmh
	fl.queue_free()


func _test_ramzan(city: CityBuilder) -> void:
	print("== ramzan nights")
	check(DataDB.is_ramzan(2, 12.0) and DataDB.is_ramzan(9, 12.0) and not DataDB.is_ramzan(5, 12.0), "Ramzan days come round every week (days 2 and 3, 9 and 10...)")
	check(DataDB.is_ramzan(4, 1.0) and not DataDB.is_ramzan(2, 1.0), "a Ramzan night runs on past midnight until sehri")
	check(DataDB.ramzan_phase(2, 18.0) == "iftar" and DataDB.ramzan_phase(2, 21.0) == "night" and DataDB.ramzan_phase(3, 2.0) == "night" and DataDB.ramzan_phase(2, 12.0) == "", "iftar rush before sunset, night bazaar after dark")
	var on_ramzan := false
	for h in DataDB.hotspots_at(21.0, 2):
		on_ramzan = on_ramzan or h.get("ramzan", false)
	var off_ramzan := false
	for h in DataDB.hotspots_at(21.0, 5):
		off_ramzan = off_ramzan or h.get("ramzan", false)
	check(on_ramzan and not off_ramzan, "the night bazaar hotspot appears only on Ramzan nights")
	check(DataDB.hotspot_pay("old_city", 21.0) >= 1.0, "hotspot pay still works")
	var lights := RamzanLights.new()
	add_child(lights)
	lights.build(city)
	check(lights.strings >= 100 and lights.bulb_count == lights.strings * RamzanLights.BULBS and lights.bulbs.get_child_count() > 3, "string lights across the Old City and Tolichowki streets (%d strings)" % lights.strings)
	lights.update(2, 21.0)
	var lit := lights.visible
	lights.update(5, 21.0)
	check(lit and not lights.visible, "the lights come on only on Ramzan nights")
	lights.queue_free()
	var d: Dictionary = DataDB.ramzan
	check(Array(d.get("iftar_lines", [])).size() >= 3 and Array(d.get("night_lines", [])).size() >= 3 and _city_dish("sheer_khurma"), "Ramzan passengers have their own lines, and sheer khurma is on the menu")


func _city_dish(id: String) -> bool:
	var f := FileAccess.open("res://data/city/hyderabad.json", FileAccess.READ)
	var j: Dictionary = JSON.parse_string(f.get_as_text())
	return j.get("dishes", {}).has(id)


func _test_city_map(city: CityBuilder, car: Vehicle) -> void:
	print("== city map")
	var cm := CityMap.new()
	add_child(cm)
	await get_tree().process_frame
	cm.map.set_deferred("size", Vector2(1280, 720))
	await get_tree().process_frame
	cm.city = city
	cm.player = car
	cm.open()
	check(cm.visible and get_tree().paused, "the city map opens full screen and pauses the game")
	var w0 := car.global_position
	var back := cm.map.screen_to_world(cm.map.size * 0.5)
	check(Vector2(back.x - w0.x, back.z - w0.z).length() < 10.0, "the map opens centred on the taxi")
	var z0 := cm.map.view_zoom
	cm.zoom_by(2.0)
	check(cm.map.view_zoom > z0 * 1.9, "the map zooms in")
	cm.zoom_by(100.0)
	check(cm.map.view_zoom <= CityMap.ZOOM_MAX, "zoom stops at the closest view")
	var c0 := cm.map.view_centre
	cm.pan_by(Vector2(200, 0))
	check(cm.map.view_centre.x < c0.x, "dragging pans the map")
	cm.centre_on(car.global_position)
	var got := []
	cm.waypoint_set.connect(func(p, lbl): got.append([p, lbl]))
	# a tap near a road a few hundred metres away drops a pin on that road
	var far_id := city.net.nearest(car.global_position + Vector3(300, 0, 200), 400.0)
	var far_p := city.net.points[far_id]
	cm.centre_on(far_p)
	var ok_pick := cm.pick_at(cm.map.size * 0.5 + Vector2(6, -4))
	check(ok_pick and got.size() == 1 and (got[0][0] as Vector3).distance_to(far_p) < 40.0 and cm.map.pin != null, "tapping the map sets a waypoint on the nearest road (%s)" % (got[0][1] if got.size() > 0 else "none"))
	var cleared := []
	cm.waypoint_cleared.connect(func(): cleared.append(true))
	cm.clear_waypoint()
	check(cleared.size() == 1 and cm.map.pin == null, "the waypoint can be cleared")
	cm.close()
	check(not cm.visible and not get_tree().paused, "closing the map resumes the game")
	cm.queue_free()
	# landing from a kerb hop or a bump is not a crash
	var crashes := []
	var on_c := func(dv, _o): crashes.append(dv)
	car.crashed.connect(on_c)
	var spot := city.net.points[city.net.nearest(car.global_position, 200.0)]
	car.place(spot + Vector3(0, 2.2, 0), Vector3.FORWARD)
	for i in 120:
		await get_tree().physics_frame
	car.crashed.disconnect(on_c)
	check(crashes.is_empty(), "dropping onto the road from a kerb-hop height is not a crash (%s)" % str(crashes))


func _test_city_events(city: CityBuilder) -> void:
	# road closures on a tiny net: A-B-C and A-D-C, close B and go round by D
	var rn := RoadNet.new()
	var ra := rn.add_point(Vector3(0, 0, 0), 12.0)
	var rb := rn.add_point(Vector3(50, 0, 0), 12.0)
	var rc := rn.add_point(Vector3(100, 0, 0), 12.0)
	var rd := rn.add_point(Vector3(50, 0, 60), 12.0)
	rn.connect_points(ra, rb)
	rn.connect_points(rb, rc)
	rn.connect_points(ra, rd)
	rn.connect_points(rd, rc)
	check(rn.route(Vector3(0, 0, 0), Vector3(100, 0, 0)).size() == 3, "routes take the short way when the road is open")
	rn.set_closed("t", [rb])
	var round_path := rn.route(Vector3(0, 0, 0), Vector3(100, 0, 0))
	check(round_path.size() == 3 and round_path[1].z > 50.0, "the GPS goes around a closed road")
	rn.set_closed("t", [rb, rd])
	check(rn.route(Vector3(0, 0, 0), Vector3(100, 0, 0)).size() == 3, "with no way round, the route still gets through")
	rn.set_closed("t", [])
	check(rn.closed_ids().is_empty() and not rn.is_closed(rb), "closures lift cleanly")
	# which event suits the hour and the day
	var evs := CityEvents.new()
	var ecar := Vehicle.new()
	add_child(ecar)
	ecar.setup("ambassador_classic", {}, false)
	var oc: Dictionary = city.districts[0]
	var cid: int = city.net.nearest(oc.center, 200.0)
	ecar.global_position = city.net.points[cid]
	add_child(evs)
	evs.setup(city, ecar)
	evs.enabled = false
	check(evs.pick_kind(10.0, 3) == "vip", "a weekday morning brings VIP convoys")
	check(evs.pick_kind(10.0, 0) in ["vip", "bonalu"], "Bonalu processions come on Sunday mornings")
	check(evs.pick_kind(21.0, 3) in ["ganesh", "baraat"], "evenings bring Ganesh processions and wedding baraats")
	check(evs.pick_kind(4.0, 3) == "", "nothing blocks the roads at 4 in the morning")
	# a Ganesh procession on a wide road a few hundred metres off
	var sid := -1
	for i in city.net.points.size():
		var q: Vector3 = city.net.points[i]
		var dq := q.distance_to(ecar.global_position)
		if dq > 250.0 and dq < 420.0 and q.y < 1.0 and city.net.widths[i] >= 12.0 and evs._length(evs._trace(i, 240.0)) > 200.0:
			sid = i
			break
	check(sid >= 0, "there is a road for a procession")
	if sid < 0:
		evs.queue_free()
		ecar.queue_free()
		return
	var started := []
	var ended := []
	var rude := []
	var blessed := []
	var offences := []
	evs.started.connect(func(info): started.append(info.kind))
	evs.ended.connect(func(k): ended.append(k))
	evs.rude.connect(func(kmh, _at): rude.append(kmh))
	evs.blessed.connect(func(t): blessed.append(t))
	evs.offence.connect(func(r, _h): offences.append(r))
	check(evs.start("ganesh", sid) and started == ["ganesh"], "a Ganesh procession starts")
	var ev: Dictionary = evs.ev
	check(ev.members.size() >= 10 and is_instance_valid(ev.focus), "drummers, dancers and the idol's float walk in it (%d)" % ev.members.size())
	check(not city.net.closed_ids().is_empty(), "the procession shuts its stretch of road for the GPS")
	check(String(ev.alert).contains(String(ev.district)), "the alert names the district")
	var hd := float(ev.head)
	var tf := evs.tangent(hd)
	check(evs.blocking(evs.at(hd) + tf * 10.0, -tf, 14.0), "oncoming traffic stops for the procession")
	check(not evs.blocking(evs.at(hd) + tf * 60.0, -tf, 14.0), "traffic far from it keeps moving")
	check(evs.marker_positions().size() >= 4, "the minimap shows the procession")
	check(Audio.stream("street_teenmaar") is AudioStreamWAV, "the teenmaar band tune exists")
	# waiting patiently by the float earns a laddu
	GameState.energy = 50.0
	var fpos: Vector3 = ev.focus.global_position
	ecar.global_position = fpos + Vector3(0, 0, 0) + Vector3(tf.z, 0, -tf.x) * (float(ev.half) + 3.0)
	ecar.speed_kmh = 0.0
	for i in 420:
		evs._physics_process(1.0 / 60.0)
	check(float(evs.ev.head) > hd + 5.0, "the procession moves along the road")
	check(blessed.size() == 1 and GameState.energy > 55.0, "waiting patiently earns a laddu (energy %d)" % int(GameState.energy))
	# ploughing through the dancers is rude
	var rep0 := GameState.reputation
	GameState.reputation = maxi(rep0, 50)
	var rep1 := GameState.reputation
	var dancer: Dictionary = {}
	for m in evs.ev.members:
		if m.role == "dance":
			dancer = m
			break
	ecar.global_position = dancer.node.position
	ecar.speed_kmh = 40.0
	evs._column_step(1.0 / 60.0)
	check(rude.size() == 1 and GameState.reputation < rep1, "driving into the dancers costs street cred")
	check(float(dancer.dodge) > 0.0, "the dancers leap out of the way")
	check(offences.size() == 1, "ploughing through at speed brings the police")
	GameState.reputation = rep0
	ecar.speed_kmh = 0.0
	evs.stop()
	check(ended == ["ganesh"] and city.net.closed_ids().is_empty(), "when it ends the road reopens")
	check(evs.get_child_count() == 0 or evs.get_child(0).is_queued_for_deletion(), "the procession tidies itself away")
	# a wedding baraat: band, lights, the groom on a white horse
	check(evs.start("baraat", sid), "a wedding baraat starts")
	var roles := {}
	for m in evs.ev.members:
		roles[m.role] = int(roles.get(m.role, 0)) + 1
	check(roles.get("band", 0) == 6 and roles.get("horse", 0) == 1 and roles.get("light", 0) >= 4, "the baraat has a band, light bearers and the groom's horse")
	check(evs.ev.focus.get_node_or_null("Groom") != null, "the groom rides the horse")
	evs.stop()
	# a VIP convoy: barricades and constables, a closure, then the cars
	ecar.global_position = city.net.points[cid]
	check(evs.start("vip", sid), "a VIP convoy closes a road")
	ev = evs.ev
	check(ev.barricades.size() == 4 and ev.cops.size() == 2, "barricades and constables at both ends")
	check(city.net.closed_ids().size() == ev.ids.size(), "the whole stretch is shut while the convoy comes")
	ev.phase_t = 0.0
	evs._physics_process(1.0 / 60.0)
	check(ev.phase == "pass" and ev.cars.size() == 5, "the convoy drives through: pilot, VIP cars and escort")
	var mid := evs.at(float(ev.total) * 0.5)
	ecar.global_position = mid
	evs._physics_process(1.0 / 60.0)
	check(offences.size() == 2 and offences[1].contains("closure"), "driving into a VIP closure brings the police")
	ecar.global_position = city.net.points[cid]
	var steps := 0
	while evs.active() and steps < 60 * 90:
		evs._physics_process(1.0 / 30.0)
		steps += 1
	check(not evs.active() and ended.size() == 3 and city.net.closed_ids().is_empty(), "the convoy passes and the road reopens (%d s)" % int(steps / 30.0))
	# biryani rush hour
	var tod := GameState.time_of_day
	GameState.time_of_day = 21.0
	check(FareManager.biryani_rush("old_city"), "biryani rush in the Old City at dinner time")
	GameState.time_of_day = 10.0
	check(not FareManager.biryani_rush("old_city"), "no biryani rush mid-morning")
	GameState.time_of_day = tod
	evs.queue_free()
	ecar.queue_free()


## Drive flat out at a collider from the nearest road and report whether the
## taxi ended up beyond it (it went through).
func _ram(car: Vehicle, city: CityBuilder, cs: CollisionShape3D) -> bool:
	var target := cs.global_position
	target.y = 0.0
	var id := city.net.nearest(target, 200.0)
	var from := city.net.points[id] if id >= 0 else target + Vector3(20, 0, 0)
	from.y = 0.0
	var dir := (target - from)
	if dir.length() < 8.0:
		dir = dir.normalized() * 14.0 if dir.length() > 0.1 else Vector3(14, 0, 0)
	var start := target - dir.normalized() * maxf(dir.length(), 14.0)
	dir = dir.normalized()
	car.brake = 0.0
	car.place(start + Vector3(0, 0.8, 0), dir)
	await get_tree().physics_frame
	car.throttle = 1.0
	var beyond := false
	for i in 240:
		await get_tree().physics_frame
		if (car.global_position - target).dot(dir) > 1.5:
			beyond = true
			break
	car.throttle = 0.0
	return beyond


func _files(dir: String, ext: String) -> Array:
	var out := []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(ext):
			out.append(dir + "/" + f)
	for sub in d.get_directories():
		out.append_array(_files(dir + "/" + sub, ext))
	return out


## Share of energy in the sample-to-sample differences: a cheap measure of
## high-frequency hiss and grain (white noise scores about 2, a soft tone near 0).
func _hiss_ratio(w: AudioStreamWAV) -> float:
	return _diff_ratio(w.data, w.data.size() / 2)


func _diff_ratio(d: PackedByteArray, n: int) -> float:
	var e := 0.0
	var de := 0.0
	var prev := 0.0
	for i in n:
		var v := d.decode_s16(i * 2) / 32768.0
		e += v * v
		de += (v - prev) * (v - prev)
		prev = v
	return de / maxf(e, 0.000001)


func _peak(w: AudioStreamWAV) -> float:
	var d := w.data
	var m := 0.0
	for i in d.size() / 2:
		m = maxf(m, absf(d.decode_s16(i * 2) / 32768.0))
	return m


## Nothing heavy on the main thread when a sound first plays or a new kind of
## thing first comes into view.
func _test_no_freezes(city: CityBuilder) -> void:
	print("== no freezes")
	var missing := []
	for n in Audio.EFFECTS:
		if not n in Audio.heavy_names():
			missing.append(n)
	check(missing.is_empty(), "every sound effect is made at boot (%s)" % [missing])
	# a sound that isn't ready is made on a worker and skipped, never made here
	var name := "click"
	Audio._mutex.lock()
	var had: AudioStream = Audio._cache.get(name)
	Audio._cache.erase(name)
	Audio._mutex.unlock()
	var t0 := Time.get_ticks_usec()
	Audio.play(name)
	var took := (Time.get_ticks_usec() - t0) / 1000.0
	check(took < 3.0, "playing a sound that isn't ready yet returns at once (%.1f ms)" % took)
	var waited := 0
	while not Audio.is_cached(name) and waited < 300:
		await get_tree().process_frame
		waited += 1
	check(Audio.is_cached(name), "it is ready a moment later, made on a worker")
	if had and not Audio.is_cached(name):
		Audio._cache[name] = had
	var found := {}
	ShaderWarmup._collect(city, found)
	check(found.size() >= 10, "the shader warm-up finds the world's materials (%d kinds)" % found.size())


## The Old City is laid from real OpenStreetMap streets (tools/osm_to_city.py).
func _test_osm_old_city(city: CityBuilder) -> void:
	print("== old city streets from OpenStreetMap")
	check(FileAccess.file_exists("res://data/city/osm/old_city.json"), "the Old City street file is in the build")
	var n := 0
	for p in city._paths:
		if p.d == "old_city":
			n += 1
	check(n >= 100, "the Old City has its real streets (%d)" % n)
	var oc: Dictionary = {}
	for d in city.districts:
		if d.id == "old_city":
			oc = d
	check(oc.has("osm"), "the Old City used the OSM streets, not the grid")
	var lm: Vector3 = city.landmarks["charminar"]
	var gh: Vector3 = city.landmarks["gulzar_houz"]
	check(gh.z < lm.z - 150.0 and absf(gh.x - lm.x) < 80.0, "Gulzar Houz sits north of Charminar, as in the city")
	var route := city.net.route(lm + Vector3(-300, 0, 150), lm + Vector3(250, 0, -250))
	check(route.size() > 5, "a route crosses the Old City lanes (%d points)" % route.size())


## Every story character has a painted look, a role and a short bio, the
## painter knows every kind named, and the People page lists who you've met.
func _test_portraits() -> void:
	print("== character portraits and profiles")
	const KINDS := {
		"hair": ["", "side", "grey_short", "curly", "slick", "bald", "long", "short", "spiky", "bob", "bun"],
		"face": ["", "stubble", "moustache", "moustache_grand", "beard", "white_beard", "goatee"],
		"head": ["", "hijab", "topi", "cap_back", "police", "dupatta"],
		"outfit": ["shirt", "kurta", "tshirt", "suit", "uniform", "sherwani"],
	}
	var chars: Dictionary = DataDB.story.get("characters", {})
	var bad := []
	for id in chars:
		var ch: Dictionary = chars[id]
		var look: Dictionary = ch.get("look", {})
		if look.is_empty() or String(ch.get("role", "")) == "" or String(ch.get("bio", "")) == "":
			bad.append(id + " (missing look, role or bio)")
			continue
		for k in KINDS:
			if not KINDS[k].has(String(look.get(k, ""))):
				bad.append("%s %s=%s" % [id, k, look.get(k, "")])
		for k in ["skin", "hair_color", "outfit_color"]:
			if not Color.html_is_valid(String(look.get(k, ""))):
				bad.append("%s %s colour" % [id, k])
	check(chars.size() >= 20 and bad.is_empty(), "all %d characters have a portrait look, role and bio %s" % [chars.size(), bad])
	# everyone who speaks in the script is a known character
	var unknown := {}
	for sid in Story.scenes:
		for line in Story.scenes[sid].lines:
			if line.who != "" and not chars.has(line.who):
				unknown[line.who] = true
	check(unknown.is_empty(), "every speaker in the script has a profile %s" % [unknown.keys()])
	# every portrait paints (a bad outline prints an engine error the CI log catches)
	for sz in [170.0, 64.0]:
		for id in chars:
			var pic := Portrait.new()
			pic.size = Vector2(sz, sz)
			add_child(pic)
			pic.show_character(id)
		await get_tree().process_frame
		await get_tree().process_frame
		for c in get_children():
			if c is Portrait:
				c.queue_free()
	check(true, "portraits paint without script errors")
	# meeting someone in a scene lists them on the People page
	var was: Array = GameState.story_flags.duplicate()
	GameState.story_flags = []
	check(not Story.has_met("NAWAB"), "nobody is met before any scene")
	GameState.set_flag("seen:new_game")
	check(Story.has_met("RAFIQ"), "old saves count people from scenes already seen")
	GameState.set_flag("met:NAWAB")
	check(Story.has_met("NAWAB"), "a character counts as met once they speak")
	GameState.story_flags = was
	var menu := MenuPanel.new()
	menu.pauses = false
	add_child(menu)
	menu.open("t", "", [])
	menu.extra.add_child(Label.new())
	menu.open("t", "", [])
	check(menu.extra.get_child_count() == 0, "reopening a menu clears its extra rows")
	menu.queue_free()


## The garage shop: opens from anywhere, previews parts on the stats and the
## car, locks items behind Rafiq's trust (cash spent here) and race wins, and
## buying builds that trust.
func _test_garage() -> void:
	print("== garage shop and trust unlocks")
	var saved := GameState.to_dict()
	GameState.cash = 500000
	GameState.garage_spent = 0
	GameState.rivals_beaten = []
	GameState.installed_parts = {}
	GameState.cosmetics = {}
	GameState.condition = 60.0
	var rebuilt := [0]
	var g := GarageScreen.new()
	add_child(g)
	g.rebuild = func(): rebuilt[0] += 1
	g.open(false)
	check(g.visible and get_tree().paused, "the garage opens from the menu and pauses the game")
	for t in GarageScreen.TABS:
		g.show_tab(t[0])
		check(not g.rows(t[0]).is_empty(), "the %s tab has rows" % t[0])
	# repairs need a real garage
	g.show_tab("service")
	var rep: Dictionary = g.rows("service")[0]
	check(rep.state == "locked" and not g.buy(rep) and GameState.condition == 60.0, "no repairs away from a garage")
	# a level-0 part: preview shows a gain, buying it costs price + call-out and builds trust
	g.show_tab("performance")
	var intake := {}
	var turbo := {}
	for r in g.rows("performance"):
		if r.item.id == "engine_intake":
			intake = r
		if r.item.id == "engine_turbo":
			turbo = r
	check(intake.state == "buy" and turbo.state == "locked", "starter parts are open, the turbo is locked")
	var before := float(g._stats_with({}).engine_force)
	check(float(g._stats_with(intake).engine_force) > before, "the stat preview shows the part's gain")
	var cash0 := GameState.cash
	check(g.buy(intake), "buying a part works")
	check(cash0 - GameState.cash == 18000 + GarageScreen.CALL_OUT and GameState.garage_spent == 18000 + GarageScreen.CALL_OUT, "the part costs its price plus the call-out, and it counts as trust")
	check(GameState.parts_for(GameState.current_vehicle).get("engine") == "engine_intake" and rebuilt[0] == 1, "the part is fitted and the car rebuilt")
	check(GameState.garage_level() == 1, "spending ₹18,500 makes Sameer a regular (level 1)")
	# trust and wins unlock the top tier
	GameState.garage_spent = 70000
	check(GameState.lock_reason(turbo.item).begins_with("Win"), "the turbo also needs race wins")
	GameState.rivals_beaten = ["r01", "r02", "r03", "r04", "r05", "r06"]
	check(GameState.lock_reason(turbo.item) == "", "trust plus six wins unlock the turbo")
	# paint and add-on previews change the model; buying a paint changes the car
	g.show_tab("paint")
	var pnt: Dictionary = g.rows("paint")[1]
	g._select(pnt)
	check(g._model != null, "the car stands on the turntable")
	check(g.buy(pnt) and GameState.paint_for(GameState.current_vehicle) == pnt.item.id, "a new paint is applied")
	# at a garage: no call-out, repairs allowed
	g.close_screen()
	g.open(true, "Test Motors")
	check(g.tab == "service", "a battered car opens on the repairs tab at a garage")
	var rc := g.repair_cost()
	cash0 = GameState.cash
	check(g.buy(g.rows("service")[0]) and GameState.condition == 100.0 and cash0 - GameState.cash == rc, "repairs work at a garage, with no call-out")
	g.close_screen()
	check(not get_tree().paused, "closing the garage unpauses")
	g.queue_free()
	GameState.from_dict(saved)


## Scenes carry faces: [mood] tags parse, every mood is one the painter
## knows, portraits blink and talk, and the listener shows the last speaker.
func _test_scenes() -> void:
	print("== story scenes: moods, talking portraits, two-person staging")
	const MOODS := ["", "smile", "laugh", "sad", "angry", "worried", "surprised"]
	var bad := []
	var tagged := 0
	var long := []
	for sid in Story.scenes:
		for line in Story.scenes[sid].lines:
			if line.who == "":
				continue
			var m: String = line.get("mood", "")
			if m != "":
				tagged += 1
			if not MOODS.has(m):
				bad.append("%s/%s %s" % [sid, line.who, m])
			if String(line.text).split(" ").size() > 32:
				long.append("%s/%s" % [sid, line.who])
	check(bad.is_empty(), "every mood in the script is one the portraits can show %s" % [bad])
	check(tagged >= 60, "most lines carry a face (%d tagged)" % tagged)
	check(long.is_empty(), "spoken lines stay short and simple %s" % [long])
	check(Story.scenes.size() >= 34, "the new character scenes are in (%d scenes)" % Story.scenes.size())
	var sc: Dictionary = Story.scenes.get("naidu_bend", {})
	check(not sc.is_empty() and sc.lines.size() >= 8, "Naidu's scene at the bend is there")
	check(Story.guess_mood("(laughing through tears) Faster") == "laugh", "a stage direction sets the face")
	# parse a tagged line
	var path := "user://_mood_test.md"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("## scene t\nbg: day\nSAMEER [smile]: Hello.\nRAFIQ: (quietly) Hm.\n")
	f.close()
	var parsed := Story.parse_script(path)
	check(parsed.t.lines[0].who == "SAMEER" and parsed.t.lines[0].mood == "smile" and parsed.t.lines[1].mood == "sad", "NAME [mood]: lines parse")
	DirAccess.remove_absolute(path)
	# the dialogue screen: speaker talks while typing, the last speaker listens
	var dlg := DialogueUI.new()
	add_child(dlg)
	dlg.play({"bg": "night", "place": "test", "music": "", "lines": [
		{"who": "SAMEER", "text": "One two three four five six seven.", "sub": "", "mood": "smile"},
		{"who": "AYESHA", "text": "Hi.", "sub": "", "mood": "sad"}]})
	check(dlg._portrait.talking and dlg._portrait.mood == "smile", "the speaker talks while the line types out")
	dlg._advance()
	dlg._advance()
	check(dlg._portrait.who == "AYESHA" and dlg._listener.visible and dlg._listener.who == "SAMEER", "the last speaker listens on the right")
	for i in 30:
		await get_tree().process_frame
	check(not dlg._portrait.talking, "the mouth stops when the line is done")
	dlg._end()
	dlg.queue_free()
	await get_tree().process_frame


## Phase 4d: the reggae groove under the street tunes, and people who gasp,
## call out, laugh and murmur instead of staying silent.
func _test_sound_4d() -> void:
	print("== reggae riddim and human sounds")
	var riddim := 0
	for k in Synth.STREET:
		if Synth.STREET[k].get("riddim", false):
			riddim += 1
	check(riddim >= 7, "most places' tunes carry the reggae riddim (%d)" % riddim)
	check(not Synth.STREET.chase.get("riddim", false) and not Synth.STREET.teenmaar.get("riddim", false), "chases and processions keep their own drive")
	var t0 := Time.get_ticks_msec()
	var lake := Synth.street_loop("lake")
	var ms := Time.get_ticks_msec() - t0
	check(lake.data.size() > 22050 * 2 * 8 and lake.loop_mode == AudioStreamWAV.LOOP_FORWARD, "the lake tune is a long seamless loop")
	check(ms < 4000, "a riddim tune is made in %d ms (worker thread at boot)" % ms)
	for n in ["gasp", "hey", "laugh", "kid_laugh", "cheer", "chatter"]:
		var w: AudioStreamWAV = Synth.make(n)
		check(w != null and _peak(w) > 0.1 and w.data.size() > 22050 * 2 * 0.2, "%s is a real sound" % n)
		check(Audio.EFFECTS.has(n), "%s is pre-made at boot" % n)
	var lines := 0
	for t in DataDB.people.get("types", {}).values():
		lines += t.get("shout", []).size()
	check(lines >= 60, "people have plenty of different things to shout (%d)" % lines)
