class_name SettingsPanel
extends VBoxContainer
## The options menu: controls (with rebinding), video, audio and accessibility, on tabs.
## Used by the pause menu and the main menu. Changes apply at once and are saved by the caller.

signal display_changed

const TABS := ["Controls", "Video", "Audio", "Accessibility"]
const MSAA_NAMES := ["Off", "2x", "4x", "8x"]
const WINDOW_MODES := [["borderless", "Borderless fullscreen"], ["exclusive", "Exclusive fullscreen"], ["windowed", "Windowed"]]
const QUALITY := [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["custom", "Custom"]]
const PALETTES := [["default", "Default"], ["colorblind", "Colour-blind safe (blue = yours, orange = theirs)"]]

var _tab: int = 0
var _tab_buttons: Array[Button] = []
var _page: VBoxContainer
var _capture_action: String = ""   # the action waiting for a key or button press
var _capture_button: Button


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	custom_minimum_size = Vector2(560, 0)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	add_child(tabs)
	for i in TABS.size():
		var b := UiTheme.button(TABS[i], _show_tab.bind(i), 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		tabs.add_child(b)
		_tab_buttons.append(b)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 7)
	_page.custom_minimum_size = Vector2(0, 430)
	add_child(_page)
	_show_tab(0)
	visibility_changed.connect(_cancel_capture)


func _show_tab(index: int) -> void:
	_cancel_capture()
	_tab = index
	for i in _tab_buttons.size():
		_tab_buttons[i].set_pressed_no_signal(i == index)
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	match index:
		0:
			_build_controls()
		1:
			_build_video()
		2:
			_build_audio()
		3:
			_build_accessibility()


# ---------------------------------------------------------------- pages

func _build_controls() -> void:
	_slider("Mouse sensitivity", "mouse_sensitivity", 0.02, 0.3, 0.005, "%.3f")
	_check("Absolute mouse mode (ship follows the cursor)", String(Settings.values["mouse_mode"]) == "absolute",
			func(on: bool) -> void: Settings.set_value("mouse_mode", "absolute" if on else "relative"))
	_check("Swap the two power-shift bindings", bool(Settings.values["invert_wheel"]),
			func(on: bool) -> void: Settings.set_value("invert_wheel", on))
	_page.add_child(HSeparator.new())
	for entry: Array in Settings.REBINDABLE:
		var action: String = entry[0]
		var row := HBoxContainer.new()
		var l := UiTheme.label(entry[1], 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(250, 34)
		b.text = Settings.binding_text(action)
		b.pressed.connect(_start_capture.bind(action, b))
		row.add_child(b)
		_page.add_child(row)
	_page.add_child(UiTheme.label("Click a binding, then press the key or mouse button to use. Esc cancels and always pauses.", 13, UiTheme.DIM))
	_page.add_child(UiTheme.button("Reset controls to defaults", func() -> void:
		Settings.reset_bindings()
		_show_tab(0), 36))


func _build_video() -> void:
	_option("Quality preset", QUALITY, String(Settings.values["quality"]), func(v: String) -> void:
		if v != "custom":
			Settings.apply_preset(v)
			display_changed.emit()
			_show_tab.call_deferred(1))
	_option("Window", WINDOW_MODES, String(Settings.values["window_mode"]), func(v: String) -> void:
		Settings.set_value("window_mode", v)
		display_changed.emit())
	_check("VSync", bool(Settings.values["vsync"]), func(on: bool) -> void:
		Settings.set_value("vsync", on)
		display_changed.emit())
	var caps: Array = []
	for c: int in [0, 60, 120, 144, 165, 240]:
		caps.append([str(c), "Uncapped" if c == 0 else str(c)])
	_option("Framerate cap", caps, str(int(Settings.values["fps_cap"])), func(v: String) -> void:
		Settings.set_value("fps_cap", int(v))
		display_changed.emit())
	_page.add_child(HSeparator.new())
	_slider("Render scale", "render_scale", 0.5, 1.5, 0.05, "", true)
	var aa: Array = []
	for i in MSAA_NAMES.size():
		aa.append([str(i), MSAA_NAMES[i]])
	_option("Anti-aliasing (MSAA)", aa, str(int(Settings.values["msaa"])), func(v: String) -> void:
		_custom("msaa", int(v)))
	_check("Glow", bool(Settings.values["glow"]), func(on: bool) -> void: _custom("glow", on))
	_check("Shadows", bool(Settings.values["shadows"]), func(on: bool) -> void: _custom("shadows", on))
	_check("Buildings, trees and clouds", bool(Settings.values["background_detail"]), func(on: bool) -> void: _custom("background_detail", on))
	_check("Heat shimmer over lava", bool(Settings.values["heat_shimmer"]), func(on: bool) -> void: _custom("heat_shimmer", on))
	_check("Real hills (from the next stage start)", bool(Settings.values["real_hills"]), func(on: bool) -> void: _custom("real_hills", on))
	_slider("Sparks and debris", "effects_density", 0.0, 1.0, 0.05, "", true)


func _build_audio() -> void:
	_slider("Master volume", "volume_master", 0.0, 1.0)
	_slider("Effects volume", "volume_sfx", 0.0, 1.0)
	_slider("Music volume", "volume_music", 0.0, 1.0)
	var styles: Array = [["new", "New"], ["classic", "Classic"]]
	_option("Sound effects", styles, String(Settings.values["sfx_style"]), func(v: String) -> void:
		Settings.set_value("sfx_style", v)
		Sfx.play_asset("sfx.weapon.laser"))
	_option("Music", styles, String(Settings.values["music_style"]), func(v: String) -> void:
		Settings.set_value("music_style", v)
		Music.reload())
	_page.add_child(UiTheme.label("Music and sounds can be replaced with your own files: see docs/MODDING.md.", 13, UiTheme.DIM))


func _build_accessibility() -> void:
	_option("Colours", PALETTES, String(Settings.values["palette"]), func(v: String) -> void: Settings.set_value("palette", v))
	_slider("Background brightness", "background_brightness", 0.3, 1.0)
	_slider("Screen shake", "screen_shake", 0.0, 1.5)
	_check("Show damage numbers", bool(Settings.values["damage_numbers"]), func(on: bool) -> void: Settings.set_value("damage_numbers", on))
	_page.add_child(UiTheme.label("A darker background makes shots easier to see. The colour-blind palette also changes the good and bad colours in the shop.", 13, UiTheme.DIM))


## A video setting changed by hand: the preset becomes "Custom".
func _custom(key: String, v: Variant) -> void:
	Settings.values["quality"] = "custom"
	Settings.set_value(key, v)
	display_changed.emit()


# ---------------------------------------------------------------- rebinding

func _start_capture(action: String, button: Button) -> void:
	_cancel_capture()
	_capture_action = action
	_capture_button = button
	button.text = "Press a key or button..."


func _cancel_capture() -> void:
	if _capture_action != "" and is_instance_valid(_capture_button):
		_capture_button.text = Settings.binding_text(_capture_action)
	_capture_action = ""
	_capture_button = null


func _input(event: InputEvent) -> void:
	if _capture_action == "" or not is_visible_in_tree():
		return
	var kind := ""
	var code := 0
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_cancel_capture()
			return
		kind = "key"
		code = (event as InputEventKey).physical_keycode
	elif event is InputEventMouseButton and event.pressed:
		kind = "mouse"
		code = (event as InputEventMouseButton).button_index
	else:
		return
	get_viewport().set_input_as_handled()
	Settings.set_binding(_capture_action, kind, code)
	_capture_action = ""
	_show_tab.call_deferred(0)


# ---------------------------------------------------------------- widgets

func _slider(title: String, key: String, lo: float, hi: float, step: float = 0.05, fmt: String = "", video: bool = false) -> void:
	var l := UiTheme.label("", 16)
	_page.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Settings.values[key])
	var update := func() -> void:
		var v := float(Settings.values[key])
		l.text = "%s: %s" % [title, (fmt % v) if fmt != "" else "%d%%" % roundi(v * 100.0)]
	s.value_changed.connect(func(v: float) -> void:
		if video:
			_custom(key, v)
		else:
			Settings.set_value(key, v)
		update.call())
	update.call()
	_page.add_child(s)


func _check(text: String, value: bool, on_toggle: Callable) -> void:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = value
	c.toggled.connect(on_toggle)
	_page.add_child(c)


## A labelled drop-down. `choices` is a list of [value, text]; `on_pick` gets the value.
func _option(title: String, choices: Array, current: String, on_pick: Callable) -> void:
	var row := HBoxContainer.new()
	var l := UiTheme.label(title, 16)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(250, 34)
	for i in choices.size():
		o.add_item(choices[i][1])
		if choices[i][0] == current:
			o.selected = i
	o.item_selected.connect(func(i: int) -> void: on_pick.call(choices[i][0]))
	row.add_child(o)
	_page.add_child(row)
