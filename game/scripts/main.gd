extends Node
## The game's top level. Owns the simulation, the 3D view, the HUD and every menu, and moves
## between them: main menu -> shop -> stage -> results -> shop ... -> end screen.
## The simulation runs on a fixed 240 Hz tick; the view draws an interpolated frame.
## Every way into play starts from a click or key press (see docs/DECISIONS.md, cursor).
##
## Command line (after `--`): --windowed, --level=<set id>/<number> (quick play, no shop),
## --bench[=seconds], --light, --demo, --stress, --endless (endless mode, automatic pilot), --set=<key>=<value>, --shot=<png path>,
## --shot-delay=<seconds>, --next-after=<seconds>, --screen=<menu|shop|results|end> (screenshots),
## --record-audio=<wav path> (writes everything played, see core/sfx.gd)

enum Mode { MENU, SHOP, PLAY, RESULTS, END }

## Loadout for quick play (test range, --level, benchmarks).
const QUICK_LOADOUT := {
	"reactor": "reactor.core.t1", "shield": "shield.bulwark.t1", "armor": "armor.standard.t1",
	"weapon1": "weapon.laser.t1", "weapon2": "weapon.chaingun.t1",
}
const CLEAR_DELAY := 2.5   # seconds between the last enemy going and the results screen

var sim: GameSim
var view: WorldView
var world_viewport: SubViewport
var playfield: TextureRect
var hud_left: HudPanel
var hud_right: HudPanel
var overlay: DebugOverlay
var pause_menu: PauseMenu
var main_menu: MainMenu
var shop: ShopScreen
var results: ResultsScreen
var end_screen: EndScreen

var mode: Mode = Mode.MENU
var paused: bool = false
var run: RunState
var economy: Dictionary = {}

var _quick: bool = false            # quick play: no shop, no saving
var _endless: bool = false          # endless mode: quick play that ends when the ship is lost
var _endless_round: int = 0
var _endless_arg: bool = false
var _mouse_accum: Vector2 = Vector2.ZERO
var _field_rect: Rect2
var _data_errors: int = 0
var _sim_usec: int = 0
var _tick_dt: float = 1.0 / 240.0
var _banner: Label
var _banner_time: float = 0.0
var _show_end_after_results: bool = false
var _end_title: String = ""
var _boss_bar: Control
var _boss_fill: ColorRect
var _boss_name: Label
var _numbers: Array[Label] = []      # pooled damage number labels
var _number_life: PackedFloat32Array
var _number_next: int = 0
var _alarm_timer: float = 0.0
var _heard_shots: int = 0          # enemy bullets already answered with a sound
var _shield_was_up: bool = true
var _boss_was_here: bool = false
var _rail_ready: Array[bool] = [false, false]
var _elapsed: float = 0.0
var _last_usec: int = 0
var _no_save: bool = false          # settings were overridden on the command line: do not write them back
var _test_run: bool = false         # automated run (benchmark, demo, screenshot, flow test): never touches saves or the profile
var _look_applied: Array = []
var _exit_fade: ColorRect
var _mod_check: bool = false
var _save_note: String = ""         # shown in the shop: when and where the run was last saved, or why not

# Command-line modes
var _demo: bool = false
var _bench: BenchRecorder = null
var _bench_light: bool = false
var _level_arg: String = ""
var _screen_arg: String = ""
var _shot_path: String = ""
var _shot_delay: float = 6.0
var _next_after: float = 0.0
var _force_windowed: bool = false
var _loadout_arg: PackedStringArray = []   # quick play: item ids to fit instead of QUICK_LOADOUT
var _special_at: float = -1.0              # demo: fire the special at this time
var _show_pickups: bool = false           # screenshots: drop one of each pickup at the start of the stage
var _flow_test: bool = false               # plays a whole campaign by itself at 4x speed, then quits
var _flow_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	Input.use_accumulated_input = false
	_tick_dt = 1.0 / Engine.physics_ticks_per_second
	if _force_windowed:
		Settings.values["window_mode"] = "windowed"
	Settings.apply_display()
	if OS.is_debug_build():
		_validate_data()
	economy = Data.load_dict("economy.json")

	sim = GameSim.new()
	_show_backdrop(_first_set(), 0)
	_build_screen()
	get_viewport().size_changed.connect(_layout)
	Settings.changed.connect(_on_settings_changed)
	view.boom.connect(func(volume: float, pitch: float) -> void:
		Sfx.play_asset("sfx.explosion.large" if volume >= 0.8 else "sfx.explosion.medium", volume, clampf(pitch, 0.8, 1.2), 0.02, randf_range(-0.4, 0.4)))
	UiTheme.colorblind = String(Settings.values["palette"]) == "colorblind"
	_layout()
	_last_usec = Time.get_ticks_usec()

	if _mod_check:
		Engine.time_scale = 4.0
	if _flow_test:
		Engine.time_scale = 4.0
		_on_new_game("campaign", "", "normal", -1)
		print("FLOW shop opened: ", _stage_title(), " credits ", run.credits)
	elif _endless_arg:
		# --endless: endless mode with the starter ship and the automatic pilot, which can die.
		_start_endless(-1)
	elif _bench != null or _demo or _level_arg != "":
		var set_id := "sandbox" if _level_arg == "" else _level_arg.get_slice("/", 0)
		_start_quick(set_id, maxi(int(_level_arg.get_slice("/", 1)) - 1, 0) if _level_arg.contains("/") else 0)
		if _bench != null:
			sim.stress = not _bench_light
			_bench.start(world_viewport, get_viewport())
	elif _screen_arg != "":
		_debug_screen(_screen_arg)
	else:
		_go_menu()
	# Self-check of the save path through the real game flow, in a separate test folder: starts a
	# new game, buys a shield, returns to the menu and reports what is on disk.
	if OS.get_environment("PURGE_SAVE_CHECK") == "1":
		_no_save = true   # this check must not write the player's settings
		SaveSystem.base_dir = "user://test_saves"   # never the player's real slots
		_on_new_game("campaign", "", "normal", 2)
		ShopRules.buy(run, Data.items, "shield.flicker.t1")
		shop.changed.emit()
		_go_menu()
		var back := SaveSystem.load_slot(2)
		print("SAVECHECK test_run=", _test_run, " file=", FileAccess.file_exists(SaveSystem.slot_path(2)), " credits=", back.credits if back != null else -1, " note=", _save_note)
		SaveSystem.delete_slot(2)
		# Rebinding: a new key takes effect, and taking another action's button swaps the two.
		Settings.set_binding("special", "key", KEY_SPACE)
		Settings.set_binding("fire_1", "mouse", MOUSE_BUTTON_RIGHT)
		var space := InputEventKey.new()
		space.physical_keycode = KEY_SPACE
		space.pressed = true
		print("BINDCHECK special=", Settings.binding_text("special"), " fire_1=", Settings.binding_text("fire_1"), " fire_2=", Settings.binding_text("fire_2"),
				" space_fires_special=", space.is_action_pressed("special"), " pause_events=", InputMap.action_get_events("pause").size())
		Settings.reset_bindings()
		print("BINDCHECK reset fire_1=", Settings.binding_text("fire_1"), " special=", Settings.binding_text("special"))
		# A campaign finished before the last set existed must open on that set's first stage.
		_on_new_game("campaign", "", "normal", 2)
		run.set_ids = ["frontier", "bloom"]
		run.finished = true
		run.furthest = 9
		_goto_stage(9)
		SaveSystem.save(run)
		_go_menu()
		_on_load(2)
		print("OLDSAVE stage=", _stage_title(), " furthest=", run.furthest, " finished=", run.finished, " stages=", _stages().size())
		_go_menu()
		SaveSystem.delete_slot(2)
		get_tree().quit()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--windowed" or arg.begins_with("--set=") or arg.begins_with("--bench"):
			_no_save = true
		if arg == "--demo" or arg == "--stress" or arg == "--flow-test" or arg == "--show-pickups" \
				or arg.begins_with("--bench") or arg.begins_with("--shot") or arg.begins_with("--screen=") \
				or arg.begins_with("--level=") or arg.begins_with("--next-after="):
			_test_run = true
			_no_save = true
		if arg == "--windowed":
			_force_windowed = true
		elif arg == "--endless":
			_endless_arg = true
			_demo = true
			_test_run = true
			_no_save = true
		elif arg == "--demo":
			_demo = true
		elif arg == "--stress":
			_demo = true
		elif arg.begins_with("--level="):
			_level_arg = arg.get_slice("=", 1)
		elif arg.begins_with("--mod-check="):
			# Flies one stage with the automatic pilot and reports what was loaded (tools/example_mod.ps1).
			_level_arg = arg.get_slice("=", 1)
			_mod_check = true
			_demo = true
			_test_run = true
			_no_save = true
		elif arg.begins_with("--next-after="):
			_next_after = float(arg.get_slice("=", 1))
		elif arg.begins_with("--loadout="):
			_loadout_arg = arg.get_slice("=", 1).split(",")
		elif arg.begins_with("--special-at="):
			_special_at = float(arg.get_slice("=", 1))
		elif arg == "--show-pickups":
			_show_pickups = true
		elif arg == "--flow-test":
			_flow_test = true
			_demo = true
		elif arg.begins_with("--screen="):
			_screen_arg = arg.get_slice("=", 1)
		elif arg == "--light":
			_bench_light = true
		elif arg.begins_with("--bench"):
			# Uncapped by default; a later --set=fps_cap=... or --set=vsync=true overrides this.
			if _bench == null:
				Settings.values["vsync"] = false
				Settings.values["fps_cap"] = 0
				_bench = BenchRecorder.new()
			_demo = true
			if arg.contains("="):
				_bench.seconds = float(arg.get_slice("=", 1))
		elif arg.begins_with("--set="):
			# --set=key=value overrides one setting for this run, e.g. --set=msaa=0
			var key := arg.get_slice("=", 1)
			var raw := arg.get_slice("=", 2)
			if Settings.values.has(key):
				var cur: Variant = Settings.values[key]
				if cur is bool:
					Settings.values[key] = raw == "true" or raw == "1"
				elif cur is int:
					Settings.values[key] = int(raw)
				elif cur is float:
					Settings.values[key] = float(raw)
				else:
					Settings.values[key] = raw
		elif arg.begins_with("--shot="):
			_shot_path = arg.get_slice("=", 1)
		elif arg.begins_with("--shot-delay="):
			_shot_delay = float(arg.get_slice("=", 1))


## Runs the data validator and prints what it finds (debug builds, and after a hot reload).
func _validate_data() -> void:
	var validator := DataValidator.new()
	validator.run(Data)
	_data_errors = validator.errors.size()
	for e in validator.errors:
		push_error("DATA: " + e)
		print("DATA ERROR: ", e)
	for w in validator.warnings:
		print("DATA WARNING: ", w)
	print("Data check: ", validator.summary())


func _first_set() -> Dictionary:
	for s: Dictionary in Data.sets:
		if not s.get("hidden", false):
			return s
	return Data.sets[0] if not Data.sets.is_empty() else {}


func _visible_set_ids() -> Array:
	var out: Array = []
	for s: Dictionary in Data.sets:
		if not s.get("hidden", false):
			out.append(s["id"])
	return out


# ---------------------------------------------------------------- screen construction

func _build_screen() -> void:
	world_viewport = SubViewport.new()
	world_viewport.own_world_3d = true
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_viewport.msaa_3d = int(Settings.values["msaa"]) as Viewport.MSAA
	world_viewport.use_hdr_2d = false
	world_viewport.positional_shadow_atlas_size = 0
	add_child(world_viewport)
	view = WorldView.new()
	world_viewport.add_child(view)
	view.setup(sim)

	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = UiTheme.build()
	add_child(ui)

	playfield = TextureRect.new()
	playfield.texture = world_viewport.get_texture()
	playfield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	playfield.stretch_mode = TextureRect.STRETCH_SCALE
	playfield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(playfield)

	hud_left = HudPanel.new()
	hud_left.sim = sim
	hud_left.is_left = true
	ui.add_child(hud_left)
	hud_right = HudPanel.new()
	hud_right.sim = sim
	hud_right.is_left = false
	ui.add_child(hud_right)

	_banner = Label.new()
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 34)
	_banner.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	ui.add_child(_banner)

	# White-out over the playfield as the ship climbs away at the end of a stage.
	_exit_fade = ColorRect.new()
	_exit_fade.color = Color(0.85, 0.93, 1.0, 0.0)
	_exit_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_exit_fade)

	# Boss health bar along the top of the playfield.
	_boss_bar = Control.new()
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.visible = false
	ui.add_child(_boss_bar)
	_boss_name = UiTheme.label("", 18, Color(1.0, 0.85, 0.8))
	_boss_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_boss_name.add_theme_constant_override("outline_size", 6)
	_boss_bar.add_child(_boss_name)
	var track := ColorRect.new()
	track.color = Color(0.1, 0.02, 0.03, 0.85)
	track.position = Vector2(0, 28)
	track.name = "Track"
	_boss_bar.add_child(track)
	_boss_fill = ColorRect.new()
	_boss_fill.color = Color(1.0, 0.25, 0.2)
	_boss_fill.position = Vector2(0, 28)
	_boss_bar.add_child(_boss_fill)

	# Damage numbers: a small pool of labels placed over the playfield.
	_number_life.resize(40)
	for i in 40:
		var l := UiTheme.label("", 17, Color(1.0, 0.95, 0.7))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 5)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.visible = false
		ui.add_child(l)
		_numbers.append(l)

	results = ResultsScreen.new()
	results.continue_requested.connect(_on_results_continue)
	ui.add_child(results)
	shop = ShopScreen.new()
	shop.launch_requested.connect(_on_launch)
	shop.stage_selected.connect(_on_stage_selected)
	shop.changed.connect(_save)
	shop.menu_requested.connect(func() -> void:
		_save()
		_go_menu())
	ui.add_child(shop)
	end_screen = EndScreen.new()
	# After the end screen the run goes back to its shop, where any stage can be replayed.
	end_screen.done.connect(func() -> void:
		if run != null and not _quick:
			_open_shop()
		else:
			_go_menu())
	ui.add_child(end_screen)
	main_menu = MainMenu.new()
	main_menu.new_game_requested.connect(_on_new_game)
	main_menu.load_requested.connect(_on_load)
	main_menu.endless_requested.connect(_start_endless)
	main_menu.quit_requested.connect(_quit)
	main_menu.display_changed.connect(_apply_display)
	ui.add_child(main_menu)

	pause_menu = PauseMenu.new()
	pause_menu.resume_requested.connect(func() -> void: _set_paused(false))
	pause_menu.restart_requested.connect(func() -> void:
		sim.restart()
		_endless_round = 0
		_set_paused(false))
	pause_menu.menu_requested.connect(_go_menu)
	pause_menu.quit_requested.connect(_quit)
	pause_menu.display_changed.connect(_apply_display)
	ui.add_child(pause_menu)

	overlay = DebugOverlay.new()
	overlay.sim = sim
	overlay.world_viewport = world_viewport
	overlay.position = Vector2(8, 8)
	overlay.visible = _bench != null
	ui.add_child(overlay)
	_set_mode(Mode.MENU)


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var aspect := WorldView.playfield_aspect()
	var h := vs.y
	var w := h * aspect
	if w > vs.x:
		w = vs.x
		h = w / aspect
	_field_rect = Rect2((vs.x - w) * 0.5, (vs.y - h) * 0.5, w, h)
	playfield.position = _field_rect.position
	playfield.size = _field_rect.size
	hud_left.position = Vector2.ZERO
	hud_left.size = Vector2(_field_rect.position.x, vs.y)
	_banner.position = _field_rect.position + Vector2(0, _field_rect.size.y * 0.3)
	_banner.size = Vector2(_field_rect.size.x, 100)
	_boss_bar.position = _field_rect.position + Vector2(_field_rect.size.x * 0.1, 18)
	_boss_bar.size = Vector2(_field_rect.size.x * 0.8, 44)
	(_boss_bar.get_node("Track") as ColorRect).size = Vector2(_boss_bar.size.x, 12)
	hud_right.position = Vector2(_field_rect.end.x, 0)
	hud_right.size = Vector2(vs.x - _field_rect.end.x, vs.y)
	# Render the playfield at real pixel size (times render scale), not at UI size.
	var px_per_unit := float(get_window().size.y) / vs.y
	var rs := clampf(float(Settings.values["render_scale"]), 0.25, 2.0)
	world_viewport.size = Vector2i(maxi(16, roundi(w * px_per_unit * rs)), maxi(16, roundi(h * px_per_unit * rs)))


func _apply_display() -> void:
	Settings.apply_display()
	view.environment.glow_enabled = bool(Settings.values["glow"])
	world_viewport.msaa_3d = int(Settings.values["msaa"]) as Viewport.MSAA
	_layout()


func _on_settings_changed() -> void:
	UiTheme.colorblind = String(Settings.values["palette"]) == "colorblind"
	_update_mouse_mode()
	if view == null:
		return
	# Looks that depend on the settings: sprite colours (palette) and the scenery.
	view._apply_light_mood()
	view.apply_heat_shimmer()
	var look := [Settings.values["palette"], Settings.values["background_detail"], Settings.values["background_brightness"]]
	if look != _look_applied:
		var scenery_changed: bool = _look_applied.size() == 3 and (look[1] != _look_applied[1] or look[2] != _look_applied[2])
		_look_applied = look
		view.refresh_sprite_table()
		if scenery_changed:
			view.rebuild_background()


# ---------------------------------------------------------------- modes

func _set_mode(m: Mode) -> void:
	mode = m
	paused = false
	main_menu.visible = m == Mode.MENU
	shop.visible = m == Mode.SHOP
	results.visible = m == Mode.RESULTS
	end_screen.visible = m == Mode.END
	pause_menu.visible = false
	hud_left.visible = m == Mode.PLAY or m == Mode.RESULTS
	hud_right.visible = hud_left.visible
	view.show_player = hud_left.visible
	_mouse_accum = Vector2.ZERO
	_update_mouse_mode()


func _update_mouse_mode() -> void:
	if mode != Mode.PLAY or paused or _demo:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif String(Settings.values["mouse_mode"]) == "absolute":
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _set_paused(p: bool) -> void:
	if mode != Mode.PLAY:
		return
	paused = p
	pause_menu.visible = p
	_mouse_accum = Vector2.ZERO
	_update_mouse_mode()
	if not p and not _no_save:
		Settings.save_settings()


## Shows a level's scenery with no enemies, behind the menus and the shop.
func _show_backdrop(set_def: Dictionary, index: int) -> void:
	var level := Data.load_level(set_def, index).duplicate()
	level["waves"] = []
	var r := RunState.create("single", [], "normal", economy, {}, 0.0, QUICK_LOADOUT)
	sim.setup(StageConfig.build(r, Data, level))
	if view != null:
		_refresh_stage_views()


func _refresh_stage_views() -> void:
	view.refresh_sprite_table()
	view.refresh_loadout()
	view.rebuild_background()
	hud_left.refresh_loadout()


func _go_menu() -> void:
	_save()
	run = null
	_quick = false
	_endless = false
	_show_backdrop(_first_set(), 0)
	_set_mode(Mode.MENU)
	main_menu.show_page("home")


func _quit() -> void:
	_save()
	if not _no_save:
		Settings.save_settings()
	get_tree().quit()


## Saves the run. Every outcome is logged and shown in the shop, so a save that did not happen
## is never silent.
func _save() -> void:
	if run == null:
		return
	if _quick or _test_run:
		_save_note = "Not saved (quick play or test run)"
		return
	if SaveSystem.save(run):
		_save_note = "Saved to slot %d at %s" % [run.slot + 1, Time.get_time_string_from_system()]
		print("SAVE ok: slot %d, %s, stage %d/%d, %d credits" % [run.slot + 1, run.mode, _stage_index() + 1, _stages().size(), run.credits])
	else:
		_save_note = "SAVE FAILED (slot %d): see the log" % (run.slot + 1)
		push_error("SAVE FAILED: slot %d" % run.slot)
	if shop != null:
		shop.set_save_note(_save_note)


# ---------------------------------------------------------------- run flow

func _on_new_game(p_mode: String, set_id: String, difficulty: String, slot: int) -> void:
	var diff := StageConfig.difficulty_def(Data, difficulty)
	if p_mode == "campaign":
		run = RunState.create("campaign", _visible_set_ids(), difficulty, economy, diff)
	else:
		var s := Data.find_set(set_id)
		var single: Dictionary = s.get("single_set", {})
		run = RunState.create("single", [set_id], difficulty, economy, diff,
				float(single.get("credits", economy.get("starting_credits", 3000))), single.get("loadout", {}))
	run.slot = slot
	_quick = false
	_endless = false
	_open_shop()


func _on_load(slot: int) -> void:
	var r := SaveSystem.load_slot(slot)
	if r == null:
		push_warning("Could not load slot %d" % slot)
		return
	run = r
	_quick = false
	_endless = false
	_normalise_run()
	_open_shop()


## Quick play: straight into a level with the quick loadout; no shop, nothing saved.
func _start_quick(set_id: String, index: int) -> void:
	var ids: Array = []
	for s: Dictionary in Data.sets:
		ids.append(s["id"])
	run = RunState.create("campaign", ids, "normal", economy, {}, 0.0, QUICK_LOADOUT)
	run.set_pos = maxi(ids.find(set_id), 0)
	run.level_index = index
	run.credits = 1000000
	# --loadout fits the listed items directly, ignoring prices and prerequisites;
	# the first weapon goes on LMB and the second on RMB.
	var weapon_slot := 0
	for id in _loadout_arg:
		if not Data.items.has(id):
			push_warning("--loadout: unknown item %s" % id)
			continue
		var item: Dictionary = Data.items[id]
		run.owned[id] = 0
		var slots := ShopRules.slots_for(item)
		var slot: String = slots[0]
		if item.get("category", "") == "weapon":
			slot = slots[mini(weapon_slot, 1)]
			weapon_slot += 1
		if item.get("category", "") == "special":
			run.ammo[id] = int(item.get("ammo", 0))
		run.equipped[slot] = id
	_quick = true
	_endless = false
	_start_stage()


## Endless mode: the newest save's ship (repaired and rearmed), or a basic ship, against
## waves that never stop. Nothing is saved to the run; only the best score is kept.
func _start_endless(slot: int) -> void:
	var ship: RunState = SaveSystem.load_slot(slot) if slot >= 0 else null
	if ship == null:
		ship = RunState.create("single", ["sandbox"], "normal", economy, StageConfig.difficulty_def(Data, "normal"), 0.0, QUICK_LOADOUT)
	run = ship
	run.set_ids = ["sandbox"]
	run.set_pos = 0
	run.level_index = 0
	run.hull_damage = 0.0
	var special := String(run.equipped.get("special", ""))
	if special != "" and Data.items.has(special):
		run.ammo[special] = int((Data.items[special] as Dictionary).get("ammo", 0))
	_quick = true
	_endless = true
	_endless_round = 0
	_start_stage()
	sim.restart_on_death = false
	hud_right.endless = true
	_banner.text = "ENDLESS\nROUND 1"


## The ship is lost in endless mode: show how the run went and put it on the high score list
## if it is among the best.
func _finish_endless() -> void:
	var now := Time.get_datetime_dict_from_system()
	var result := {"score": sim.score, "round": sim.loop_index + 1, "kills": sim.kills, "time": roundi(sim.run_time()),
			"date": "%04d-%02d-%02d %02d:%02d" % [now["year"], now["month"], now["day"], now["hour"], now["minute"]]}
	var before := SaveSystem.endless_scores()
	# Test runs are placed but never written down.
	var place := SaveSystem.endless_place(int(result["score"]), before) if _test_run else SaveSystem.record_endless(result)
	var lines: Array = [["Round reached", "", int(result["round"])], ["Enemies destroyed", "", int(result["kills"])],
			["Time", "", "%d:%02d" % [int(result["time"]) / 60, int(result["time"]) % 60]]]
	if place == 1:
		lines.append(["High scores", "", "new best"])
	elif place > 1:
		lines.append(["High scores", "", "place %d" % place])
	else:
		lines.append(["High scores", "not among the best %d" % SaveSystem.ENDLESS_KEPT, "-"])
	if place != 1 and not before.is_empty():
		lines.append(["Best so far", "round %d" % int((before[0] as Dictionary).get("round", 1)), int((before[0] as Dictionary).get("score", 0))])
	print("ENDLESS over: ", result, " place: ", place)
	_set_mode(Mode.RESULTS)
	results.open("ENDLESS  -  SHIP LOST", {"lines": lines, "total": int(result["score"]), "total_label": "Score", "plain": true})


func _current_set() -> Dictionary:
	return Data.find_set(run.current_set_id())


func _stage_title() -> String:
	var s := _current_set()
	var level := Data.load_level(s, run.level_index)
	return "%s %d: %s" % [s.get("name", ""), run.level_index + 1, level.get("name", "")]


func _open_shop() -> void:
	_save()
	_show_backdrop(_current_set(), run.level_index)
	_set_mode(Mode.SHOP)
	var titles: Array = []
	var stages := _stages()
	for i in mini(run.furthest + 1, stages.size()):
		titles.append(stages[i][2] + ("" if i >= run.furthest and not run.finished else "   (replay)"))
	shop.open(run, Data.items, economy, _stage_title(), [] if _quick else titles, _stage_index())


func _on_launch() -> void:
	_save()
	_start_stage()


func _start_stage() -> void:
	var was_stress := sim.stress
	var was_invincible := sim.invincible
	var s := _current_set()
	sim.setup(StageConfig.build(run, Data, Data.load_level(s, run.level_index)))
	sim.restart_on_death = true
	sim.set_power_step(float(Settings.values["power_step"]))
	sim.stress = was_stress
	sim.invincible = was_invincible
	_refresh_stage_views()
	hud_left.bank_credits = run.credits
	hud_right.bank_credits = run.credits
	hud_right.endless = false
	hud_right.set_title(sim.level_name.to_upper())
	hud_right.data_errors = _data_errors
	_banner.text = "%s  -  STAGE %d\n%s" % [String(s.get("name", "")).to_upper(), run.level_index + 1, sim.level_name.to_upper()]
	_banner_time = 3.5
	_set_mode(Mode.PLAY)
	if _show_pickups:
		for k in 4:
			sim._spawn_pickup(-24.0 + k * 16.0, -34.0, k, 10.0)


## The stage is cleared: bank the results into the run and show them.
func _finish_stage() -> void:
	if _mod_check:
		var track := String(Data.load_level(_current_set(), run.level_index).get("music", ""))
		var names: Array = []
		for w in sim.player.weapons:
			if w != null:
				names.append(w.name)
		print("MODCHECK ok: stage '%s', kills %d/%d, weapons %s, music '%s' is a loaded file: %s" % [_stage_title(), sim.kills, sim.spawned_total,
				names, track, Assets.sound(track)[0] is AudioStream])
		get_tree().quit(0)
		return
	if _quick:
		_change_level(1)
		return
	var cleared_title := _stage_title()
	var stats := StageConfig.stage_stats(sim)
	var diff := StageConfig.difficulty_def(Data, run.difficulty)
	var res := Economy.stage_results(stats, economy, diff)
	run.credits += int(res["total"])
	run.hull_damage = maxf(0.0, sim.player.armor_max - sim.player.armor)
	if sim.player.special != null:
		run.ammo[run.equipped["special"]] = sim.player.special.ammo
	var st := run.stats
	st["stages_cleared"] += 1
	st["kills"] += sim.kills
	st["credits_earned"] += int(res["total"])
	st["shots_fired"] += sim.shots_fired
	st["shots_hit"] += sim.shots_hit

	# Progress is banked and saved here, before the results are shown, so nothing is lost if the
	# game is closed on the results screen: the run already stands at the next stage's shop.
	var stages := _stages()
	var idx := _stage_index()
	var last_of_set: bool = idx + 1 >= stages.size() or stages[idx + 1][0] != stages[idx][0]
	if last_of_set and not _test_run:
		SaveSystem.mark_set_completed(run.current_set_id())
	run.shop_visit += 1
	_show_end_after_results = false
	if idx + 1 < stages.size():
		run.furthest = maxi(run.furthest, idx + 1)
		_goto_stage(idx + 1)
	else:
		# The last stage. The run is kept: any stage can be replayed from its shop.
		_show_end_after_results = not run.finished
		_end_title = "CAMPAIGN COMPLETE" if run.mode == "campaign" else "%s COMPLETE" % String(_current_set().get("name", "")).to_upper()
		run.finished = true
		run.furthest = stages.size() - 1
	_save()
	_set_mode(Mode.RESULTS)
	results.open("%s  CLEAR" % cleared_title.to_upper(), res)


func _on_results_continue() -> void:
	if _endless:
		_go_menu()
		main_menu.show_page("endless")   # back to the high score list
		return
	if _show_end_after_results:
		_show_end_after_results = false
		_set_mode(Mode.END)
		end_screen.open(_end_title, run)
	else:
		_open_shop()


## Every stage of the run in order, as [set id, level index, title].
func _stages() -> Array:
	var out: Array = []
	for set_id: String in run.set_ids:
		var s := Data.find_set(set_id)
		var files: Array = s.get("levels", [])
		for i in files.size():
			var level := Data.load_level(s, i)
			out.append([set_id, i, "%s %d: %s" % [s.get("name", ""), i + 1, level.get("name", "")]])
	return out


func _stage_index() -> int:
	var stages := _stages()
	for i in stages.size():
		if stages[i][0] == run.current_set_id() and stages[i][1] == run.level_index:
			return i
	return 0


func _goto_stage(index: int) -> void:
	var stages := _stages()
	index = clampi(index, 0, stages.size() - 1)
	run.set_pos = run.set_ids.find(stages[index][0])
	run.level_index = stages[index][1]


## Brings a loaded run in line with the current data: older saves had no `furthest`, a finished
## version 1 save pointed past the last stage, and a set may have gained stages since.
func _normalise_run() -> void:
	# A campaign saved before a level set existed gets that set added at the end; if the campaign
	# was already finished, the first new stage opens straight away.
	var known: Array = []
	for id: String in run.set_ids:
		if not Data.find_set(id).is_empty():
			known.append(id)
	if known.size() != run.set_ids.size() and not known.is_empty():
		var here := run.current_set_id()
		print("Save updated: level sets that no longer exist were dropped: ", run.set_ids, " -> ", known)
		run.set_ids = known
		run.set_pos = known.find(here)
		if run.set_pos < 0:
			run.set_pos = known.size() - 1
			run.level_index = 9999
		run.furthest = -1
	if run.mode == "campaign":
		var old_count := _stages().size()
		var grew := false
		for id: String in _visible_set_ids():
			if not run.set_ids.has(id):
				run.set_ids.append(id)
				grew = true
		if grew:
			print("Save updated: campaign now has %d stages (was %d)" % [_stages().size(), old_count])
			if run.finished:
				run.finished = false
				run.furthest = old_count
				run.set_pos = run.set_ids.size()   # resolved below
				_goto_stage(old_count)
	var stages := _stages()
	if stages.is_empty():
		return
	if run.set_pos >= run.set_ids.size() or run.set_pos < 0:
		run.set_pos = run.set_ids.size() - 1
		run.level_index = 9999
	run.level_index = clampi(run.level_index, 0, maxi((_current_set().get("levels", []) as Array).size() - 1, 0))
	if run.furthest < 0:
		run.furthest = stages.size() - 1 if run.finished else _stage_index()
	run.furthest = clampi(maxi(run.furthest, _stage_index()), 0, stages.size() - 1)
	# A finished campaign that has since gained stages is no longer finished.
	if run.finished and run.furthest < stages.size() - 1 and run.stats["stages_cleared"] < stages.size():
		run.finished = false


func _on_stage_selected(index: int) -> void:
	_goto_stage(mini(index, run.furthest))
	_open_shop()


## Debug level select (PgUp / PgDn): steps through every level of the run's sets.
func _change_level(step: int) -> void:
	var s := _current_set()
	run.level_index += step
	if run.level_index >= (s.get("levels", []) as Array).size():
		run.set_pos = posmod(run.set_pos + 1, run.set_ids.size())
		run.level_index = 0
	elif run.level_index < 0:
		run.set_pos = posmod(run.set_pos - 1, run.set_ids.size())
		run.level_index = maxi((_current_set().get("levels", []) as Array).size() - 1, 0)
	_start_stage()


## Re-reads every data and asset file without restarting the game (debug builds, F6).
func _hot_reload() -> void:
	Data.reload()
	Assets.reload()
	economy = Data.load_dict("economy.json")
	_validate_data()
	view.reset_models()
	_start_stage()
	print("Data reloaded")


## --flow-test: buys something, launches, lets the demo pilot clear each stage, continues
## through results and shops, and prints what happened at each step.
func _step_flow_test(delta: float) -> void:
	_flow_timer += delta
	if _flow_timer < 0.5:
		return
	match mode:
		Mode.SHOP:
			_flow_timer = 0.0
			# The test pilot flies badly, so it gets strong gear to be sure every stage can be finished.
			for id: String in ["weapon.laser.t5", "weapon.autocannon.t5", "shield.bulwark.t3", "special.cluster.t1"]:
				if not run.owned.has(id):
					run.owned[id] = run.shop_visit
			run.equipped["weapon1"] = "weapon.laser.t5"
			run.equipped["weapon2"] = "weapon.autocannon.t5"
			run.equipped["shield"] = "shield.bulwark.t3"
			run.equipped["special"] = "special.cluster.t1"
			run.ammo["special.cluster.t1"] = 5
			print("FLOW launch ", _stage_title(), " loadout ", run.equipped, " credits ", run.credits)
			_on_launch()
		Mode.PLAY:
			if _flow_timer > 600.0:
				print("FLOW FAIL: stage did not finish")
				get_tree().quit(1)
		Mode.RESULTS:
			_flow_timer = 0.0
			print("FLOW results: time ", snappedf(sim.level_time, 0.1), " kills ", sim.kills, "/", sim.spawned_total, " boss killed ", sim.boss_killed, " pickups ", sim.pickup_credits, " credits now ", run.credits)
			_on_results_continue()
		Mode.END:
			print("FLOW end: ", run.stats)
			get_tree().quit(0)


## For screenshots and checks: --screen=menu|shop|results|end opens that screen with a sample run.
func _debug_screen(which: String) -> void:
	run = RunState.create("campaign", _visible_set_ids(), "normal", economy, {})
	run.slot = -1   # never saved
	_quick = false
	_endless = false
	run.furthest = 6
	_goto_stage(6)
	ShopRules.buy(run, Data.items, "shield.bulwark.t1")
	ShopRules.buy(run, Data.items, "weapon.chaingun.t1")
	ShopRules.buy(run, Data.items, "special.seeker.t1")
	run.hull_damage = 35.0
	if which.begins_with("options"):
		# --screen=options or options1..3: the options page of the main menu on that tab.
		run = null
		_set_mode(Mode.MENU)
		main_menu.show_page("settings")
		for panel: Node in main_menu.find_children("", "SettingsPanel", true, false):
			(panel as SettingsPanel)._show_tab(int(which.trim_prefix("options")))
		return
	if which == "endless":
		# --screen=endless: the endless page with a made-up high score list, kept in the test folder.
		SaveSystem.base_dir = "user://test_saves"
		DirAccess.remove_absolute(SaveSystem.profile_path())
		for i in 12:
			SaveSystem.record_endless({"score": 4200 + ((i * 7919) % 13) * 3650, "round": 1 + ((i * 7919) % 13) / 3, "kills": 30 + ((i * 7919) % 13) * 21,
					"time": 70 + ((i * 7919) % 13) * 33, "date": "2026-12-%02d 21:%02d" % [1 + i, 5 + i * 4]})
		run = null
		_set_mode(Mode.MENU)
		main_menu.show_page("endless")
		return
	match which:
		"shop":
			_open_shop()
		"results":
			_set_mode(Mode.RESULTS)
			var stats := {"kills": 41, "spawned": 47, "kill_credits": 930, "shots_fired": 860, "shots_hit": 517,
				"hull_damage": 24.0, "armor_start": 100.0, "boss_spawned": false}
			results.open("FRONTIER 1: DOMŽALE APPROACH  CLEAR", Economy.stage_results(stats, economy, {"credit_mult": 1.0}))
		"end":
			_set_mode(Mode.END)
			end_screen.open("FRONTIER COMPLETE", run)
		_:
			_go_menu()


# ---------------------------------------------------------------- input and loop

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and sim != null and not _demo and mode == Mode.PLAY:
		_set_paused(true)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if mode == Mode.PLAY and not paused and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			# screen_relative is raw mouse movement, unaffected by UI scaling.
			_mouse_accum += (event as InputEventMouseMotion).screen_relative
		return
	if event.is_action_pressed("debug_overlay"):
		overlay.visible = not overlay.visible
		return
	if mode != Mode.PLAY:
		return
	if event.is_action_pressed("pause"):
		_set_paused(not paused)
	elif paused:
		return
	elif event.is_action_pressed("power_weapons"):
		sim.shift_power(-1 if Settings.values["invert_wheel"] else 1)
	elif event.is_action_pressed("power_shields"):
		sim.shift_power(1 if Settings.values["invert_wheel"] else -1)
	elif event.is_action_pressed("special"):
		sim.fire_special()
	elif OS.is_debug_build():
		if event.is_action_pressed("debug_stress"):
			sim.stress = not sim.stress
		elif event.is_action_pressed("debug_invincible"):
			sim.invincible = not sim.invincible
		elif event.is_action_pressed("debug_next_level"):
			_change_level(1)
		elif event.is_action_pressed("debug_prev_level"):
			_change_level(-1)
		elif event.is_action_pressed("debug_reload"):
			_hot_reload()


func _physics_process(delta: float) -> void:
	if mode != Mode.PLAY or paused:
		return
	if _demo:
		sim.invincible = not _endless_arg
		sim.in_absolute = true
		sim.in_target = Vector2(sin(sim.time * 0.9) * 30.0, 34.0 + sin(sim.time * 0.37) * 10.0)
		sim.in_fire_1 = fmod(sim.time, 0.7) < 0.6   # lets go now and then so charged weapons fire
		sim.in_fire_2 = fmod(sim.time, 6.0) < 4.0
		if _special_at >= 0.0 and sim.time >= _special_at:
			_special_at = -1.0
			sim.fire_special()
	else:
		sim.in_absolute = String(Settings.values["mouse_mode"]) == "absolute"
		if sim.in_absolute:
			sim.in_target = _mouse_on_playfield()
		else:
			sim.in_move = _mouse_accum * float(Settings.values["mouse_sensitivity"])
		_mouse_accum = Vector2.ZERO
		sim.in_fire_1 = Input.is_action_pressed("fire_1")
		sim.in_fire_2 = Input.is_action_pressed("fire_2")
	var t0 := Time.get_ticks_usec()
	sim.step(delta)
	_sim_usec += Time.get_ticks_usec() - t0


## Where the mouse cursor points on the gameplay plane (absolute mouse mode).
func _mouse_on_playfield() -> Vector2:
	var m := get_viewport().get_mouse_position()
	var u := (m.x - _field_rect.position.x) / _field_rect.size.x
	var v := (m.y - _field_rect.position.y) / _field_rect.size.y
	var pt := Vector2(u * world_viewport.size.x, v * world_viewport.size.y)
	var origin := view.camera.project_ray_origin(pt)
	var dir := view.camera.project_ray_normal(pt)
	if absf(dir.y) < 0.0001:
		return Vector2(sim.player.x, sim.player.y)
	var t := -origin.y / dir.y
	return Vector2(origin.x + dir.x * t, origin.z + dir.z * t)


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_usec) / 1000.0
	_last_usec = now
	overlay.push_frame(frame_ms)
	overlay.sim_ms = lerpf(overlay.sim_ms, _sim_usec / 1000.0, 0.05)
	var frame_script_usec := _sim_usec
	_sim_usec = 0

	var playing := mode == Mode.PLAY and not paused
	if playing and run != null:
		run.stats["play_time"] += delta
	# After a boss, the results wait until its wreck has finished blowing up.
	if mode == Mode.PLAY and sim.state == GameSim.STATE_CLEAR \
			and sim.clear_time > CLEAR_DELAY + (2.4 if sim.boss_killed else 0.0) + (2.0 if sim.exit_style == "climb" else 0.0):
		_finish_stage()
	if _endless and mode == Mode.PLAY:
		if sim.loop_index != _endless_round:
			_endless_round = sim.loop_index
			_banner.text = "ROUND %d" % (_endless_round + 1)
			_banner_time = 3.0
		if sim.state == GameSim.STATE_DEAD and sim._dead_timer <= 0.0:
			_finish_endless()
	if mode != Mode.PLAY:
		# Keep the scenery drifting behind the menus.
		sim.scroll += delta * 8.0
		sim.time += delta

	var t0 := Time.get_ticks_usec()
	_drain_events()
	var alpha := Engine.get_physics_interpolation_fraction()
	view.render(alpha if playing else 1.0, delta, _tick_dt, playing)
	var view_usec := Time.get_ticks_usec() - t0
	overlay.view_ms = lerpf(overlay.view_ms, view_usec / 1000.0, 0.05)
	frame_script_usec += view_usec

	_update_overlays(delta, playing)
	_update_music()
	_elapsed += delta
	if _flow_test:
		_step_flow_test(delta)
	# Safety net for automated runs: a screenshot or screen check that has not finished long after
	# it should have closes the window anyway instead of leaving it open.
	if (_shot_path != "" or _screen_arg != "") and _elapsed > _shot_delay + 30.0:
		push_warning("Automated run timed out; closing")
		get_tree().quit(1)
	if _next_after > 0.0 and _elapsed >= _next_after:
		_next_after = 0.0
		_change_level(1)
	if _banner_time > 0.0:
		_banner_time -= delta
		_banner.modulate.a = clampf(_banner_time, 0.0, 1.0)
		_banner.visible = _banner_time > 0.0 and mode == Mode.PLAY
	if _bench != null and _bench.record(_elapsed, frame_ms, frame_script_usec, sim, world_viewport, get_viewport(), overlay):
		get_tree().quit()
	if _shot_path != "" and _elapsed >= _shot_delay:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("Saved screenshot to ", _shot_path)
		_shot_path = ""
		if _bench == null:
			get_tree().quit()


## Boss bar, damage numbers and the low-armor alarm.
func _update_overlays(delta: float, playing: bool) -> void:
	_exit_fade.position = _field_rect.position
	_exit_fade.size = _field_rect.size
	_exit_fade.color.a = smoothstep(0.84, 1.0, sim.climb) if mode == Mode.PLAY else 0.0
	var b := sim.boss
	var show_boss := mode == Mode.PLAY and b != null and b.alive
	_boss_bar.visible = show_boss
	if show_boss:
		var hp := clampf(b.hp / maxf(b.max_hp, 1.0), 0.0, 1.0)
		_boss_fill.size = Vector2(_boss_bar.size.x * hp, 12)
		var note := "   -   armored until its outer parts are destroyed" if b.parts_alive > 0 else ""
		var title := b.type.name.to_upper() + note
		if _boss_name.text != title:
			_boss_name.text = title
	for i in _numbers.size():
		if _number_life[i] > 0.0:
			_number_life[i] -= delta
			var l := _numbers[i]
			l.position.y -= 40.0 * delta
			l.modulate.a = clampf(_number_life[i] * 3.0, 0.0, 1.0)
			l.visible = _number_life[i] > 0.0 and mode == Mode.PLAY
	_update_sounds(playing)
	if playing and sim.player.alive and sim.player.armor < sim.player.armor_max * 0.3:
		_alarm_timer -= delta
		if _alarm_timer <= 0.0:
			_alarm_timer = 0.9
			Sfx.play_asset("sfx.alarm")
	else:
		_alarm_timer = 0.0


## Picks the track for where the player is: menu, shop, the stage's own music, or the boss theme.
func _update_music() -> void:
	match mode:
		Mode.MENU, Mode.END:
			Music.play("music.menu")
		Mode.SHOP, Mode.RESULTS:
			Music.play("music.shop")
		Mode.PLAY:
			if sim.boss != null and sim.boss.alive:
				Music.play("music.boss")
			else:
				Music.play(sim.music if sim.music != "" else "music.stage.frontier")


## Where a point on the gameplay plane is on screen (UI coordinates).
func _field_to_screen(x: float, y: float) -> Vector2:
	var px := view.camera.unproject_position(Vector3(x, 0.0, y))
	return _field_rect.position + Vector2(px.x / world_viewport.size.x, px.y / world_viewport.size.y) * _field_rect.size


func _show_damage_number(x: float, y: float, amount: float) -> void:
	if amount < 1.0 or not bool(Settings.values["damage_numbers"]):
		return
	var i := _number_next
	_number_next = (_number_next + 1) % _numbers.size()
	var l := _numbers[i]
	l.text = str(roundi(amount))
	l.add_theme_font_size_override("font_size", clampi(14 + int(amount / 40.0), 14, 30))
	l.position = _field_to_screen(x, y) + Vector2(randf_range(-14.0, 6.0), -14.0)
	_number_life[i] = 0.6


## Sounds that follow the state of the fight, not single events: enemy fire, the shield going
## down and coming back, a boss arriving, the railgun charging.
func _update_sounds(playing: bool) -> void:
	var p := sim.player
	var shots := sim.ebul.spawned
	if not playing or shots < _heard_shots:
		_heard_shots = shots
	elif shots > _heard_shots:
		# One soft sound for a volley, a little louder for a big one; never a machine-gun of them.
		var fresh := shots - _heard_shots
		_heard_shots = shots
		var id := "sfx.enemy.shot.frontier"
		if sim.music.contains("bloom"):
			id = "sfx.enemy.shot.bloom"
		elif sim.music.contains("pyre"):
			id = "sfx.enemy.shot.pyre"
		Sfx.play_asset(id, clampf(0.6 + fresh * 0.06, 0.6, 1.2), randf_range(0.92, 1.08), 0.06, randf_range(-0.5, 0.5))
	if not playing or not p.alive:
		_shield_was_up = true
		_boss_was_here = sim.boss != null
		return
	if p.shield_max > 0.0:
		if _shield_was_up and p.shield <= 0.0:
			_shield_was_up = false
			Sfx.play_asset("sfx.shield.down")
		elif not _shield_was_up and p.shield >= p.shield_max * 0.5:
			_shield_was_up = true
			Sfx.play_asset("sfx.shield.up")
	var boss_here := sim.boss != null and sim.boss.alive
	if boss_here and not _boss_was_here:
		Sfx.play_asset("sfx.boss.warning")
	_boss_was_here = boss_here
	for slot in 2:
		var w := p.weapons[slot]
		if w != null and w.behaviour == WeaponState.RAIL and w.charge > 0.0:
			var full := clampf(w.charge / maxf(w.charge_time, 0.001), 0.0, 1.0)
			# Rising while it fills; once full, a click and then only a quiet hum while it is held.
			if full >= 1.0:
				if not _rail_ready[slot]:
					_rail_ready[slot] = true
					Sfx.play_asset("sfx.weapon.rail.ready")
				Sfx.hold("charge%d" % slot, "sfx.weapon.rail.charge", 0.25, 1.0, 0.08)
			else:
				_rail_ready[slot] = false
				Sfx.hold("charge%d" % slot, "sfx.weapon.rail.charge", 0.4 + 0.6 * full, 0.8 + 0.7 * full, 0.08)
		else:
			_rail_ready[slot] = false


func _drain_events() -> void:
	var ev := sim.events
	for i in sim.event_count:
		var o := i * 4
		var type := int(ev[o])
		var value := ev[o + 3]
		var pan := ev[o + 1] / GameSim.HALF_W
		view.handle_event(type, ev[o + 1], ev[o + 2], value)
		match type:
			GameSim.EV_SHOT:
				var w := sim.player.weapons[int(value)]
				if w != null and w.behaviour == WeaponState.BEAM:
					# A beam is one held sound, not a string of shots.
					Sfx.hold("beam%d" % int(value), w.sound, 1.0, 1.0, 0.16)
				elif w != null:
					Sfx.play_asset(w.sound, 1.0, randf_range(0.96, 1.04), 0.045, pan * 0.5)
			GameSim.EV_SPECIAL:
				if value > 0.5 and sim.player.special != null:
					Sfx.play_asset(sim.player.special.sound, 1.0, randf_range(0.95, 1.05))
				else:
					Sfx.play_asset("sfx.special.empty")
			GameSim.EV_SPLASH:
				Sfx.play_asset("sfx.explosion", clampf(value * 0.08, 0.15, 0.5), randf_range(1.15, 1.4), 0.05, pan)
			GameSim.EV_EXPLOSION:
				# The size of the thing decides which explosion is heard: a drone pops, a carrier booms.
				if value >= 6.0:
					Sfx.play_asset("sfx.explosion.large", clampf(value * 0.12, 0.7, 1.0), randf_range(0.9, 1.1), 0.05, pan)
				elif value >= 3.2:
					Sfx.play_asset("sfx.explosion.medium", clampf(value * 0.2, 0.6, 1.0), randf_range(0.9, 1.1), 0.04, pan)
				else:
					Sfx.play_asset("sfx.explosion", clampf(value * 0.3, 0.5, 1.0), randf_range(0.9, 1.15), 0.03, pan)
			GameSim.EV_SHIELD_HIT:
				Sfx.play_asset("sfx.shield.hit", clampf(0.6 + value * 0.03, 0.6, 1.0), randf_range(0.95, 1.05), 0.05)
			GameSim.EV_HULL_HIT:
				Sfx.play_asset("sfx.hull.hit", clampf(0.6 + value * 0.03, 0.6, 1.0), randf_range(0.95, 1.05), 0.05)
			GameSim.EV_PICKUP:
				Sfx.play_asset("sfx.pickup", 1.0, 1.0 + value * 0.12, 0.03, pan * 0.5)
			GameSim.EV_DAMAGE:
				_show_damage_number(ev[o + 1], ev[o + 2], value)
			GameSim.EV_PHASE:
				Sfx.play_asset("sfx.boss.phase")
			GameSim.EV_BOSS_DEATH:
				Sfx.play_asset("sfx.explosion.boss", 1.0, 1.0, 0.0, pan * 0.5)
				print("Boss destroyed at %.1f s" % sim.level_time)
			GameSim.EV_STAGE_CLEAR:
				Sfx.play_asset("sfx.stage.clear")
				Music.dip(1.8)
				print("Stage cleared at %.1f s" % sim.level_time)
			GameSim.EV_PLAYER_DEAD:
				Sfx.play_asset("sfx.player.death")
				if run != null:
					run.stats["deaths"] += 1
			GameSim.EV_POWER:
				hud_left.power_flash = 1.0
				Sfx.play_asset("sfx.ui.power", 1.0, 0.8 + (1.0 - value) * 0.7)
	sim.event_count = 0
