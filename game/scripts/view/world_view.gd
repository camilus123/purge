class_name WorldView
extends Node3D
## Draws the simulation in 3D. Lives inside the playfield SubViewport.
## Gameplay (x, y) maps to world (X, Z); Y is up toward the camera.

const FOV := 30.0          # vertical field of view, degrees
const TILT := 10.0         # camera tilt away from straight down, degrees
const BULLET_HEIGHT := 0.6
const FX_MAX := 1536
const SMOKE_MAX := 256
const SHADOW_OFFSET := Vector2(7.0, 10.0)   # where a ship's shadow falls on the ground, relative to the ship
const STRIDE := 16         # MultiMesh floats per instance: 12 transform + 4 custom

var sim: GameSim
var show_player: bool = true   # false behind the menus
var camera: Camera3D
var environment: Environment

var _ship_root: Node3D
var _ship: Node3D
var _shield: MeshInstance3D
var _shield_mat: ShaderMaterial
var _shield_flash: float = 0.0

var _pb_mm: MultiMesh
var _eb_mm: MultiMesh
var _fx_mm: MultiMesh
var _pb_buf: PackedFloat32Array
var _eb_buf: PackedFloat32Array
var _fx_buf: PackedFloat32Array
var _add_mat: ShaderMaterial
var _solid_mat: ShaderMaterial
var _fx_mat: ShaderMaterial

var _terrain: TerrainBackground
var _orbit: OrbitBackground
var _bg_root: Node3D
var _bg_type: String = ""

var _enemy_nodes: Array[Node3D] = []
var _enemy_uid: PackedInt32Array
var _enemy_flash: PackedByteArray
var _node_pool: Dictionary = {}   # model id -> Array of free Node3D
var _flash_mat: StandardMaterial3D
var _flash_mat_big: StandardMaterial3D

# Effects are purely visual, so they run on frame time, not simulation time.
var _fx_count: int = 0
var _fx_x: PackedFloat32Array
var _fx_y: PackedFloat32Array
var _fx_vx: PackedFloat32Array
var _fx_vy: PackedFloat32Array
var _fx_life: PackedFloat32Array
var _fx_inv_life: PackedFloat32Array
var _fx_scale: PackedFloat32Array
var _fx_kind: PackedInt32Array
var _k_spark: int
var _k_hit: int
var _k_flash: int
var _k_trail: int
var _k_muzzle: int
var _k_rail: int
var _k_shock: int
var _k_aura: int
var _k_fire: int
var _k_ring: int
var _k_smoke: int
var _k_engine: int
var _fx_seed: PackedFloat32Array
var _smoke_mm: MultiMesh
var _smoke_buf: PackedFloat32Array
var _smoke_mat: ShaderMaterial
var _shadow_mm: MultiMesh
var _shadow_buf: PackedFloat32Array
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _map_cache: Dictionary = {}
# A destroyed boss: its model stays on screen, burning and breaking up, before the final blast.
var _wreck: Node3D
var _wreck_t: float = 0.0
var _wreck_next: float = 0.0
var _wreck_pos: Vector2
var _wreck_radius: float = 10.0
const WRECK_TIME := 2.6

## Emitted for explosions the view adds by itself (a boss breaking up), so they can be heard.
signal boom(volume: float, pitch: float)
var _k_pickup: PackedInt32Array
var _pickup_mm: MultiMesh
var _pickup_buf: PackedFloat32Array
var _render_alpha: float = 1.0
var _trail_acc: float = 0.0
var _shake: float = 0.0
var _cam_base: Vector3
var _walls: PassageWalls = null      # the closing walls of a level that has them
var _rng := RandomNumberGenerator.new()


## Width / height of the playfield viewport such that the bottom edge of the
## playfield exactly spans the viewport width.
static func playfield_aspect() -> float:
	var a := deg_to_rad(FOV * 0.5)
	var th := deg_to_rad(TILT)
	var h := 2.0 * GameSim.HALF_H / (tan(th + a) - tan(th - a))
	var half_w_at_aspect_1 := h * sin(a) / cos(th - a)
	return GameSim.HALF_W / half_w_at_aspect_1


func setup(p_sim: GameSim) -> void:
	sim = p_sim
	_build_camera()
	_build_background()
	_build_ship()
	_build_sprites()
	_enemy_nodes.resize(GameSim.MAX_ENEMIES)
	_enemy_uid.resize(GameSim.MAX_ENEMIES)
	_enemy_flash.resize(GameSim.MAX_ENEMIES)
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.albedo_color = Color(0.45, 0.45, 0.45)
	# Large enemies are under fire almost all the time; a gentler flash keeps them recognisable.
	_flash_mat_big = _flash_mat.duplicate()
	_flash_mat_big.albedo_color = Color(0.16, 0.16, 0.16)


func _build_camera() -> void:
	var a := deg_to_rad(FOV * 0.5)
	var th := deg_to_rad(TILT)
	var h := 2.0 * GameSim.HALF_H / (tan(th + a) - tan(th - a))
	var cz := GameSim.HALF_H + h * tan(th - a)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 20.0
	camera.far = 1200.0
	_cam_base = Vector3(0.0, h, cz)
	camera.position = _cam_base
	camera.rotation_degrees = Vector3(-(90.0 - TILT), 0.0, 0.0)
	add_child(camera)
	camera.make_current()

	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.01)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.45, 0.52, 0.7)
	environment.ambient_light_energy = 0.55
	# A sky nobody sees directly: it is what metal surfaces reflect.
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.1, 0.17, 0.32)
	sky_mat.sky_horizon_color = Color(0.4, 0.45, 0.52)
	sky_mat.ground_bottom_color = Color(0.1, 0.1, 0.12)
	sky_mat.ground_horizon_color = Color(0.5, 0.5, 0.5)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.sky = sky
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.ssao_enabled = bool(Settings.values["shadows"])
	environment.ssao_radius = 1.6
	environment.ssao_intensity = 1.6
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = bool(Settings.values["glow"])
	environment.glow_intensity = 0.9
	environment.glow_bloom = 0.03
	environment.glow_hdr_threshold = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	camera.environment = environment

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	_sun.light_energy = 1.9
	_sun.light_color = Color(1.0, 0.97, 0.92)
	_sun.shadow_enabled = bool(Settings.values["shadows"])
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 320.0
	_sun.shadow_blur = 1.5
	add_child(_sun)
	# A weak second light from the other side and below: sky or ground glow, coloured per backdrop.
	_fill = DirectionalLight3D.new()
	_fill.rotation_degrees = Vector3(25.0, -140.0, 0.0)
	_fill.light_energy = 0.45
	_fill.light_color = Color(0.5, 0.65, 1.0)
	_fill.shadow_enabled = false
	add_child(_fill)


## Builds the backdrop the current level asks for. Safe to call again after a level change.
func rebuild_background() -> void:
	if _bg_root != null:
		_bg_root.queue_free()
	_terrain = null
	_orbit = null
	_walls = null
	_build_background()


func _build_background() -> void:
	_bg_root = Node3D.new()
	add_child(_bg_root)
	_bg_type = String(sim.background.get("type", "orbit"))
	sim.ground_rise = Callable()
	_apply_light_mood()
	if _bg_type == "terrain":
		_terrain = TerrainBackground.new()
		_bg_root.add_child(_terrain)
		var config: Dictionary = sim.background.duplicate()
		config["detail"] = bool(Settings.values["background_detail"])
		config["brightness_scale"] = float(Settings.values["background_brightness"])
		config["shadows"] = bool(Settings.values["shadows"])
		config["shimmer"] = bool(Settings.values["heat_shimmer"])
		config["hills"] = bool(Settings.values["real_hills"])
		# Ground photos (skipped with "Buildings, trees and clouds" off, which is the low-detail ground).
		var ground_tex: Dictionary = {}
		if config["detail"]:
			for n: String in TerrainBackground.GROUND_TEXTURES:
				var id := "tex.ground." + n
				if Assets.has("textures", id) and Assets.texture(id) != null:
					ground_tex[n] = [Assets.texture(id), Assets.texture_average(id)]
		config["ground_textures"] = ground_tex
		_load_stage_map(config)
		config["wave_texture"] = Assets.texture("tex.waves") if config["detail"] and Assets.has("textures", "tex.waves") else null
		_terrain.setup(config)
		# Pools and fire that land on a hill are carried along at the hill's speed.
		if _terrain.has_relief():
			sim.ground_rise = func(px: float, py: float) -> float: return _terrain.rise_under(px, py, _cam_base) if _terrain != null else 0.0
		_walls = null
		if sim.walls_on:
			_walls = PassageWalls.new()
			_bg_root.add_child(_walls)
			_walls.setup(sim, _terrain._theme_look(config))
		return
	_orbit = OrbitBackground.new()
	_bg_root.add_child(_orbit)
	_orbit.setup(sim.background)


## Reads a stage's designed map (layout numbers and the two baked images) into `config`. A stage
## without one, or with files missing, keeps the endless rule-made ground.
func _load_stage_map(config: Dictionary) -> void:
	var base := String(config.get("map_base", ""))
	if base == "" or not FileAccess.file_exists(base + ".json"):
		return
	if _map_cache.get("base", "") != base:
		_map_cache = {"base": base}
		var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
		var ground := Image.load_from_file(base + "_ground.png")
		var roads := Image.load_from_file(base + "_roads.png")
		# Bridges are optional: without the file there simply are none.
		var over: Image = Image.load_from_file(base + "_over.png") if FileAccess.file_exists(base + "_over.png") else null
		if over == null or over.is_empty():
			over = Image.create(4, 4, false, Image.FORMAT_RGBA8)
			over.fill(Color(1, 0, 0, 0))
		if layout is Dictionary and ground != null and roads != null and not ground.is_empty() and not roads.is_empty():
			var width := float(layout.get("width", 144.0))
			var length := float(layout.get("length", 3200.0))
			_map_cache["rect"] = [-width * 0.5, float(layout.get("y_top", 160.0)) - length, width, length]
			_map_cache["ground_img"] = ground
			_map_cache["roads_img"] = roads
			_map_cache["ground_tex"] = ImageTexture.create_from_image(ground)
			_map_cache["roads_tex"] = ImageTexture.create_from_image(roads)
			_map_cache["over_tex"] = ImageTexture.create_from_image(over)
			for extra: String in ["cover", "colour", "lamps"]:
				if FileAccess.file_exists(base + "_" + extra + ".png"):
					var img := Image.load_from_file(base + "_" + extra + ".png")
					if img != null and not img.is_empty():
						_map_cache[extra + "_tex"] = ImageTexture.create_from_image(img)
					_map_cache[extra + "_img"] = img
			# Real building outlines, and the picture of where they stand.
			if FileAccess.file_exists(base + "_buildings.json"):
				var listed: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + "_buildings.json"))
				if listed is Dictionary and listed.get("buildings") is Array:
					_map_cache["buildings"] = listed["buildings"]
					_map_cache["landmarks"] = listed.get("landmarks", [])
					var roofs: Image = Image.load_from_file(base + "_roofs.png") if FileAccess.file_exists(base + "_roofs.png") else null
					if roofs != null and not roofs.is_empty():
						_map_cache["roofs_img"] = roofs
			# The alien growth placed on this map: where it is, and its sites and tendrils.
			if FileAccess.file_exists(base + "_growth.json") and FileAccess.file_exists(base + "_growth.png"):
				var grown: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + "_growth.json"))
				var growth_img := Image.load_from_file(base + "_growth.png")
				if grown is Dictionary and growth_img != null and not growth_img.is_empty():
					_map_cache["growth"] = grown
					_map_cache["growth_img"] = growth_img
					_map_cache["growth_tex"] = ImageTexture.create_from_image(growth_img)
			if FileAccess.file_exists(base + "_hills.png"):
				var hills := Image.load_from_file(base + "_hills.png")
				if hills != null and not hills.is_empty():
					_map_cache["hills_img"] = hills
					_map_cache["hills_tex"] = ImageTexture.create_from_image(hills)
			if FileAccess.file_exists(base + "_relief.png"):
				var relief := Image.load_from_file(base + "_relief.png")
				if relief != null and not relief.is_empty():
					_map_cache["relief_tex"] = ImageTexture.create_from_image(relief)
		else:
			push_warning("Stage map '%s' could not be read; using the rule-made ground" % base)
	if _map_cache.has("rect"):
		config["stage_map"] = _map_cache


## Colours the lights to suit the backdrop: lava glows up from below, creep casts a sickly green.
func _apply_light_mood() -> void:
	if _sun == null:
		return
	var theme := String(sim.background.get("theme", ""))
	var sun_color := Color(1.0, 0.97, 0.92)
	var fill_color := Color(0.5, 0.65, 1.0)
	var fill_energy := 0.45
	if theme.begins_with("pyre") or theme == "hellscape":
		sun_color = Color(1.0, 0.85, 0.75)
		fill_color = Color(1.0, 0.38, 0.08)
		fill_energy = 1.1
	elif theme.begins_with("bloom") or theme == "hive":
		sun_color = Color(0.95, 0.95, 0.85)
		fill_color = Color(0.5, 0.9, 0.25)
		fill_energy = 0.7
	elif theme == "city_dusk":
		sun_color = Color(1.0, 0.75, 0.55)
		fill_color = Color(0.45, 0.5, 0.9)
		fill_energy = 0.6
	_sun.light_color = sun_color
	_fill.light_color = fill_color
	_fill.light_energy = fill_energy
	_sun.shadow_enabled = bool(Settings.values["shadows"])
	environment.ssao_enabled = bool(Settings.values["shadows"])


func _build_ship() -> void:
	_ship_root = Node3D.new()
	add_child(_ship_root)
	_ship = Assets.instantiate_model(sim.ship_model)
	_ship_root.add_child(_ship)

	_shield = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	_shield.mesh = s
	_shield.scale = Vector3(4.6, 3.0, 5.0)
	_shield_mat = ShaderMaterial.new()
	_shield_mat.shader = load("res://shaders/shield.gdshader")
	_shield.material_override = _shield_mat
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ship_root.add_child(_shield)
	refresh_loadout()


## Call after the player's equipment changes.
func refresh_loadout() -> void:
	var tint := Assets.shield_color(sim.player.shield_visual)
	_shield_mat.set_shader_parameter("tint", tint)


func _build_sprites() -> void:
	_k_spark = sim.kind_of("fx.spark")
	_k_hit = sim.kind_of("fx.spark.hit")
	_k_flash = sim.kind_of("fx.flash")
	_k_trail = sim.kind_of("fx.trail")
	_k_muzzle = sim.kind_of("fx.muzzle")
	_k_rail = sim.kind_of("proj.rail.trace")
	_k_shock = sim.kind_of("fx.shockwave")
	_k_aura = sim.kind_of("fx.aura")
	_k_fire = sim.kind_of("fx.fire")
	_k_ring = sim.kind_of("fx.ring")
	_k_smoke = sim.kind_of("fx.smoke")
	_k_engine = sim.kind_of("fx.engine")
	_k_pickup = PackedInt32Array([sim.kind_of("pickup.credits"), sim.kind_of("pickup.repair"),
			sim.kind_of("pickup.shield"), sim.kind_of("pickup.ammo")])

	_add_mat = ShaderMaterial.new()
	_add_mat.shader = load("res://shaders/sprite_add.gdshader")
	_add_mat.render_priority = 2
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = load("res://shaders/sprite_fx.gdshader")
	_fx_mat.render_priority = 1
	_smoke_mat = ShaderMaterial.new()
	_smoke_mat.shader = load("res://shaders/sprite_smoke.gdshader")
	_smoke_mat.render_priority = 0
	_solid_mat = ShaderMaterial.new()
	_solid_mat.shader = load("res://shaders/sprite_solid.gdshader")
	_solid_mat.render_priority = 3
	refresh_sprite_table()

	_fx_buf = _make_buffer(FX_MAX)
	_smoke_buf = _make_buffer(SMOKE_MAX)
	_smoke_mm = _make_multimesh(SMOKE_MAX, _smoke_mat)
	_fx_seed.resize(FX_MAX)
	_pb_buf = _make_buffer(GameSim.PLAYER_BULLETS)
	_eb_buf = _make_buffer(GameSim.ENEMY_BULLETS)
	_fx_mm = _make_multimesh(FX_MAX, _fx_mat)
	_pb_mm = _make_multimesh(GameSim.PLAYER_BULLETS, _add_mat)
	_eb_mm = _make_multimesh(GameSim.ENEMY_BULLETS, _solid_mat)

	_fx_x.resize(FX_MAX)
	_fx_y.resize(FX_MAX)
	_fx_vx.resize(FX_MAX)
	_fx_vy.resize(FX_MAX)
	_fx_life.resize(FX_MAX)
	_fx_inv_life.resize(FX_MAX)
	_fx_scale.resize(FX_MAX)
	_fx_kind.resize(FX_MAX)


## Rebuilds the shader lookup tables from the visual ids the simulation has registered.
func refresh_sprite_table() -> void:
	var colors := PackedVector4Array()
	var shapes := PackedVector4Array()
	colors.resize(48)
	shapes.resize(48)
	for k in mini(sim.kind_names.size(), 48):
		var id := sim.kind_names[k]
		var s := Assets.sprite(id)
		var c: Array = s["color"]
		var i: float = s.get("intensity", 2.0)
		colors[k] = Vector4(c[0] * i, c[1] * i, c[2] * i, s.get("alpha", 1.0))
		shapes[k] = Vector4(s["width"], s["length"], s.get("core", 0.3), float(["glow", "puff", "ring", "smoke", "pool"].find(String(s.get("mode", "glow")))))
	for m: ShaderMaterial in [_add_mat, _fx_mat, _solid_mat, _smoke_mat]:
		m.set_shader_parameter("colors", colors)
		m.set_shader_parameter("shapes", shapes)


func _make_buffer(capacity: int) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(capacity * STRIDE)
	for i in capacity:
		var o := i * STRIDE
		buf[o] = 1.0
		buf[o + 5] = 1.0
		buf[o + 10] = 1.0
		buf[o + 7] = BULLET_HEIGHT
		buf[o + 13] = 1.0
	return buf


func _make_multimesh(capacity: int, mat: ShaderMaterial) -> MultiMesh:
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-80, -5, -90), Vector3(160, 10, 180))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return mm


# ---------------------------------------------------------------- events

func handle_event(type: int, ex: float, ey: float, value: float) -> void:
	match type:
		GameSim.EV_EXPLOSION:
			_explode(ex, ey, value)
		GameSim.EV_HIT:
			for i in 2:
				_spawn_fx(_k_hit, ex, ey, _rng.randf_range(-30, 30), _rng.randf_range(10, 60), 0.12, 1.0)
		GameSim.EV_SHIELD_HIT:
			_shield_flash = 1.0
		GameSim.EV_HULL_HIT:
			_shake = minf(1.0, _shake + 0.25 + value * 0.02)
			for i in 6:
				var a := _rng.randf() * TAU
				var sp := _rng.randf_range(20, 60)
				_spawn_fx(_k_spark, ex, ey, cos(a) * sp, sin(a) * sp, 0.3, 1.0)
		GameSim.EV_SHOT:
			_spawn_fx(_k_muzzle, ex, ey - 0.5, 0.0, 0.0, 0.04, 1.0)
		GameSim.EV_RESTART:
			_fx_count = 0
			_shake = 0.0
			_end_wreck(false)
		GameSim.EV_BOSS_DEATH:
			_end_wreck(false)
			var slot := int(value)
			var node: Node3D = _enemy_nodes[slot]
			if node != null:
				# Take the model out of the enemy list but keep it on screen.
				_enemy_nodes[slot] = null
				_set_overlay(node, null)
				_wreck = node
				_wreck_t = 0.0
				_wreck_next = 0.0
				_wreck_pos = Vector2(ex, ey)
				_wreck_radius = maxf(sim.enemies[slot].radius, sim.enemies[slot].type.extent)
				_shake = 1.0
		GameSim.EV_SPLASH:
			_spawn_fx(_k_flash, ex, ey, 0.0, 0.0, 0.12, value * 1.6)
			for i in 6:
				var a := _rng.randf() * TAU
				var sp := _rng.randf_range(10.0, 30.0 + value * 4.0)
				_spawn_fx(_k_spark, ex, ey, cos(a) * sp, sin(a) * sp, 0.25, 1.0)
			_shake = minf(1.0, _shake + 0.02 + value * 0.004)
		GameSim.EV_RAIL:
			# A bright trace along the shot that fades out quickly.
			var d := 0.0
			while d < value:
				_spawn_fx(_k_rail, ex, ey - d - 2.0, 0.0, -0.01, 0.22, 1.0)
				d += 4.0
			_shake = minf(1.0, _shake + 0.12)
		GameSim.EV_PICKUP:
			for i in 8:
				var a := TAU * i / 8.0
				_spawn_fx(_k_pickup[clampi(int(value), 0, 3)], ex, ey, cos(a) * 28.0, sin(a) * 28.0, 0.25, 0.35)
		GameSim.EV_PHASE:
			_spawn_fx(_k_flash, ex, ey, 0.0, 0.0, 0.4, value * 5.0)
			for i in 48:
				var a := TAU * i / 48.0
				_spawn_fx(_k_spark, ex, ey, cos(a) * 90.0, sin(a) * 90.0, 0.5, 1.4)
			_shake = minf(1.0, _shake + 0.6)
		GameSim.EV_SHOCKWAVE:
			_spawn_fx(_k_flash, ex, ey, 0.0, 0.0, 0.35, 40.0)
			for i in 96:
				var a := TAU * i / 96.0
				_spawn_fx(_k_shock, ex, ey, cos(a) * 140.0, sin(a) * 140.0, 0.5, 1.6)
			_shake = 1.0


## An explosion: a flash, a shock ring, balls of fire, smoke that lingers and drifts, and sparks.
func _explode(ex: float, ey: float, radius: float) -> void:
	_spawn_fx(_k_flash, ex, ey, 0.0, 0.0, 0.14, radius * 2.4)
	_spawn_fx(_k_ring, ex, ey, 0.0, 0.0, 0.28 + radius * 0.02, radius * 1.5)
	var drift := sim.scroll_speed
	for i in int(2 + radius * 0.7):
		var a := _rng.randf() * TAU
		var r := _rng.randf() * radius * 0.6
		_spawn_fx(_k_fire, ex + cos(a) * r, ey + sin(a) * r, cos(a) * 6.0, sin(a) * 6.0 + drift,
				_rng.randf_range(0.3, 0.55) + radius * 0.015, radius * _rng.randf_range(0.45, 0.8))
	for i in int(1 + radius * 0.45):
		var a := _rng.randf() * TAU
		var r := _rng.randf() * radius * 0.5
		_spawn_fx(_k_smoke, ex + cos(a) * r, ey + sin(a) * r, cos(a) * 4.0, sin(a) * 4.0 + drift * 1.5,
				_rng.randf_range(0.8, 1.4), radius * _rng.randf_range(0.6, 1.0))
	var n := int(6 + radius * 2.0)
	for i in n:
		var a := _rng.randf() * TAU
		var sp := _rng.randf_range(15.0, 55.0 + radius * 6.0)
		_spawn_fx(_k_spark, ex, ey, cos(a) * sp, sin(a) * sp + drift, _rng.randf_range(0.25, 0.6), 1.0)
	_shake = minf(1.0, _shake + radius * 0.035)


func _spawn_fx(kind: int, fx: float, fy: float, fvx: float, fvy: float, life: float, scale: float) -> void:
	if _fx_count >= FX_MAX:
		return
	# Sparks are decoration; the options can thin them out.
	if (kind == _k_spark or kind == _k_hit or kind == _k_smoke) and _rng.randf() > float(Settings.values["effects_density"]):
		return
	var i := _fx_count
	_fx_x[i] = fx
	_fx_y[i] = fy
	_fx_vx[i] = fvx
	_fx_vy[i] = fvy
	_fx_life[i] = life
	_fx_inv_life[i] = 1.0 / life
	_fx_scale[i] = scale
	_fx_kind[i] = kind
	_fx_seed[i] = _rng.randf_range(0.5, 1.5)
	_fx_count += 1


# ---------------------------------------------------------------- per-frame draw

## alpha: how far between the previous and the current simulation tick this frame is (0..1).
func render(alpha: float, frame_dt: float, tick_dt: float, running: bool) -> void:
	var p := sim.player

	# Player ship
	var px := lerpf(p.ox, p.x, alpha)
	var py := lerpf(p.oy, p.y, alpha)
	_ship_root.position = Vector3(px, 0.0, py)
	var blink := p.invulnerable > 0.0 and fmod(p.invulnerable, 0.2) > 0.1
	_ship_root.visible = p.alive and show_player
	_ship.visible = not blink
	_ship.rotation.z = lerpf(_ship.rotation.z, -clampf(p.vx / maxf(p.max_speed, 1.0), -1.0, 1.0) * 0.55,
			minf(1.0, frame_dt * 14.0))
	# Climbing out at the end of a stage: the nose comes up and the ship rises towards the camera.
	var rise := sim.climb * sim.climb * (3.0 - 2.0 * sim.climb)
	# The pilot hauls the stick back: the nose swings up through almost a right angle in the first
	# half of the climb, until we are looking at the ship from the front. Then it comes straight at us.
	_ship.rotation.x = smoothstep(0.0, 0.55, sim.climb) * deg_to_rad(86.0)
	_ship_root.scale = Vector3.ONE * (1.0 + rise * rise * 1.4 + smoothstep(0.5, 1.0, sim.climb) * 2.2)
	if sim.climb > 0.0:
		_shake = maxf(_shake, 0.12 + sim.climb * 0.25)
	_shield_flash = maxf(0.0, _shield_flash - frame_dt * 5.0)
	var charge := 0.0
	if p.shield_max > 0.0:
		charge = p.shield / p.shield_max
	_shield.visible = charge > 0.0 or _shield_flash > 0.0
	_shield_mat.set_shader_parameter("strength", charge)
	_shield_mat.set_shader_parameter("flash", _shield_flash)

	# Engine trail
	if running and p.alive:
		_trail_acc += frame_dt * 60.0
		while _trail_acc >= 1.0:
			_trail_acc -= 1.0
			# One puff from each engine, every time.
			var big := _ship_root.scale.x
			if cos(_ship.rotation.x) > 0.3:      # not once the ship stands on its tail: the trail is behind it
				_spawn_fx(_k_trail, px - 0.95 * big, py + 4.2 * big, p.vx * 0.2, 55.0, 0.16, big)
				_spawn_fx(_k_trail, px + 0.95 * big, py + 4.2 * big, p.vx * 0.2, 55.0, 0.16, big)
			if sim.climb > 0.05 and cos(_ship.rotation.x) > 0.3:
				# Full power: fire and a little smoke pour out behind.
				var away := cos(_ship.rotation.x)      # the exhaust streams back less and less as the ship stands up
				_spawn_fx(_k_fire, px + _rng.randf_range(-1.2, 1.2) * big, py + (1.0 + 4.0 * away) * big, _rng.randf_range(-12.0, 12.0) * (1.0 - away),
						(70.0 + sim.climb * 90.0) * away + _rng.randf_range(-12.0, 12.0) * (1.0 - away), 0.3, big * (1.0 + sim.climb * 1.6))
				if _rng.randf() < 0.25:
					_spawn_fx(_k_smoke, px, py + 7.0 * big, _rng.randf_range(-6.0, 6.0), 60.0, 0.9, big * 1.6)

	_render_enemies(alpha)
	if _wreck != null:
		_update_wreck(frame_dt if running else 0.0)
	_draw_shadows(alpha, px, py)

	var lag := (1.0 - alpha) * tick_dt if running else 0.0
	_add_mat.set_shader_parameter("lag", lag)
	_solid_mat.set_shader_parameter("lag", lag)
	_fill_bullets(sim.pbul, _pb_mm, _pb_buf)
	_fill_bullets(sim.ebul, _eb_mm, _eb_buf)
	_render_alpha = alpha
	_update_fx(frame_dt if running else 0.0)

	# Background
	if _terrain != null:
		_terrain.update(sim.scroll)
		if _walls != null:
			_walls.update()
	elif _orbit != null:
		_orbit.update(sim.scroll, sim.time)

	# Screen shake
	var shake_amount: float = _shake * _shake * 1.6 * float(Settings.values["screen_shake"])
	_shake = maxf(0.0, _shake - frame_dt * 2.5)
	if shake_amount > 0.001:
		camera.position = _cam_base + Vector3(_rng.randf_range(-1, 1), 0.0, _rng.randf_range(-1, 1)) * shake_amount
	else:
		camera.position = _cam_base


func _render_enemies(alpha: float) -> void:
	var now := sim.time
	var enemies := sim.enemies
	for i in GameSim.MAX_ENEMIES:
		var e := enemies[i]
		var node: Node3D = _enemy_nodes[i]
		if not e.alive:
			if node != null:
				_release_node(i)
			continue
		if node != null and _enemy_uid[i] != e.uid:
			_release_node(i)
			node = null
		if node == null:
			node = _acquire_node(e.type.model)
			_enemy_nodes[i] = node
			_enemy_uid[i] = e.uid
			_enemy_flash[i] = 0
		var ex := lerpf(e.ox, e.x, alpha)
		# Everything banks into its turns. A part (turret) is carried around its parent's roll
		# axis with the same angle, so it stays bolted to the same spot on the tilted hull.
		var ey := lerpf(e.oy, e.y, alpha)
		if e.parent_slot >= 0:
			var parent := enemies[e.parent_slot]
			var roll := clampf((parent.x - parent.ox) * 3.0, -0.6, 0.6)
			var px := lerpf(parent.ox, parent.x, alpha)
			var mount := 1.3   # height of the mount above the parent's centre line
			node.position = Vector3(px + e.off_x * cos(roll) - mount * sin(roll), e.off_x * sin(roll) + mount * cos(roll), ey)
			node.rotation.z = roll
		else:
			node.position = Vector3(ex, 0.0, ey)
			node.rotation.z = clampf((e.x - e.ox) * 3.0, -0.6, 0.6)
		var flashing := 1 if (now - e.hit_time < 0.05 and fmod(now, 0.12) < 0.06) else 0
		if flashing != _enemy_flash[i]:
			_enemy_flash[i] = flashing
			_set_overlay(node, (_flash_mat_big if e.radius > 7.0 else _flash_mat) if flashing == 1 else null)


## A boss going down: explosions walk across the hull while it lists and sinks, then it goes up
## in one great blast.
func _update_wreck(dt: float) -> void:
	_wreck_t += dt
	var t := _wreck_t
	_wreck_pos.y += sim.scroll_speed * 0.4 * dt
	_wreck.position = Vector3(_wreck_pos.x + _rng.randf_range(-0.25, 0.25), -t * t * 1.6, _wreck_pos.y)
	_wreck.rotation.z = t * 0.16
	_wreck.rotation.x = t * 0.07
	_wreck_next -= dt
	if _wreck_next <= 0.0 and dt > 0.0:
		# Faster and bigger as it goes.
		_wreck_next = lerpf(0.16, 0.05, t / WRECK_TIME)
		var a := _rng.randf() * TAU
		var r := _rng.randf() * _wreck_radius
		var size := _rng.randf_range(2.5, 5.0) + t
		_explode(_wreck_pos.x + cos(a) * r, _wreck_pos.y + sin(a) * r * 0.8, size)
		boom.emit(clampf(size * 0.12, 0.3, 0.8), _rng.randf_range(0.7, 1.3))
	if t >= WRECK_TIME:
		_end_wreck(true)


func _end_wreck(blast: bool) -> void:
	if _wreck == null:
		return
	if blast:
		var x := _wreck_pos.x
		var y := _wreck_pos.y
		var r := _wreck_radius
		_spawn_fx(_k_flash, x, y, 0.0, 0.0, 0.5, r * 9.0)
		for k in 3:
			_spawn_fx(_k_ring, x, y, 0.0, 0.0, 0.5 + k * 0.25, r * (2.5 + k * 2.0))
		_explode(x, y, r * 1.5)
		for k in 7:
			var a := TAU * k / 7.0
			_explode(x + cos(a) * r * 0.9, y + sin(a) * r * 0.7, r * 0.7)
		for k in 70:
			var a := _rng.randf() * TAU
			var sp := _rng.randf_range(40.0, 170.0)
			_spawn_fx(_k_spark, x, y, cos(a) * sp, sin(a) * sp, _rng.randf_range(0.5, 1.1), 1.6)
		_shake = 1.0
		boom.emit(1.0, 0.55)
		boom.emit(0.8, 0.8)
	var model: String = _wreck.get_meta("model")
	_wreck.visible = false
	_wreck.rotation = Vector3.ZERO
	if not _node_pool.has(model):
		_node_pool[model] = []
	(_node_pool[model] as Array).append(_wreck)
	_wreck = null


## Soft dark patches on the ground below the ship and every enemy (planet surfaces only).
var _shadow_mat: ShaderMaterial


## The "Full heat shimmer" option can be switched while a stage is running.
func apply_heat_shimmer() -> void:
	if _terrain != null:
		_terrain.set_full_shimmer(bool(Settings.values["heat_shimmer"]))


func _draw_shadows(alpha: float, px: float, py: float) -> void:
	if _shadow_mm == null:
		var quad := PlaneMesh.new()
		quad.size = Vector2(1, 1)
		_shadow_mm = MultiMesh.new()
		_shadow_mm.transform_format = MultiMesh.TRANSFORM_3D
		_shadow_mm.mesh = quad
		_shadow_mm.instance_count = GameSim.MAX_ENEMIES + 1
		_shadow_mm.visible_instance_count = 0
		_shadow_mm.custom_aabb = AABB(Vector3(-120, -60, -120), Vector3(240, 80, 240))
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/shadow_blob.gdshader")
		_shadow_mat = mat
		quad.subdivide_width = 3
		quad.subdivide_depth = 3
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = _shadow_mm
		inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		_shadow_buf.resize((GameSim.MAX_ENEMIES + 1) * 12)
	if _terrain == null or not bool(Settings.values["shadows"]):
		_shadow_mm.visible_instance_count = 0
		return
	# Over raised ground the patches are laid on the hills.
	_shadow_mat.set_shader_parameter("raised", 1.0 if _terrain.raised else 0.0)
	_shadow_mat.set_shader_parameter("scroll", _terrain.ground_scroll)
	_shadow_mat.set_shader_parameter("map_offset", _terrain.map_offset())
	_terrain.apply_ground_shape(_shadow_mat)
	var buf := _shadow_buf
	var gy := TerrainBackground.GROUND_Y + 0.4
	var n := 0
	if sim.player.alive and show_player:
		n = _put_shadow(buf, n, px, py, 7.5, 7.0, gy)
	for e in sim.enemies:
		if e.alive and e.parent_slot < 0:
			var size := maxf(e.radius, e.type.extent) * 2.0
			n = _put_shadow(buf, n, lerpf(e.ox, e.x, alpha), lerpf(e.oy, e.y, alpha), size, size, gy)
	_shadow_mm.buffer = buf
	_shadow_mm.visible_instance_count = n


func _put_shadow(buf: PackedFloat32Array, n: int, x: float, y: float, w: float, l: float, gy: float) -> int:
	var o := n * 12
	buf[o] = w
	buf[o + 1] = 0.0
	buf[o + 2] = 0.0
	buf[o + 3] = x + SHADOW_OFFSET.x
	buf[o + 4] = 0.0
	buf[o + 5] = 1.0
	buf[o + 6] = 0.0
	buf[o + 7] = gy
	buf[o + 8] = 0.0
	buf[o + 9] = 0.0
	buf[o + 10] = l
	buf[o + 11] = y + SHADOW_OFFSET.y
	return n + 1


func _acquire_node(model: String) -> Node3D:
	var free: Array = _node_pool.get(model, [])
	var node: Node3D
	if free.is_empty():
		node = Assets.instantiate_model(model)
		node.set_meta("model", model)
		# Remember the meshes once so the hit flash does not search the tree every time.
		var meshes: Array = []
		if node is MeshInstance3D:
			meshes.append(node)
		meshes.append_array(node.find_children("*", "MeshInstance3D", true, false))
		node.set_meta("meshes", meshes)
		add_child(node)
	else:
		node = free.pop_back()
	node.visible = true
	return node


func _set_overlay(node: Node3D, mat: Material) -> void:
	for m: MeshInstance3D in node.get_meta("meshes"):
		m.material_overlay = mat


func _release_node(slot: int) -> void:
	var node := _enemy_nodes[slot]
	node.visible = false
	_set_overlay(node, null)
	var model: String = node.get_meta("model")
	if not _node_pool.has(model):
		_node_pool[model] = []
	(_node_pool[model] as Array).append(node)
	_enemy_nodes[slot] = null


## Drops every pooled model so changed assets are picked up (hot reload).
func reset_models() -> void:
	for i in _enemy_nodes.size():
		if _enemy_nodes[i] != null:
			_enemy_nodes[i].queue_free()
			_enemy_nodes[i] = null
	for model: String in _node_pool:
		for n: Node in _node_pool[model]:
			n.queue_free()
	_node_pool.clear()
	_ship.queue_free()
	_ship = Assets.instantiate_model(sim.ship_model)
	_ship_root.add_child(_ship)
	_ship_root.move_child(_ship, 0)


func _fill_bullets(pool: BulletPool, mm: MultiMesh, buf: PackedFloat32Array) -> void:
	var n := pool.count
	var bx := pool.x
	var by := pool.y
	var bvx := pool.vx
	var bvy := pool.vy
	var bkind := pool.kind
	var o := 0
	for i in n:
		buf[o + 3] = bx[i]
		buf[o + 11] = by[i]
		buf[o + 12] = bkind[i]
		buf[o + 14] = bvx[i]
		buf[o + 15] = bvy[i]
		o += STRIDE
	mm.buffer = buf
	mm.visible_instance_count = n


func _update_fx(dt: float) -> void:
	var buf := _fx_buf
	var sbuf := _smoke_buf
	var smoke_n := 0
	var drag := maxf(0.0, 1.0 - dt * 2.5)
	var i := 0
	var o := 0
	while i < _fx_count:
		var l := _fx_life[i] - dt
		if l <= 0.0:
			var last := _fx_count - 1
			_fx_x[i] = _fx_x[last]
			_fx_y[i] = _fx_y[last]
			_fx_vx[i] = _fx_vx[last]
			_fx_vy[i] = _fx_vy[last]
			_fx_life[i] = _fx_life[last]
			_fx_inv_life[i] = _fx_inv_life[last]
			_fx_scale[i] = _fx_scale[last]
			_fx_kind[i] = _fx_kind[last]
			_fx_seed[i] = _fx_seed[last]
			_fx_count = last
			continue
		_fx_life[i] = l
		var vx := _fx_vx[i] * drag
		var vy := _fx_vy[i] * drag
		_fx_vx[i] = vx
		_fx_vy[i] = vy
		var x := _fx_x[i] + vx * dt
		var y := _fx_y[i] + vy * dt
		_fx_x[i] = x
		_fx_y[i] = y
		var s := _fx_scale[i]
		var kind := _fx_kind[i]
		if kind == _k_smoke:
			if smoke_n < SMOKE_MAX:
				var so := smoke_n * STRIDE
				sbuf[so] = s
				sbuf[so + 10] = s
				sbuf[so + 5] = _fx_seed[i]
				sbuf[so + 3] = x
				sbuf[so + 11] = y
				sbuf[so + 12] = kind
				sbuf[so + 13] = l * _fx_inv_life[i]
				sbuf[so + 14] = vx
				sbuf[so + 15] = vy
				smoke_n += 1
			i += 1
			continue
		buf[o] = s
		buf[o + 10] = s
		buf[o + 5] = _fx_seed[i]
		buf[o + 3] = x
		buf[o + 11] = y
		buf[o + 12] = kind
		buf[o + 13] = l * _fx_inv_life[i]
		buf[o + 14] = vx
		buf[o + 15] = vy
		i += 1
		o += STRIDE
	_smoke_mm.buffer = sbuf
	_smoke_mm.visible_instance_count = smoke_n
	var n := _append_beams(buf, o / STRIDE)
	n = _append_extras(buf, n)
	_draw_pickups()
	_fx_mm.buffer = buf
	_fx_mm.visible_instance_count = n


## Pickups are tiles with a symbol (see pickup.gdshader), gently pulsing.
func _draw_pickups() -> void:
	if _pickup_mm == null:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/pickup.gdshader")
		mat.render_priority = 4
		_pickup_buf = _make_buffer(GameSim.MAX_PICKUPS)
		_pickup_mm = _make_multimesh(GameSim.MAX_PICKUPS, mat)
	var buf := _pickup_buf
	var size := 6.4 * (1.0 + 0.08 * sin(sim.time * 7.0))
	for i in sim.pickup_count:
		var o := i * STRIDE
		buf[o + 3] = sim.pickup_x[i]
		buf[o + 11] = sim.pickup_y[i]
		buf[o + 12] = sim.pickup_type[i]
		buf[o + 13] = size
	_pickup_mm.buffer = buf
	_pickup_mm.visible_instance_count = sim.pickup_count


## Shield auras, drawn each frame straight from the simulation state.
func _append_extras(buf: PackedFloat32Array, start: int) -> int:
	var n := start
	# The player's engine flames: two flickering jets, longer the faster the ship climbs.
	var p := sim.player
	if p.alive and show_player and n + 2 <= FX_MAX:
		var px := lerpf(p.ox, p.x, _render_alpha)
		var py := lerpf(p.oy, p.y, _render_alpha)
		var rise := sim.climb * sim.climb * (3.0 - 2.0 * sim.climb)
		var thrust := clampf(1.0 - p.vy / maxf(p.max_speed, 1.0) * 0.6, 0.6, 1.5) * (1.0 + rise * 4.5)
		var grown := _ship_root.scale.x
		# Where the engines are as seen from above: they swing in under the hull as the nose comes up.
		var tail := 3.6 * grown * cos(_ship.rotation.x)
		for side: float in [-0.95 * grown, 0.95 * grown]:
			var o := n * STRIDE
			var flick := 0.9 + 0.2 * sin(sim.time * 90.0 + side * 3.0)
			# Seen from above, a flame pointing straight down away from us is foreshortened to a stub.
			var length := thrust * flick * maxf(cos(_ship.rotation.x), 0.1)
			buf[o] = grown * (1.0 + rise * 1.4)
			buf[o + 10] = length
			buf[o + 3] = px + side
			# The sprite is centred on its position, so it sits half its own length behind the engines:
			# all of the flame trails out behind the ship however long it grows.
			buf[o + 11] = py + tail + 1.7 * length * 0.9
			buf[o + 12] = _k_engine
			# Once the ship stands on its tail the flames are behind the hull and cannot be seen.
			buf[o + 13] = minf(1.0, 0.8 * flick + rise * 0.5) * smoothstep(0.06, 0.45, cos(_ship.rotation.x))
			buf[o + 14] = 0.0
			buf[o + 15] = 1.0
			n += 1
		if rise > 0.0 and n < FX_MAX:
			# The glare of the engines at full power.
			var o := n * STRIDE
			# With the ship vertical its exhaust points away from the camera: what shows is a halo round it.
			var glare := grown * (2.2 + rise * 2.0 + (1.0 - cos(_ship.rotation.x)) * 3.2)
			buf[o] = glare
			buf[o + 10] = glare
			buf[o + 3] = px
			buf[o + 11] = py + tail + 0.6
			buf[o + 12] = _k_flash
			# Kept faint: it is a glow behind the ship, and must not hide the ship itself.
			buf[o + 13] = 0.07 + rise * 0.1
			buf[o + 14] = 0.0
			buf[o + 15] = 0.0
			n += 1
	for e in sim.enemies:
		if not e.alive or n >= FX_MAX:
			continue
		var scale := 0.0
		var fade := 0.0
		if e.type.aura_radius > 0.0:
			# The projector itself: a wide, faint field.
			scale = e.type.aura_radius * 0.75
			fade = 0.16 + 0.04 * sin(sim.time * 4.0)
		elif e.shield_mult < 1.0:
			scale = e.radius * 1.1
			fade = 0.55
		if scale > 0.0:
			var o := n * STRIDE
			buf[o] = scale
			buf[o + 10] = scale
			buf[o + 3] = e.x
			buf[o + 11] = e.y
			buf[o + 12] = _k_aura
			buf[o + 13] = fade
			buf[o + 14] = 0.0
			buf[o + 15] = 0.0
			n += 1
	return n


## Continuous beams are drawn each frame as a row of overlapping glow sprites behind the
## particle effects' entries in the same buffer. Returns the new instance count.
func _append_beams(buf: PackedFloat32Array, start: int) -> int:
	var p := sim.player
	if not p.alive:
		return start
	var n := start
	var px := lerpf(p.ox, p.x, _render_alpha)
	var py := lerpf(p.oy, p.y, _render_alpha)
	for w in p.weapons:
		if w == null or not w.beam_on:
			continue
		var dx := sin(w.beam_angle)
		var dy := -cos(w.beam_angle)
		var ox := px + w.muzzle_x
		var oy := py + w.muzzle_y
		var d := 1.0
		while d < w.beam_len and n < FX_MAX:
			var o := n * STRIDE
			buf[o] = 1.0
			buf[o + 10] = 1.0
			buf[o + 3] = ox + dx * d
			buf[o + 11] = oy + dy * d
			buf[o + 12] = w.beam_kind
			buf[o + 13] = 0.85 + 0.15 * sin(sim.time * 60.0 + d)
			buf[o + 14] = dx
			buf[o + 15] = dy
			n += 1
			d += 3.5
		if n < FX_MAX:
			# Flare where the beam ends.
			var o := n * STRIDE
			buf[o] = 2.2
			buf[o + 10] = 2.2
			buf[o + 3] = ox + dx * w.beam_len
			buf[o + 11] = oy + dy * w.beam_len
			buf[o + 12] = _k_muzzle
			buf[o + 13] = 1.0
			buf[o + 14] = 0.0
			buf[o + 15] = 0.0
			n += 1
	return n
