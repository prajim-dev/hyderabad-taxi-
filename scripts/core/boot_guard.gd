extends Node
## Start-up crash guard and safe graphics.
##
## Some phone and laptop graphics drivers crash the first time the game draws
## its 3D world, before any script can catch it. So each launch notes how far
## it got (user://boot.json). If the last launch never reached the city, the
## game was killed on the way: this launch switches to safe graphics (the
## simpler OpenGL renderer and the Low preset) through user://override.cfg,
## which Godot reads before it opens the window
## (application/config/project_settings_override). Players can switch back in
## Settings, and the main menu says what happened.
##
## The stage reached is also printed to the log (user://logs/godot.log, kept
## on phones too), so a report from a player says where a launch stopped.

const STATE := "user://boot.json"
const OVERRIDE := "user://override.cfg"
const PLAY_OK_S := 45.0   # this long in the city counts as a good launch

var _notice_key := ""      # a recovery to tell the player about in the main menu
var _carry := {}           # kept in boot.json until the menu has shown it
var previous := {}          # what the last launch recorded
var _stage := ""
var _play_t := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# automated tests run headless and are often stopped on purpose
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	previous = _read()
	var crashed: bool = not previous.is_empty() and not bool(previous.get("clean", true)) \
			and String(previous.get("stage", "")) != "playing"
	if crashed:
		var stage := String(previous.get("stage", "?"))
		print("BootGuard: the last launch stopped at '%s'." % stage)
		if not safe_mode():
			set_safe_mode(true)
			_notice_key = "safe"
			# on a computer, start again at once with the safe renderer; a phone
			# can't relaunch itself, so it uses safe graphics from the next start
			if OS.has_feature("pc"):
				_carry = {"notice": _notice_key}
				_write(_carry)
				OS.set_restart_on_exit(true, OS.get_cmdline_args())
				get_tree().quit.call_deferred()
				return
		elif Settings.data.quality != "low":
			Settings.set_value("quality", "low")
			_notice_key = "low"
	elif String(previous.get("notice", "")) != "":
		_notice_key = String(previous.notice)
	_carry = {"notice": _notice_key} if _notice_key != "" else {}
	mark("boot")
	print("BootGuard: %s renderer, %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])


func _process(delta: float) -> void:
	if _play_t < 0.0:
		return
	_play_t += delta
	if _play_t > PLAY_OK_S:
		_play_t = -1.0
		mark("playing")


## Note how far this launch got: boot, intro, menu, loading, city, playing.
func mark(stage: String) -> void:
	if stage == _stage or DisplayServer.get_name() == "headless":
		return
	_stage = stage
	print("BootGuard: stage %s at %d ms" % [stage, Time.get_ticks_msec()])
	if stage == "city":
		_play_t = 0.0
	var d := {"stage": stage, "clean": false, "renderer": RenderingServer.get_current_rendering_method(),
		"version": String(ProjectSettings.get_setting("application/config/version", "")),
		"at": Time.get_datetime_string_from_system()}
	d.merge(_carry)
	_write(d)


## The line the main menu shows once after a recovery ("" when none).
func take_notice() -> String:
	var key := _notice_key
	_notice_key = ""
	_carry = {}
	match key:
		"safe":
			return "The game closed while starting last time, so it now uses safe graphics. You can switch back in Settings."
		"low":
			return "The game closed while starting again, so graphics are now on Low as well."
	return ""


func _notification(what: int) -> void:
	if _stage == "":
		return
	# a normal quit is never a crash, and neither is the phone closing the
	# game while it is in the background
	var clean := -1
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_PREDELETE, NOTIFICATION_APPLICATION_PAUSED]:
		clean = 1
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		clean = 0
	if clean >= 0:
		var d := _read()
		d["clean"] = clean == 1
		_write(d)


## True when this launch was started with safe graphics.
func safe_mode() -> bool:
	return FileAccess.file_exists(OVERRIDE)


## Safe graphics take effect at the next launch.
func set_safe_mode(on: bool) -> void:
	if on:
		var f := FileAccess.open(OVERRIDE, FileAccess.WRITE)
		if f:
			f.store_string("; written by the game: safe graphics after a crash on start-up\n[rendering]\n\n" +
				"renderer/rendering_method=\"gl_compatibility\"\nrenderer/rendering_method.mobile=\"gl_compatibility\"\n")
	elif FileAccess.file_exists(OVERRIDE):
		DirAccess.remove_absolute(OVERRIDE)


func _read() -> Dictionary:
	if not FileAccess.file_exists(STATE):
		return {}
	var f := FileAccess.open(STATE, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func _write(d: Dictionary) -> void:
	var f := FileAccess.open(STATE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()
