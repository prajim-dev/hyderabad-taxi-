extends Node
## Player settings and input map. Registers every input action in code so the
## project file stays simple and controls stay remappable.

signal changed

const PATH := "user://settings.json"

var data := {
	"quality": "auto",          # auto | low | medium | high
	"render_scale": 0.0,        # 0 = use the preset's value
	"master_volume": 0.9,
	"music_volume": 0.6,
	"sfx_volume": 0.9,
	"mouse_sensitivity": 0.25,
	"invert_y": false,
	"steering_assist": true,
	"show_fps": false,
	"gps_line": true,           # chevrons painted on the road along the GPS route
	"hints": true,              # first-drive tips
	"drive_music": true,        # each area's street tune while driving
	"subtitles": true,
	"touch_steering": "buttons", # buttons | tilt
	"language": "en",
	"voice": true,              # speak story lines with the device voice
	"weather": true,            # monsoon showers
	"dreamy_fx": true,          # light trails, speed streaks and the flow state
}

const PRESETS := {
	# every preset keeps sun shadows and anti-aliasing now: they are what make
	# the world read in 3D. Low trades resolution (upscaled with FSR) instead.
	"low": {"render_scale": 0.8, "shadows": true, "shadow_dist": 70.0, "msaa": 0, "fxaa": true, "traffic": 8, "pedestrians": 12, "draw_distance": 160.0, "post": 1},
	"medium": {"render_scale": 0.9, "shadows": true, "shadow_dist": 110.0, "msaa": 0, "fxaa": true, "traffic": 14, "pedestrians": 20, "draw_distance": 260.0, "post": 2},
	"high": {"render_scale": 1.0, "shadows": true, "shadow_dist": 150.0, "msaa": 2, "fxaa": false, "traffic": 22, "pedestrians": 28, "draw_distance": 400.0, "post": 2},
}

## action name -> list of default events (keys, mouse buttons, joypad buttons/axes)
const ACTIONS := {
	"accelerate": [KEY_W, KEY_UP, [JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"brake": [KEY_S, KEY_DOWN, [JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"steer_left": [KEY_A, KEY_LEFT, [JOY_AXIS_LEFT_X, -1.0]],
	"steer_right": [KEY_D, KEY_RIGHT, [JOY_AXIS_LEFT_X, 1.0]],
	"handbrake": [KEY_SPACE, JOY_BUTTON_A],
	"nitro": [KEY_SHIFT, JOY_BUTTON_B],
	"horn": [KEY_H, JOY_BUTTON_LEFT_SHOULDER],
	"interact": [KEY_E, KEY_ENTER, JOY_BUTTON_X],
	"camera_switch": [KEY_C, JOY_BUTTON_Y],
	"look_back": [KEY_Q, JOY_BUTTON_RIGHT_STICK],
	"look_left": [[JOY_AXIS_RIGHT_X, -1.0]],
	"look_right": [[JOY_AXIS_RIGHT_X, 1.0]],
	"look_up": [[JOY_AXIS_RIGHT_Y, -1.0]],
	"look_down": [[JOY_AXIS_RIGHT_Y, 1.0]],
	"map": [KEY_M, JOY_BUTTON_BACK],
	"pause": [KEY_ESCAPE, KEY_P, JOY_BUTTON_START],
	"reset_car": [KEY_R, JOY_BUTTON_DPAD_UP],
	"answer_yes": [KEY_Y, KEY_1, JOY_BUTTON_DPAD_LEFT],
	"answer_no": [KEY_N, KEY_2, JOY_BUTTON_DPAD_RIGHT],
}

var preset := {}


func _ready() -> void:
	_register_actions()
	load_settings()
	apply()


func _register_actions() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for def in ACTIONS[action]:
			var ev: InputEvent
			if def is Array:
				var a := InputEventJoypadMotion.new()
				a.axis = def[0]
				a.axis_value = def[1]
				ev = a
			elif def >= KEY_SPACE:
				var k := InputEventKey.new()
				k.physical_keycode = def
				ev = k
			else:
				var b := InputEventJoypadButton.new()
				b.button_index = def
				ev = b
			InputMap.action_add_event(action, ev)


## `-- --phone` on the command line runs a desktop build the way a phone
## does (touch controls, phone quality), for testing.
static func emulate_phone() -> bool:
	return "--phone" in OS.get_cmdline_user_args()


func detect_quality() -> String:
	if OS.has_feature("mobile") or emulate_phone():
		return "medium"
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	if adapter.contains("intel") or adapter.contains("uhd") or adapter.contains("llvmpipe"):
		return "low"
	return "high"


func quality_name() -> String:
	return detect_quality() if data.quality == "auto" else String(data.quality)


func apply() -> void:
	preset = PRESETS.get(quality_name(), PRESETS.medium).duplicate()
	if float(data.render_scale) > 0.0:
		preset.render_scale = float(data.render_scale)
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = preset.render_scale
		# FSR upscaling keeps edges crisp when rendering below native resolution
		var fsr: bool = float(preset.render_scale) < 0.99 and RenderingServer.get_current_rendering_method() == "forward_plus"
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if fsr else Viewport.SCALING_3D_MODE_BILINEAR
		vp.msaa_3d = preset.msaa
		var fxaa := bool(preset.get("fxaa", false)) and RenderingServer.get_current_rendering_method() != "gl_compatibility"
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	_set_bus_volume("Master", data.master_volume)
	changed.emit()


func _set_bus_volume(bus_name: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))


func set_value(key: String, value) -> void:
	data[key] = value
	apply()
	save_settings()


func load_settings() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		for k in parsed:
			if data.has(k):
				data[k] = parsed[k]


func save_settings() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


## Safe graphics (OpenGL) or the standard renderer. Takes effect next launch.
func graphics_label() -> String:
	var want := "safe (OpenGL)" if BootGuard.safe_mode() else "standard"
	var now := "safe (OpenGL)" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "standard"
	return "Graphics: %s%s" % [want, "" if want == now else " (after a restart)"]


func toggle_safe_graphics() -> void:
	BootGuard.set_safe_mode(not BootGuard.safe_mode())


## Phone-style controls (on-screen pedals, drag to look) only on phones and
## tablets. A Windows laptop with a touchscreen still gets mouse look.
func touch_ui() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios") or emulate_phone()
