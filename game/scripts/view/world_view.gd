class_name WorldView
extends Node3D
## Draws the simulation in 3D. Lives inside the playfield SubViewport.
## Gameplay (x, y) maps to world (X, Z); Y is up toward the camera.

const FOV := 30.0          # vertical field of view, degrees
const TILT := 10.0         # camera tilt away from straight down, degrees
const BULLET_HEIGHT := 0.6
const FX_MAX := 1536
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
var _k_pickup: PackedInt32Array
var _pickup_mm: MultiMesh
var _pickup_buf: PackedFloat32Array
var _render_alpha: float = 1.0
var _trail_acc: float = 0.0
var _shake: float = 0.0
var _cam_base: Vector3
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
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = bool(Settings.values["glow"])
	environment.glow_intensity = 0.9
	environment.glow_bloom = 0.03
	environment.glow_hdr_threshold = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	camera.environment = environment

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	sun.light_energy = 1.7
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.shadow_enabled = false
	add_child(sun)


## Builds the backdrop the current level asks for. Safe to call again after a level change.
func rebuild_background() -> void:
	if _bg_root != null:
		_bg_root.queue_free()
	_terrain = null
	_orbit = null
	_build_background()


func _build_background() -> void:
	_bg_root = Node3D.new()
	add_child(_bg_root)
	_bg_type = String(sim.background.get("type", "orbit"))
	if _bg_type == "terrain":
		_terrain = TerrainBackground.new()
		_bg_root.add_child(_terrain)
		var config: Dictionary = sim.background.duplicate()
		config["detail"] = bool(Settings.values["background_detail"])
		config["brightness_scale"] = float(Settings.values["background_brightness"])
		_terrain.setup(config)
		return
	_orbit = OrbitBackground.new()
	_bg_root.add_child(_orbit)
	_orbit.setup(sim.background)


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
	_k_pickup = PackedInt32Array([sim.kind_of("pickup.credits"), sim.kind_of("pickup.repair"),
			sim.kind_of("pickup.shield"), sim.kind_of("pickup.ammo")])

	_add_mat = ShaderMaterial.new()
	_add_mat.shader = load("res://shaders/sprite_add.gdshader")
	_add_mat.render_priority = 2
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = load("res://shaders/sprite_add.gdshader")
	_fx_mat.render_priority = 1
	_solid_mat = ShaderMaterial.new()
	_solid_mat.shader = load("res://shaders/sprite_solid.gdshader")
	_solid_mat.render_priority = 3
	refresh_sprite_table()

	_fx_buf = _make_buffer(FX_MAX)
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
	colors.resize(32)
	shapes.resize(32)
	for k in mini(sim.kind_names.size(), 32):
		var id := sim.kind_names[k]
		var s := Assets.sprite(id)
		var c: Array = s["color"]
		var i: float = s.get("intensity", 2.0)
		colors[k] = Vector4(c[0] * i, c[1] * i, c[2] * i, s.get("alpha", 1.0))
		shapes[k] = Vector4(s["width"], s["length"], s.get("core", 0.3), 0.0)
	for m: ShaderMaterial in [_add_mat, _fx_mat, _solid_mat]:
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


func _explode(ex: float, ey: float, radius: float) -> void:
	_spawn_fx(_k_flash, ex, ey, 0.0, 0.0, 0.16, radius * 2.4)
	var n := int(8 + radius * 3.0)
	for i in n:
		var a := _rng.randf() * TAU
		var sp := _rng.randf_range(15.0, 55.0 + radius * 6.0)
		_spawn_fx(_k_spark, ex, ey, cos(a) * sp, sin(a) * sp + sim.scroll_speed, _rng.randf_range(0.25, 0.6), 1.0)
	_shake = minf(1.0, _shake + radius * 0.035)


func _spawn_fx(kind: int, fx: float, fy: float, fvx: float, fvy: float, life: float, scale: float) -> void:
	if _fx_count >= FX_MAX:
		return
	# Sparks are decoration; the options can thin them out.
	if (kind == _k_spark or kind == _k_hit) and _rng.randf() > float(Settings.values["effects_density"]):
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
			_spawn_fx(_k_trail, px - 0.95, py + 4.2, p.vx * 0.2, 55.0, 0.16, 1.0)
			_spawn_fx(_k_trail, px + 0.95, py + 4.2, p.vx * 0.2, 55.0, 0.16, 1.0)

	_render_enemies(alpha)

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
		buf[o] = s
		buf[o + 10] = s
		buf[o + 3] = x
		buf[o + 11] = y
		buf[o + 12] = _fx_kind[i]
		buf[o + 13] = l * _fx_inv_life[i]
		buf[o + 14] = vx
		buf[o + 15] = vy
		i += 1
		o += STRIDE
	var n := _append_beams(buf, _fx_count)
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
