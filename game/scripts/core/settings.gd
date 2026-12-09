extends Node
## User settings (saved as JSON in the user folder) and input actions. Autoloaded as `Settings`.

const PATH := "user://settings.json"

var values: Dictionary = {
	"mouse_sensitivity": 0.085,   # playfield units per mouse count (relative mode)
	"mouse_mode": "relative",     # "relative" or "absolute"
	"invert_wheel": false,
	"power_step": 0.0,            # 0 = use data/tech/power_model.json
	"window_mode": "borderless",  # "windowed", "borderless", "exclusive"
	"vsync": false,
	"fps_cap": 0,                 # 0 = uncapped
	"render_scale": 1.0,
	"msaa": 1,                    # 0 off, 1 = 2x, 2 = 4x, 3 = 8x
	"glow": true,
	"quality": "high",            # "low", "medium", "high" or "custom"
	"shadows": true,              # ships shade themselves and darken the ground below
	"background_detail": true,    # 3D buildings and the cloud layer
	"heat_shimmer": true,         # the ground, trees and buildings waver in the hot air over lava
	"real_hills": true,           # stages whose map has real heights raise the ground into hills
	"effects_density": 1.0,       # 0..1 share of sparks and debris drawn
	"palette": "default",         # "default" or a palette named in data/assets.json ("colorblind")
	"background_brightness": 1.0,
	"bindings": {},               # action -> ["key" or "mouse", code]; empty = defaults
	"screen_shake": 1.0,
	"damage_numbers": true,
	"volume_master": 0.8,
	"volume_sfx": 0.7,
	"volume_music": 0.5,
	"sfx_style": "new",           # "new" (recorded files) or "classic" (the first, simple tones)
	"music_style": "new",         # "new" (recorded tracks) or "classic" (the first loops, made in code)
}

signal changed

## Actions the player can rebind, with the name shown in the options.
const REBINDABLE := [["fire_1", "Weapon 1"], ["fire_2", "Weapon 2"], ["special", "Special weapon"],
		["power_weapons", "Power to weapons"], ["power_shields", "Power to shields"], ["pause", "Pause (Esc always works)"]]
const DEFAULT_BINDINGS := {
	"fire_1": ["mouse", MOUSE_BUTTON_LEFT], "fire_2": ["mouse", MOUSE_BUTTON_RIGHT], "special": ["mouse", MOUSE_BUTTON_MIDDLE],
	"power_weapons": ["mouse", MOUSE_BUTTON_WHEEL_UP], "power_shields": ["mouse", MOUSE_BUTTON_WHEEL_DOWN], "pause": ["key", KEY_ESCAPE],
}
const MOUSE_NAMES := {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB",
	MOUSE_BUTTON_WHEEL_UP: "Wheel up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel down", MOUSE_BUTTON_WHEEL_LEFT: "Wheel left",
	MOUSE_BUTTON_WHEEL_RIGHT: "Wheel right", MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5"}
const PRESETS := {
	"low": {"shadows": false, "msaa": 0, "glow": false, "render_scale": 0.75, "background_detail": false, "effects_density": 0.4, "heat_shimmer": false, "real_hills": false},
	"medium": {"shadows": true, "msaa": 1, "glow": true, "render_scale": 1.0, "background_detail": true, "effects_density": 0.7, "heat_shimmer": true, "real_hills": true},
	"high": {"shadows": true, "msaa": 2, "glow": true, "render_scale": 1.0, "background_detail": true, "effects_density": 1.0, "heat_shimmer": true, "real_hills": true},
}


func _ready() -> void:
	load_settings()
	_register_actions()


func set_value(key: String, v: Variant) -> void:
	values[key] = v
	changed.emit()


func load_settings() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (d is Dictionary):
		return
	for k: String in d:
		if not values.has(k):
			continue
		var cur: Variant = values[k]
		var v: Variant = d[k]
		# JSON numbers always come back as float.
		if cur is int and v is float:
			values[k] = int(v)
		elif typeof(cur) == typeof(v):
			values[k] = v


func save_settings() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(values, "\t"))


func apply_display() -> void:
	var win := get_window()
	match String(values["window_mode"]):
		"windowed":
			win.mode = Window.MODE_WINDOWED
		"exclusive":
			win.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		_:
			win.mode = Window.MODE_FULLSCREEN
	if values["vsync"]:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(values["fps_cap"])


func apply_preset(preset: String) -> void:
	if not PRESETS.has(preset):
		return
	for k: String in PRESETS[preset]:
		values[k] = PRESETS[preset][k]
	values["quality"] = preset
	changed.emit()


# ---------------------------------------------------------------- key bindings

## The binding of an action as ["key" or "mouse", code].
func binding_of(action: String) -> Array:
	var b: Variant = (values["bindings"] as Dictionary).get(action)
	if b is Array and (b as Array).size() == 2 and (b[0] == "key" or b[0] == "mouse"):
		return [b[0], int(b[1])]
	return DEFAULT_BINDINGS.get(action, ["key", KEY_NONE])


## Short readable name of what an action is bound to: "LMB", "Wheel up", "Space".
func binding_text(action: String) -> String:
	var b := binding_of(action)
	if b[0] == "mouse":
		return MOUSE_NAMES.get(b[1], "Mouse %d" % b[1])
	return OS.get_keycode_string(b[1])


## Binds an action. If another action already used that key or button, the two swap.
func set_binding(action: String, kind: String, code: int) -> void:
	var old := binding_of(action)
	var bindings: Dictionary = values["bindings"]
	for entry: Array in REBINDABLE:
		var other: String = entry[0]
		if other != action and binding_of(other) == [kind, code]:
			bindings[other] = old
	bindings[action] = [kind, code]
	apply_bindings()
	changed.emit()


func reset_bindings() -> void:
	values["bindings"] = {}
	apply_bindings()
	changed.emit()


func apply_bindings() -> void:
	for entry: Array in REBINDABLE:
		var action: String = entry[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var b := binding_of(action)
		if b[0] == "mouse":
			_mouse_action(action, b[1])
		else:
			_key_action(action, b[1])
	# Esc always pauses, whatever else is bound, so the menu can never be locked away.
	if binding_of("pause") != ["key", KEY_ESCAPE]:
		_key_action("pause", KEY_ESCAPE)


## Every gameplay input goes through an action; the rebindable ones come from the settings.
func _register_actions() -> void:
	apply_bindings()
	_key_action("debug_overlay", KEY_F3)
	_key_action("debug_stress", KEY_F4)
	_key_action("debug_invincible", KEY_F5)
	_key_action("debug_reload", KEY_F6)
	_key_action("debug_next_level", KEY_PAGEDOWN)
	_key_action("debug_prev_level", KEY_PAGEUP)


func _mouse_action(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button as MouseButton
	InputMap.action_add_event(action, ev)


func _key_action(action: String, key: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key as Key
	InputMap.action_add_event(action, ev)
