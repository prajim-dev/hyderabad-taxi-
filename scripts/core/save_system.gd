extends Node
## Autosave (slot 0) plus three manual slots. Every write keeps a .bak copy of
## the previous file, so a crash mid-write never loses progress.

signal saved(slot: int)

const DIR := "user://saves"
const SLOTS := 3

var autosave_interval := 180.0
var _timer := 0.0
var enabled := false   # turned on while a career is being played


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


func _process(delta: float) -> void:
	if not enabled:
		return
	_timer += delta
	if _timer >= autosave_interval:
		_timer = 0.0
		autosave()


func path_for(slot: int) -> String:
	return "%s/slot_%d.json" % [DIR, slot]


func autosave() -> void:
	save(0)


func save(slot: int) -> bool:
	var p := path_for(slot)
	if FileAccess.file_exists(p):
		DirAccess.copy_absolute(p, p + ".bak")
	var data := GameState.to_dict()
	data["saved_at"] = Time.get_datetime_string_from_system()
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		push_error("Save failed: %s" % p)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	saved.emit(slot)
	return true


func _read(p: String):
	if not FileAccess.file_exists(p):
		return null
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else null


func load_slot(slot: int) -> bool:
	var p := path_for(slot)
	var d = _read(p)
	if d == null:
		d = _read(p + ".bak")
	if d == null:
		return false
	GameState.from_dict(d)
	return true


func summary(slot: int) -> Dictionary:
	var d = _read(path_for(slot))
	if d == null:
		return {}
	return {
		"cash": d.get("cash", 0), "day": d.get("day", 1), "rivals": d.get("rivals_beaten", []).size(),
		"saved_at": d.get("saved_at", ""), "district": d.get("district", "old_city"),
		"text": "Day %d · ₹%d · %d rivals · %s" % [int(d.get("day", 1)), int(d.get("cash", 0)), d.get("rivals_beaten", []).size(), String(d.get("saved_at", "")).replace("T", " ")],
	}


func latest_slot() -> int:
	var best := -1
	var best_time := ""
	for s in range(0, SLOTS + 1):
		var info := summary(s)
		if info.is_empty():
			continue
		if String(info.saved_at) > best_time:
			best_time = info.saved_at
			best = s
	return best


func _notification(what: int) -> void:
	# Quick resume on phones: Android may close a paused app at any time.
	if enabled and (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST):
		autosave()
