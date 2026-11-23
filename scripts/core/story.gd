extends Node
## Story director. Parses data/story/script.md into scenes, plays them when a
## trigger fires (new game, mission done, rival beaten, crew beaten, totalled)
## and tracks chapter missions. The world's dialogue UI listens to scene_requested.

signal scene_requested(scene: Dictionary)
signal mission_progress(mission_id: String, done: int, total: int)
signal chapter_changed(chapter: int)

var scenes := {}          # id -> {id, bg, music, place, lines: [{who, text, sub}]}
var queue: Array = []     # scenes waiting to be shown
var playing := false
var mission_counts := {}  # mission id -> progress count


func _ready() -> void:
	var path: String = DataDB.story.get("script", "res://data/story/script.md")
	scenes = parse_script(path)


static func parse_script(path: String) -> Dictionary:
	var out := {}
	if not FileAccess.file_exists(path):
		push_warning("Story: script missing at %s" % path)
		return out
	var text := FileAccess.get_file_as_string(path)
	var cur: Dictionary = {}
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("## scene "):
			var id := line.substr(9).strip_edges()
			cur = {"id": id, "bg": "", "music": "", "place": "", "lines": []}
			out[id] = cur
			continue
		if cur.is_empty() or line == "" or line == "---":
			continue
		if line.begins_with("## ") or line.begins_with("# "):
			cur = {}
			continue
		if line.begins_with("bg:"):
			cur.bg = line.substr(3).strip_edges()
		elif line.begins_with("music:"):
			cur.music = line.substr(6).strip_edges()
		elif line.begins_with("place:"):
			cur.place = line.substr(6).strip_edges()
		elif line.begins_with(">"):
			cur.lines.append({"who": "", "text": line.substr(1).strip_edges(), "sub": ""})
		else:
			var colon := line.find(":")
			var head := line.substr(0, colon).strip_edges() if colon > 0 else ""
			# "NAME:" or "NAME [mood]:"
			var mood := ""
			var br := head.find("[")
			if br > 0 and head.ends_with("]"):
				mood = head.substr(br + 1, head.length() - br - 2).strip_edges().to_lower()
				head = head.substr(0, br).strip_edges()
			if head != "" and head == head.to_upper() and not head.contains(" "):
				var body := line.substr(colon + 1).strip_edges()
				var sub := ""
				var split := body.find(" // ")
				if split >= 0:
					sub = body.substr(split + 4).strip_edges()
					body = body.substr(0, split).strip_edges()
				if mood == "":
					mood = guess_mood(body)
				cur.lines.append({"who": head, "text": body, "sub": sub, "mood": mood})
	return out


func character(who: String) -> Dictionary:
	return DataDB.story.get("characters", {}).get(who, {"name": who.capitalize(), "color": "#dedad0"})


## A face for a line with no [mood] tag, read from its stage direction.
static func guess_mood(text: String) -> String:
	var t := text.to_lower()
	if not t.begins_with("("):
		return ""
	for pair in [["laugh", "laugh"], ["smil", "smile"], ["grin", "smile"], ["tears", "sad"], ["quiet", "sad"],
			["shak", "worried"], ["angr", "angry"], ["shout", "angry"], ["surpris", "surprised"]]:
		if t.contains(pair[0]):
			return pair[1]
	return ""


## True once the player has seen this character speak in a scene. Saves made
## before "met:" flags existed count everyone who speaks in a scene already seen.
func has_met(who: String) -> bool:
	if GameState.has_flag("met:" + who):
		return true
	for t in DataDB.story.get("triggers", []):
		if not GameState.has_flag("seen:" + String(t.when)):
			continue
		for sid in t.scenes:
			for line in scenes.get(sid, {}).get("lines", []):
				if line.who == who:
					GameState.set_flag("met:" + who)
					return true
	return false


func chapter_info(ch: int) -> Dictionary:
	for c in DataDB.story.get("chapters", []):
		if int(c.id) == ch:
			return c
	return {}


## Fire a trigger such as "rival_beaten:r05". Queues any matching scenes.
func fire(trigger: String) -> void:
	for t in DataDB.story.get("triggers", []):
		if t.when != trigger:
			continue
		var once_flag := "seen:" + trigger
		if GameState.has_flag(once_flag) and not trigger.begins_with("totalled"):
			continue
		GameState.set_flag(once_flag)
		if t.has("flag"):
			GameState.set_flag(t.flag)
		if t.has("chapter") and int(t.chapter) > GameState.chapter:
			GameState.chapter = int(t.chapter)
			chapter_changed.emit(GameState.chapter)
		for sid in t.scenes:
			if scenes.has(sid):
				queue.append(scenes[sid])
	_next()


func _next() -> void:
	if playing or queue.is_empty():
		return
	playing = true
	scene_requested.emit(queue.pop_front())


## The dialogue UI calls this when a scene finishes.
func scene_finished() -> void:
	playing = false
	_next()


func is_busy() -> bool:
	return playing or not queue.is_empty()


# ---------------------------------------------------------------- missions

func active_missions() -> Array:
	var out := []
	for m in DataDB.missions:
		if int(m.chapter) <= GameState.chapter and not GameState.has_flag("mission:" + m.id):
			out.append(m)
	return out


## Report a game event; matching active missions advance.
## kind: "fare", "service:<type>", "arrive:<district>"
func report(kind: String, info := {}) -> void:
	for m in active_missions():
		var hit := false
		match m.type:
			"fare":
				hit = kind == "fare"
			"service":
				hit = kind == "service:" + str(m.service)
			"escort":
				hit = kind == "escort:" + str(m.id)
		if not hit:
			continue
		var total := int(m.get("count", 1))
		mission_counts[m.id] = int(mission_counts.get(m.id, 0)) + 1
		mission_progress.emit(m.id, mission_counts[m.id], total)
		if mission_counts[m.id] >= total:
			GameState.set_flag("mission:" + m.id)
			if int(m.get("reward", 0)) > 0:
				GameState.add_cash(int(m.reward), m.title)
			GameState.message.emit("Mission complete: %s" % m.title, "mission")
			fire("mission_done:" + m.id)


func crew_beaten(crew_id: String) -> bool:
	for rv in DataDB.rivals_of_crew(crew_id):
		if not GameState.rivals_beaten.has(rv.id):
			return false
	return true


## Called by the race manager after a win.
func on_rival_beaten(rival_id: String) -> void:
	if not GameState.rivals_beaten.has(rival_id):
		GameState.rivals_beaten.append(rival_id)
	fire("rival_beaten:" + rival_id)
	var rv := DataDB.rival(rival_id)
	if rv.is_empty():
		return
	if crew_beaten(rv.crew):
		for c in DataDB.crews:
			if c.id == rv.crew:
				for d in c.get("unlocks", []):
					GameState.set_flag("unlocked:" + d)
		fire("crew_beaten:" + rv.crew)


func district_unlocked(id: String) -> bool:
	var d := DataDB.district(id)
	return bool(d.get("unlocked", false)) or GameState.has_flag("unlocked:" + id)


## Rivals the player may challenge now: crew of the current chapter (or earlier),
## not yet beaten, in order. The final rival needs all the others.
func available_rivals() -> Array:
	var out := []
	for c in DataDB.crews:
		if int(c.chapter) > GameState.chapter:
			continue
		for rv in DataDB.rivals_of_crew(c.id):
			if GameState.rivals_beaten.has(rv.id):
				continue
			var is_leader: bool = rv.id == c.leader
			var others_done := true
			for o in DataDB.rivals_of_crew(c.id):
				if o.id != c.leader and o.id != rv.id and not GameState.rivals_beaten.has(o.id):
					others_done = false
			if is_leader and not others_done:
				continue
			out.append(rv)
			break   # one rival at a time per crew, in order
	return out
