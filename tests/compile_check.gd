extends Node
## Compiles every script with autoloads present and prints errors.
## Run: godot --headless --path . res://tests/compile_check.tscn

func _ready() -> void:
	var bad := 0
	for p in _files("res://scripts"):
		var s = load(p)
		if s == null or (s is GDScript and not s.can_instantiate()):
			bad += 1
			printerr("BAD ", p)
	print("compile check: %d bad" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _files(dir: String) -> Array:
	var out := []
	var d := DirAccess.open(dir)
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in d.get_directories():
		out.append_array(_files(dir + "/" + sub))
	return out
