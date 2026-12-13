class_name PlaceholderModels
extends RefCounted
## Clean placeholder models built from primitives, keyed by the placeholder name in data/assets.json.
## Conventions (see docs/MODDING.md): player faces -Z, enemies face +Z, Y is up, 1 unit = 1 m.
## Real .glb models will replace these through the asset manifest.

static var _cache: Dictionary = {}
static var _mats: Dictionary = {}
static var _hull_shader: Shader
# The surface style and rim light of the model being built (set per model in get_mesh).
static var _style: int = 0          # 0 plated hull, 1 living tissue, 2 forged iron
static var _rim: Color = Color(0.5, 0.7, 1.0)
static var _seam: Color = Color.BLACK
static var _panel: float = 2.2


## Drops every kept mesh and material (the game is closing).
static func release_all() -> void:
	_cache.clear()
	_mats.clear()
	_hull_shader = null


static func get_mesh(id: String) -> Mesh:
	if _cache.has(id):
		return _cache[id]
	var parts: Array = []
	_style = 0
	_rim = Color(0.5, 0.7, 1.0)
	_seam = Color.BLACK
	_panel = 2.2
	if id == "player":
		_rim = Color(0.3, 0.8, 1.0)
		_panel = 1.3
	elif id.begins_with("bloom_"):
		_style = 1
		_rim = Color(0.3, 0.55, 0.12)
	elif id.begins_with("pyre_"):
		_style = 2
		_rim = Color(1.0, 0.4, 0.1)
		_seam = Color(1.6, 0.45, 0.08)
		_panel = 2.6
	# Capital ships get big plates; small plates on a big hull read as brickwork.
	if id in ["bastion", "halberd", "carrier", "tender", "pyre_gatekeeper", "pyre_furnace_king", "pyre_hulk", "pyre_engine"]:
		_panel = 4.6
	match id:
		"player":
			parts = _player()
		"drone":
			parts = _drone()
		"gunship":
			parts = _gunship()
		"dart":
			parts = _dart()
		"sentry":
			parts = _sentry()
		"lancer":
			parts = _lancer()
		"sower":
			parts = _sower()
		"turret":
			parts = _turret(1.0)
		"bastion_turret", "halberd_turret":
			parts = _turret(1.15)
		"halberd_emitter":
			parts = _emitter()
		"tender":
			parts = _tender()
		"carrier":
			parts = _carrier()
		"bastion":
			parts = _bastion()
		"halberd":
			parts = _halberd()
		"pyre_ember":
			parts = _p_ember()
		"pyre_imp":
			parts = _p_imp()
		"pyre_reaver":
			parts = _p_reaver()
		"pyre_turret":
			parts = _p_turret()
		"pyre_hulk":
			parts = _p_hulk()
		"pyre_caller":
			parts = _p_caller()
		"pyre_engine":
			parts = _p_engine()
		"pyre_gate_brazier":
			parts = _p_gate_brazier()
		"pyre_gatekeeper":
			parts = _p_gatekeeper()
		"pyre_king_horn":
			parts = _p_king_horn()
		"pyre_king_fist":
			parts = _p_king_fist()
		"pyre_king_rift":
			parts = _p_king_rift()
		"pyre_furnace_king":
			parts = _p_furnace_king()
		"bloom_skitter":
			parts = _b_skitter()
		"bloom_flit":
			parts = _b_flit()
		"bloom_thrower":
			parts = _b_thrower()
		"bloom_carapace":
			parts = _b_carapace()
		"bloom_pod":
			parts = _b_pod()
		"bloom_wall":
			parts = _b_wall()
		"bloom_node":
			parts = _b_node()
		"bloom_brood_sac":
			parts = _b_sac(3.2)
		"bloom_brood_mother":
			parts = _b_brood_mother()
		"bloom_root_eye":
			parts = _b_eye()
		"bloom_root_tendril":
			parts = _b_tendril()
		"bloom_root_mind":
			parts = _b_root_mind()
		_:
			# The visible "missing model" stand-in.
			parts = [[_box(Vector3(4, 2, 4)), Transform3D.IDENTITY, _mat(Color(1, 0, 1), 0.0, 0.6, Color(1, 0, 1), 1.5)]]
	var mesh := _build(parts)
	_cache[id] = mesh
	return mesh


## The hull surface for a model loaded from a file: `kind` is "player", "plated" (Frontier),
## "tissue" (Bloom) or "forged" (Pyre); `panel` is the size of its plates (0 = the kind's own).
static func surface_material(kind: String, color: Color, metallic: float, roughness: float, panel: float = 0.0) -> Material:
	_style = 0
	_rim = Color(0.5, 0.7, 1.0)
	_seam = Color.BLACK
	_panel = 2.2
	match kind:
		"player":
			_rim = Color(0.3, 0.8, 1.0)
			_panel = 1.3
		"tissue":
			_style = 1
			_rim = Color(0.3, 0.55, 0.12)
		"forged":
			_style = 2
			_rim = Color(1.0, 0.4, 0.1)
			_seam = Color(1.6, 0.45, 0.08)
			_panel = 2.6
	if panel > 0.0:
		_panel = panel
	return _mat(color, metallic, roughness)


static func _mat(color: Color, metallic: float = 0.4, roughness: float = 0.45,
		emission: Color = Color.BLACK, energy: float = 0.0) -> Material:
	var key := "%s|%s|%s|%s|%s|%d|%s" % [color, metallic, roughness, emission, energy, _style, _panel]
	if _mats.has(key):
		return _mats[key]
	if energy <= 0.0:
		# Everything that does not glow gets the detailed hull surface.
		if _hull_shader == null:
			_hull_shader = load("res://shaders/hull.gdshader")
		var h := ShaderMaterial.new()
		h.shader = _hull_shader
		h.set_shader_parameter("albedo", color)
		h.set_shader_parameter("metallic", metallic)
		h.set_shader_parameter("roughness", roughness)
		h.set_shader_parameter("style", _style)
		h.set_shader_parameter("rim_color", _rim)
		h.set_shader_parameter("seam_color", _seam)
		h.set_shader_parameter("panel_size", _panel)
		_mats[key] = h
		return h
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


static func _xf(pos: Vector3, scale: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(scale), pos)


static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _sphere() -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 24
	m.rings = 12
	return m


static func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 16
	return m


## Merges [mesh, transform, material] parts into one ArrayMesh with a surface per material.
static func _build(parts: Array) -> ArrayMesh:
	var tools: Dictionary = {}
	var order: Array = []
	for p: Array in parts:
		var mat: Material = p[2]
		if not tools.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[mat] = st
			order.append(mat)
		(tools[mat] as SurfaceTool).append_from(p[0], 0, p[1])
	var mesh := ArrayMesh.new()
	for mat: Material in order:
		(tools[mat] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh


static func _player() -> Array:
	var hull := _mat(Color(0.78, 0.82, 0.9), 0.5, 0.35)
	var dark := _mat(Color(0.16, 0.2, 0.3), 0.6, 0.4)
	var accent := _mat(Color(0.1, 0.5, 0.9), 0.3, 0.4, Color(0.2, 0.7, 1.0), 2.5)
	var glass := _mat(Color(0.05, 0.2, 0.3), 0.8, 0.1, Color(0.2, 0.9, 1.0), 1.2)
	var engine := _mat(Color(1, 0.6, 0.2), 0.0, 0.5, Color(1.0, 0.55, 0.15), 6.0)
	var back := PI * 0.5   # rotate a Y-up cylinder to lie along Z
	return [
		[_sphere(), _xf(Vector3(0, 0, -0.3), Vector3(1.05, 0.7, 3.5)), hull],
		[_box(Vector3(3.6, 0.22, 1.5)), _xf(Vector3(-2.2, 0, 1.0), Vector3.ONE, Vector3(0, 0.38, 0)), hull],
		[_box(Vector3(3.6, 0.22, 1.5)), _xf(Vector3(2.2, 0, 1.0), Vector3.ONE, Vector3(0, -0.38, 0)), hull],
		[_box(Vector3(0.3, 0.3, 1.9)), _xf(Vector3(-3.85, 0, 1.75)), accent],
		[_box(Vector3(0.3, 0.3, 1.9)), _xf(Vector3(3.85, 0, 1.75)), accent],
		[_sphere(), _xf(Vector3(0, 0.45, -1.3), Vector3(0.5, 0.4, 1.0)), glass],
		[_cyl(0.5, 0.42, 2.2), _xf(Vector3(-0.95, 0, 2.5), Vector3.ONE, Vector3(back, 0, 0)), dark],
		[_cyl(0.5, 0.42, 2.2), _xf(Vector3(0.95, 0, 2.5), Vector3.ONE, Vector3(back, 0, 0)), dark],
		[_sphere(), _xf(Vector3(-0.95, 0, 3.6), Vector3(0.36, 0.36, 0.3)), engine],
		[_sphere(), _xf(Vector3(0.95, 0, 3.6), Vector3(0.36, 0.36, 0.3)), engine],
		[_box(Vector3(0.16, 0.9, 1.5)), _xf(Vector3(0, 0.6, 2.1)), dark],
		[_cyl(0.12, 0.12, 1.6), _xf(Vector3(-1.6, 0, -2.2), Vector3.ONE, Vector3(back, 0, 0)), dark],
		[_cyl(0.12, 0.12, 1.6), _xf(Vector3(1.6, 0, -2.2), Vector3.ONE, Vector3(back, 0, 0)), dark],
	]


static func _drone() -> Array:
	var body := _mat(Color(0.3, 0.3, 0.34), 0.6, 0.4)
	var plate := _mat(Color(0.55, 0.12, 0.1), 0.4, 0.5)
	var eye := _mat(Color(1, 0.2, 0.1), 0.0, 0.4, Color(1.0, 0.15, 0.05), 5.0)
	return [
		[_sphere(), _xf(Vector3.ZERO, Vector3(1.7, 0.9, 1.9)), body],
		[_sphere(), _xf(Vector3(0, 0.55, 1.0), Vector3(0.55, 0.4, 0.55)), eye],
		[_box(Vector3(1.3, 0.25, 4.2)), _xf(Vector3(-2.5, 0, -0.2), Vector3.ONE, Vector3(0, -0.25, 0)), plate],
		[_box(Vector3(1.3, 0.25, 4.2)), _xf(Vector3(2.5, 0, -0.2), Vector3.ONE, Vector3(0, 0.25, 0)), plate],
		[_box(Vector3(3.4, 0.3, 0.5)), _xf(Vector3(0, 0, -0.3)), body],
	]


static func _gunship() -> Array:
	var steel := _mat(Color(0.26, 0.28, 0.33), 0.65, 0.4)
	var plate := _mat(Color(0.5, 0.13, 0.1), 0.4, 0.5)
	var glow := _mat(Color(1, 0.25, 0.1), 0.0, 0.4, Color(1.0, 0.2, 0.05), 5.0)
	var engine := _mat(Color(1, 0.5, 0.2), 0.0, 0.5, Color(1.0, 0.45, 0.1), 5.0)
	var back := PI * 0.5
	return [
		[_box(Vector3(5.0, 1.5, 8.0)), _xf(Vector3.ZERO), steel],
		[_box(Vector3(3.4, 0.6, 5.0)), _xf(Vector3(0, 0.95, 0.4)), plate],
		[_box(Vector3(1.8, 1.0, 2.2)), _xf(Vector3(0, 1.5, -1.6)), steel],
		[_cyl(0.95, 0.95, 6.5), _xf(Vector3(-3.6, 0, 0.6), Vector3.ONE, Vector3(back, 0, 0)), steel],
		[_cyl(0.95, 0.95, 6.5), _xf(Vector3(3.6, 0, 0.6), Vector3.ONE, Vector3(back, 0, 0)), steel],
		[_sphere(), _xf(Vector3(-3.6, 0, 3.9), Vector3(0.7, 0.7, 0.5)), glow],
		[_sphere(), _xf(Vector3(3.6, 0, 3.9), Vector3(0.7, 0.7, 0.5)), glow],
		[_sphere(), _xf(Vector3(0, 0.3, 4.0), Vector3(0.9, 0.5, 0.4)), glow],
		[_box(Vector3(3.6, 0.8, 0.4)), _xf(Vector3(0, 0, -4.1)), engine],
	]


static func _dart() -> Array:
	var body := _mat(Color(0.32, 0.3, 0.3), 0.6, 0.4)
	var plate := _mat(Color(0.6, 0.2, 0.08), 0.4, 0.5)
	var eye := _mat(Color(1, 0.5, 0.1), 0.0, 0.4, Color(1.0, 0.45, 0.05), 5.0)
	return [
		[_cyl(0.0, 0.9, 4.6), _xf(Vector3(0, 0, 0.4), Vector3.ONE, Vector3(PI * 0.5, 0, 0)), body],
		[_box(Vector3(4.4, 0.2, 1.3)), _xf(Vector3(0, 0, -1.2)), plate],
		[_sphere(), _xf(Vector3(0, 0.35, 0.6), Vector3(0.4, 0.3, 0.6)), eye],
	]


static func _sentry() -> Array:
	var steel := _mat(Color(0.25, 0.27, 0.32), 0.65, 0.4)
	var plate := _mat(Color(0.5, 0.13, 0.1), 0.4, 0.5)
	var glow := _mat(Color(1, 0.2, 0.5), 0.0, 0.4, Color(1.0, 0.1, 0.5), 5.0)
	var parts: Array = [
		[_cyl(4.6, 5.2, 1.4), _xf(Vector3.ZERO), steel],
		[_cyl(2.6, 3.2, 1.2), _xf(Vector3(0, 1.1, 0)), plate],
		[_sphere(), _xf(Vector3(0, 1.8, 0), Vector3(1.3, 0.8, 1.3)), glow],
	]
	for i in 6:
		var a := TAU * i / 6.0
		parts.append([_box(Vector3(1.0, 0.8, 2.2)), _xf(Vector3(sin(a) * 5.2, 0, cos(a) * 5.2), Vector3.ONE, Vector3(0, a, 0)), steel])
		parts.append([_sphere(), _xf(Vector3(sin(a) * 6.3, 0, cos(a) * 6.3), Vector3(0.4, 0.4, 0.4)), glow])
	return parts


# Shared Frontier faction materials.
static func _f_steel() -> Material:
	return _mat(Color(0.26, 0.28, 0.33), 0.65, 0.4)


static func _f_dark() -> Material:
	return _mat(Color(0.14, 0.15, 0.19), 0.6, 0.5)


static func _f_plate() -> Material:
	return _mat(Color(0.5, 0.13, 0.1), 0.4, 0.5)


static func _f_glow(color: Color = Color(1.0, 0.2, 0.05)) -> Material:
	return _mat(color, 0.0, 0.4, color, 5.0)


static func _lancer() -> Array:
	var back := PI * 0.5
	return [
		[_cyl(0.0, 0.8, 5.0), _xf(Vector3(0, 0, 0.6), Vector3.ONE, Vector3(back, 0, 0)), _f_steel()],
		[_box(Vector3(2.6, 0.2, 2.2)), _xf(Vector3(-1.7, 0, -1.0), Vector3.ONE, Vector3(0, -0.5, 0)), _f_plate()],
		[_box(Vector3(2.6, 0.2, 2.2)), _xf(Vector3(1.7, 0, -1.0), Vector3.ONE, Vector3(0, 0.5, 0)), _f_plate()],
		[_sphere(), _xf(Vector3(0, 0.4, 0.4), Vector3(0.4, 0.3, 0.8)), _f_glow()],
		[_box(Vector3(0.9, 0.5, 0.4)), _xf(Vector3(0, 0, -2.2)), _f_glow(Color(1.0, 0.5, 0.15))],
	]


static func _sower() -> Array:
	var parts: Array = [
		[_box(Vector3(4.6, 1.2, 6.0)), _xf(Vector3.ZERO), _f_steel()],
		[_box(Vector3(6.4, 0.5, 2.0)), _xf(Vector3(0, 0, -1.4)), _f_plate()],
		[_box(Vector3(2.0, 0.9, 1.6)), _xf(Vector3(0, 0.9, 1.2)), _f_dark()],
	]
	for i in 3:
		parts.append([_sphere(), _xf(Vector3(-1.5 + i * 1.5, -0.2, -3.0), Vector3(0.55, 0.55, 0.55)), _f_glow(Color(1.0, 0.7, 0.1))])
	return parts


static func _turret(k: float) -> Array:
	var back := PI * 0.5
	return [
		[_cyl(2.6 * k, 3.0 * k, 1.0), _xf(Vector3.ZERO), _f_dark()],
		[_cyl(1.7 * k, 2.0 * k, 1.2), _xf(Vector3(0, 0.9, 0)), _f_plate()],
		[_cyl(0.3 * k, 0.3 * k, 3.6 * k), _xf(Vector3(-0.6 * k, 1.1, 1.8 * k), Vector3.ONE, Vector3(back, 0, 0)), _f_steel()],
		[_cyl(0.3 * k, 0.3 * k, 3.6 * k), _xf(Vector3(0.6 * k, 1.1, 1.8 * k), Vector3.ONE, Vector3(back, 0, 0)), _f_steel()],
		[_sphere(), _xf(Vector3(0, 1.6, -0.4), Vector3(0.5, 0.35, 0.5)), _f_glow()],
	]


static func _emitter() -> Array:
	var parts: Array = [
		[_cyl(2.8, 3.2, 1.0), _xf(Vector3.ZERO), _f_dark()],
		[_sphere(), _xf(Vector3(0, 1.0, 0), Vector3(1.9, 1.2, 1.9)), _f_steel()],
		[_sphere(), _xf(Vector3(0, 1.6, 0.6), Vector3(1.0, 0.7, 1.0)), _f_glow(Color(1.0, 0.1, 0.6))],
	]
	for i in 4:
		var a := TAU * i / 4.0 + 0.78
		parts.append([_box(Vector3(0.5, 1.4, 0.5)), _xf(Vector3(sin(a) * 2.6, 0.8, cos(a) * 2.6)), _f_plate()])
	return parts


static func _tender() -> Array:
	var shield := _f_glow(Color(0.3, 0.75, 1.0))
	var parts: Array = [
		[_cyl(2.4, 2.9, 1.3), _xf(Vector3.ZERO), _f_steel()],
		[_sphere(), _xf(Vector3(0, 0.9, 0), Vector3(1.5, 1.1, 1.5)), shield],
		[_box(Vector3(7.6, 0.25, 0.7)), _xf(Vector3.ZERO), _f_plate()],
		[_box(Vector3(0.7, 0.25, 7.6)), _xf(Vector3.ZERO), _f_plate()],
	]
	for i in 4:
		var a := TAU * i / 4.0
		parts.append([_sphere(), _xf(Vector3(sin(a) * 3.8, 0.2, cos(a) * 3.8), Vector3(0.5, 0.5, 0.5)), shield])
	return parts


static func _carrier() -> Array:
	var back := PI * 0.5
	return [
		[_box(Vector3(9.0, 1.8, 12.0)), _xf(Vector3.ZERO), _f_steel()],
		[_box(Vector3(11.5, 0.6, 5.0)), _xf(Vector3(0, 0.2, -2.0)), _f_plate()],
		[_box(Vector3(3.0, 1.4, 3.0)), _xf(Vector3(2.4, 1.5, -2.6)), _f_dark()],
		# Launch bays facing forward (down the screen).
		[_box(Vector3(2.4, 0.9, 0.5)), _xf(Vector3(-2.4, 0, 6.0)), _f_glow(Color(1.0, 0.45, 0.1))],
		[_box(Vector3(2.4, 0.9, 0.5)), _xf(Vector3(2.4, 0, 6.0)), _f_glow(Color(1.0, 0.45, 0.1))],
		[_cyl(1.1, 1.1, 5.0), _xf(Vector3(-5.6, 0, -1.0), Vector3.ONE, Vector3(back, 0, 0)), _f_dark()],
		[_cyl(1.1, 1.1, 5.0), _xf(Vector3(5.6, 0, -1.0), Vector3.ONE, Vector3(back, 0, 0)), _f_dark()],
		[_box(Vector3(6.0, 1.0, 0.5)), _xf(Vector3(0, 0, -6.2)), _f_glow(Color(1.0, 0.5, 0.15))],
	]


static func _bastion() -> Array:
	var parts: Array = [
		[_cyl(8.5, 9.5, 2.0), _xf(Vector3.ZERO), _f_steel()],
		[_cyl(5.0, 6.0, 1.6), _xf(Vector3(0, 1.6, 0)), _f_plate()],
		[_sphere(), _xf(Vector3(0, 2.6, 0), Vector3(2.6, 1.6, 2.6)), _f_glow()],
		# Arms out to the four turret mounts.
		[_box(Vector3(26.0, 1.0, 2.6)), _xf(Vector3(0, -0.2, -5.0)), _f_dark()],
		[_box(Vector3(26.0, 1.0, 2.6)), _xf(Vector3(0, -0.2, 6.0)), _f_dark()],
		[_box(Vector3(2.6, 1.0, 13.0)), _xf(Vector3(-11.0, -0.2, 0.5)), _f_dark()],
		[_box(Vector3(2.6, 1.0, 13.0)), _xf(Vector3(11.0, -0.2, 0.5)), _f_dark()],
	]
	for i in 8:
		var a := TAU * i / 8.0
		parts.append([_sphere(), _xf(Vector3(sin(a) * 7.6, 1.0, cos(a) * 7.6), Vector3(0.45, 0.45, 0.45)), _f_glow(Color(1.0, 0.5, 0.1))])
	return parts


static func _halberd() -> Array:
	var back := PI * 0.5
	var parts: Array = [
		# Long central hull with a wedge bow pointing down the screen.
		[_box(Vector3(14.0, 3.0, 26.0)), _xf(Vector3(0, 0, -2.0)), _f_steel()],
		[_cyl(0.0, 7.0, 10.0), _xf(Vector3(0, 0, 14.0), Vector3(1.0, 1.0, 0.22), Vector3(back, 0, 0)), _f_steel()],
		[_box(Vector3(8.0, 1.6, 16.0)), _xf(Vector3(0, 2.2, -3.0)), _f_plate()],
		[_box(Vector3(4.0, 2.4, 5.0)), _xf(Vector3(0, 3.6, -8.0)), _f_dark()],
		[_sphere(), _xf(Vector3(0, 3.2, 2.0), Vector3(2.4, 1.4, 2.4)), _f_glow()],
		# Wings carrying the gun batteries.
		[_box(Vector3(52.0, 1.4, 7.0)), _xf(Vector3(0, -0.2, 2.0)), _f_dark()],
		[_box(Vector3(34.0, 1.4, 6.0)), _xf(Vector3(0, -0.2, -8.0)), _f_dark()],
		[_box(Vector3(36.0, 1.2, 5.0)), _xf(Vector3(0, -0.2, 9.0)), _f_dark()],
		[_box(Vector3(3.0, 2.0, 12.0)), _xf(Vector3(-25.0, 0.2, 2.0)), _f_plate()],
		[_box(Vector3(3.0, 2.0, 12.0)), _xf(Vector3(25.0, 0.2, 2.0)), _f_plate()],
		# Engines at the stern (top of the screen).
		[_box(Vector3(10.0, 2.0, 0.8)), _xf(Vector3(0, 0, -15.2)), _f_glow(Color(1.0, 0.5, 0.15))],
		[_cyl(1.6, 1.6, 6.0), _xf(Vector3(-5.0, 0, -13.0), Vector3.ONE, Vector3(back, 0, 0)), _f_dark()],
		[_cyl(1.6, 1.6, 6.0), _xf(Vector3(5.0, 0, -13.0), Vector3.ONE, Vector3(back, 0, 0)), _f_dark()],
	]
	for i in 6:
		parts.append([_box(Vector3(0.8, 0.4, 0.8)), _xf(Vector3(-5.0 + i * 2.0, 1.6, 7.0)), _f_glow(Color(1.0, 0.75, 0.3))])
	return parts


# ---------------------------------------------------------------- Bloom: organic shapes
static func _b_flesh() -> Material:
	return _mat(Color(0.42, 0.16, 0.36), 0.0, 0.55)


static func _b_dark() -> Material:
	return _mat(Color(0.16, 0.08, 0.18), 0.1, 0.6)


static func _b_shell() -> Material:
	return _mat(Color(0.2, 0.3, 0.16), 0.35, 0.35)


static func _b_glow(color: Color = Color(0.55, 1.0, 0.15)) -> Material:
	return _mat(color, 0.0, 0.4, color, 4.5)


static func _b_skitter() -> Array:
	return [
		[_sphere(), _xf(Vector3(0, 0, 0.2), Vector3(0.9, 0.6, 1.5)), _b_flesh()],
		[_sphere(), _xf(Vector3(0, 0.2, 1.3), Vector3(0.45, 0.35, 0.5)), _b_glow()],
		[_box(Vector3(3.2, 0.15, 0.5)), _xf(Vector3(0, 0, -0.2), Vector3.ONE, Vector3(0, 0.4, 0)), _b_dark()],
		[_box(Vector3(3.2, 0.15, 0.5)), _xf(Vector3(0, 0, -0.2), Vector3.ONE, Vector3(0, -0.4, 0)), _b_dark()],
	]


static func _b_flit() -> Array:
	return [
		[_sphere(), _xf(Vector3.ZERO, Vector3(1.1, 0.8, 2.0)), _b_flesh()],
		[_sphere(), _xf(Vector3(0, 0.3, 1.7), Vector3(0.6, 0.45, 0.6)), _b_glow()],
		[_sphere(), _xf(Vector3(-2.0, 0, -0.4), Vector3(1.9, 0.12, 1.1)), _b_dark()],
		[_sphere(), _xf(Vector3(2.0, 0, -0.4), Vector3(1.9, 0.12, 1.1)), _b_dark()],
		[_cyl(0.0, 0.35, 1.8), _xf(Vector3(0, 0, -2.4), Vector3.ONE, Vector3(-PI * 0.5, 0, 0)), _b_dark()],
	]


static func _b_thrower() -> Array:
	var parts: Array = [
		[_sphere(), _xf(Vector3(0, 0, -0.5), Vector3(3.2, 1.6, 3.6)), _b_flesh()],
		[_sphere(), _xf(Vector3(0, 0.8, -1.2), Vector3(2.0, 1.4, 2.2)), _b_glow(Color(0.45, 0.95, 0.1))],
		[_cyl(0.7, 1.1, 3.0), _xf(Vector3(0, 0, 3.4), Vector3.ONE, Vector3(PI * 0.5, 0, 0)), _b_dark()],
	]
	for i in 4:
		var x := -3.0 + i * 2.0
		parts.append([_cyl(0.0, 0.3, 2.2), _xf(Vector3(x, 0, 2.6), Vector3.ONE, Vector3(PI * 0.5, 0, 0)), _b_dark()])
	return parts


static func _b_carapace() -> Array:
	var parts: Array = [
		[_sphere(), _xf(Vector3(0, 0, 0), Vector3(4.6, 2.0, 7.4)), _b_shell()],
		[_sphere(), _xf(Vector3(0, 0.9, -1.0), Vector3(3.6, 1.6, 5.0)), _mat(Color(0.14, 0.22, 0.12), 0.5, 0.25)],
		[_sphere(), _xf(Vector3(0, 0.2, 6.6), Vector3(2.0, 1.1, 1.6)), _b_flesh()],
		[_sphere(), _xf(Vector3(-0.9, 0.7, 7.4), Vector3(0.4, 0.4, 0.4)), _b_glow()],
		[_sphere(), _xf(Vector3(0.9, 0.7, 7.4), Vector3(0.4, 0.4, 0.4)), _b_glow()],
		[_box(Vector3(0.25, 0.6, 14.0)), _xf(Vector3(0, 1.9, -0.6)), _b_dark()],
	]
	for i in 3:
		var z := -4.0 + i * 4.0
		parts.append([_box(Vector3(12.0, 0.3, 0.6)), _xf(Vector3(0, -0.4, z)), _b_dark()])
	return parts


static func _b_pod() -> Array:
	var parts: Array = [
		[_sphere(), _xf(Vector3.ZERO, Vector3(3.8, 2.6, 3.8)), _mat(Color(0.5, 0.42, 0.2), 0.0, 0.3, Color(0.6, 0.7, 0.1), 0.6)],
	]
	for i in 6:
		var a := TAU * i / 6.0
		parts.append([_sphere(), _xf(Vector3(sin(a) * 2.2, 1.6, cos(a) * 2.2), Vector3(0.9, 0.7, 0.9)), _b_glow(Color(0.8, 1.0, 0.2))])
	return parts


static func _b_wall() -> Array:
	var parts: Array = []
	for i in 5:
		var x := -14.0 + i * 7.0
		parts.append([_sphere(), _xf(Vector3(x, 0, 0), Vector3(4.6, 2.4, 4.4)), _b_flesh()])
		parts.append([_sphere(), _xf(Vector3(x, 1.7, 0.4), Vector3(1.4, 0.9, 1.4)), _b_glow(Color(1.0, 0.3, 0.5))])
	parts.append([_box(Vector3(34.0, 1.0, 2.0)), _xf(Vector3(0, -0.6, -1.0)), _b_dark()])
	return parts


static func _b_node() -> Array:
	var glow := _b_glow(Color(1.0, 0.85, 0.2))
	var parts: Array = [
		[_sphere(), _xf(Vector3.ZERO, Vector3(2.4, 1.8, 2.4)), _b_dark()],
		[_sphere(), _xf(Vector3(0, 1.2, 0), Vector3(1.5, 1.2, 1.5)), glow],
	]
	for i in 6:
		var a := TAU * i / 6.0
		parts.append([_cyl(0.0, 0.35, 3.4), _xf(Vector3(sin(a) * 3.2, 0.2, cos(a) * 3.2), Vector3.ONE, Vector3(PI * 0.5, a, 0)), _b_flesh()])
	return parts


static func _b_sac(r: float) -> Array:
	return [
		[_sphere(), _xf(Vector3.ZERO, Vector3(r, r * 0.8, r)), _mat(Color(0.55, 0.3, 0.2), 0.0, 0.3, Color(0.9, 0.5, 0.1), 1.2)],
		[_sphere(), _xf(Vector3(0, r * 0.6, 0), Vector3(r * 0.5, r * 0.4, r * 0.5)), _b_glow(Color(1.0, 0.7, 0.15))],
	]


static func _b_eye() -> Array:
	return [
		[_sphere(), _xf(Vector3.ZERO, Vector3(3.2, 2.2, 3.2)), _mat(Color(0.85, 0.8, 0.7), 0.0, 0.25)],
		[_sphere(), _xf(Vector3(0, 1.5, 0.6), Vector3(1.7, 1.0, 1.7)), _b_glow(Color(1.0, 0.25, 0.1))],
		[_sphere(), _xf(Vector3(0, 2.1, 0.8), Vector3(0.7, 0.5, 0.7)), _b_dark()],
	]


static func _b_tendril() -> Array:
	var parts: Array = [[_sphere(), _xf(Vector3.ZERO, Vector3(3.0, 1.8, 3.0)), _b_flesh()]]
	for i in 4:
		parts.append([_sphere(), _xf(Vector3(0, 0.6 + i * 0.5, 1.6 + i * 1.5), Vector3(1.5 - i * 0.28, 1.0 - i * 0.18, 1.5 - i * 0.28)), _b_dark()])
	parts.append([_sphere(), _xf(Vector3(0, 2.6, 7.4), Vector3(0.6, 0.6, 0.6)), _b_glow()])
	return parts


static func _b_brood_mother() -> Array:
	var parts: Array = [
		[_sphere(), _xf(Vector3(0, 0, 0), Vector3(9.0, 3.4, 9.0)), _b_flesh()],
		[_sphere(), _xf(Vector3(0, 0.6, -8.0), Vector3(6.0, 2.6, 6.0)), _b_dark()],
		[_sphere(), _xf(Vector3(0, 0.4, 9.0), Vector3(4.6, 2.2, 4.4)), _b_shell()],
		[_sphere(), _xf(Vector3(-1.6, 1.6, 12.0), Vector3(0.9, 0.7, 0.9)), _b_glow()],
		[_sphere(), _xf(Vector3(1.6, 1.6, 12.0), Vector3(0.9, 0.7, 0.9)), _b_glow()],
		# Wings / membranes out to the sac mounts.
		[_sphere(), _xf(Vector3(-11.0, -0.2, -2.0), Vector3(8.0, 0.5, 5.0)), _b_dark()],
		[_sphere(), _xf(Vector3(11.0, -0.2, -2.0), Vector3(8.0, 0.5, 5.0)), _b_dark()],
		[_sphere(), _xf(Vector3(-7.0, -0.2, 7.0), Vector3(5.0, 0.5, 4.0)), _b_dark()],
		[_sphere(), _xf(Vector3(7.0, -0.2, 7.0), Vector3(5.0, 0.5, 4.0)), _b_dark()],
	]
	for i in 7:
		parts.append([_sphere(), _xf(Vector3(0, 3.0, -6.0 + i * 2.0), Vector3(1.0, 0.7, 0.8)), _b_glow(Color(1.0, 0.5, 0.15))])
	return parts


static func _b_root_mind() -> Array:
	var parts: Array = [
		[_sphere(), _xf(Vector3(0, 0, 0), Vector3(11.0, 4.5, 11.0)), _b_flesh()],
		[_sphere(), _xf(Vector3(0, 3.0, 0), Vector3(6.5, 3.0, 6.5)), _mat(Color(0.7, 0.35, 0.45), 0.0, 0.25, Color(1.0, 0.3, 0.5), 1.5)],
		[_sphere(), _xf(Vector3(0, 0.4, -9.0), Vector3(7.0, 3.0, 7.0)), _b_dark()],
		[_sphere(), _xf(Vector3(0, 0.2, 10.0), Vector3(6.0, 2.4, 6.0)), _b_dark()],
		# Root arms out to the tendril mounts.
		[_sphere(), _xf(Vector3(-15.5, -0.2, 0), Vector3(8.5, 1.4, 4.6)), _b_shell()],
		[_sphere(), _xf(Vector3(15.5, -0.2, 0), Vector3(8.5, 1.4, 4.6)), _b_shell()],
		[_sphere(), _xf(Vector3(-11.0, -0.2, -7.0), Vector3(7.0, 1.2, 4.0), Vector3(0, -0.6, 0)), _b_shell()],
		[_sphere(), _xf(Vector3(11.0, -0.2, -7.0), Vector3(7.0, 1.2, 4.0), Vector3(0, 0.6, 0)), _b_shell()],
	]
	for i in 10:
		var a := TAU * i / 10.0
		parts.append([_sphere(), _xf(Vector3(sin(a) * 8.6, 2.4, cos(a) * 8.6), Vector3(0.9, 0.7, 0.9)), _b_glow(Color(0.6, 1.0, 0.15))])
	return parts


# ---------------------------------------------------------------- Pyre: black iron, horns and fire
static func _p_iron() -> Material:
	return _mat(Color(0.1, 0.09, 0.1), 0.75, 0.4)


static func _p_rust() -> Material:
	return _mat(Color(0.3, 0.1, 0.07), 0.5, 0.55)


static func _p_flesh() -> Material:
	return _mat(Color(0.45, 0.12, 0.1), 0.0, 0.6)


static func _p_fire(color: Color = Color(1.0, 0.4, 0.05)) -> Material:
	return _mat(color, 0.0, 0.4, color, 5.5)


## A horn: a cone leaning outwards.
static func _p_horn(x: float, z: float, length: float, lean: float) -> Array:
	return [_cyl(0.0, length * 0.2, length), _xf(Vector3(x, 0.6, z), Vector3.ONE, Vector3(-PI * 0.5, 0, lean)), _mat(Color(0.75, 0.7, 0.6), 0.1, 0.5)]


static func _p_ember() -> Array:
	return [
		[_sphere(), _xf(Vector3.ZERO, Vector3(1.4, 1.0, 1.9)), _p_fire()],
		[_sphere(), _xf(Vector3(0, 0, -1.6), Vector3(0.8, 0.6, 1.4)), _p_fire(Color(1.0, 0.7, 0.2))],
		[_sphere(), _xf(Vector3(0, 0.2, 0.8), Vector3(0.7, 0.5, 0.7)), _p_iron()],
	]


static func _p_imp() -> Array:
	return [
		[_sphere(), _xf(Vector3.ZERO, Vector3(1.3, 0.9, 1.9)), _p_flesh()],
		[_box(Vector3(1.6, 0.9, 1.6)), _xf(Vector3(0, 0.5, -1.2)), _p_iron()],
		[_sphere(), _xf(Vector3(-0.5, 0, -2.3), Vector3(0.4, 0.4, 0.5)), _p_fire()],
		[_sphere(), _xf(Vector3(0.5, 0, -2.3), Vector3(0.4, 0.4, 0.5)), _p_fire()],
		_p_horn(-0.7, 1.6, 1.4, 0.5), _p_horn(0.7, 1.6, 1.4, -0.5),
		[_box(Vector3(4.2, 0.15, 0.9)), _xf(Vector3(0, 0, 0.1)), _p_rust()],
	]


static func _p_reaver() -> Array:
	var back := PI * 0.5
	return [
		[_box(Vector3(5.0, 1.6, 8.0)), _xf(Vector3.ZERO), _p_iron()],
		[_box(Vector3(3.2, 0.7, 5.0)), _xf(Vector3(0, 1.0, 0.2)), _p_rust()],
		[_cyl(1.0, 1.0, 6.0), _xf(Vector3(-4.0, 0, 0.5), Vector3.ONE, Vector3(back, 0, 0)), _p_iron()],
		[_cyl(1.0, 1.0, 6.0), _xf(Vector3(4.0, 0, 0.5), Vector3.ONE, Vector3(back, 0, 0)), _p_iron()],
		[_sphere(), _xf(Vector3(0, 1.3, 2.4), Vector3(1.0, 0.6, 0.8)), _p_fire()],
		_p_horn(-2.2, 4.6, 3.6, 0.45), _p_horn(2.2, 4.6, 3.6, -0.45),
		[_box(Vector3(3.6, 0.8, 0.4)), _xf(Vector3(0, 0, -4.1)), _p_fire(Color(1.0, 0.55, 0.15))],
	]


static func _p_turret() -> Array:
	var back := PI * 0.5
	return [
		[_cyl(2.8, 3.3, 1.2), _xf(Vector3.ZERO), _p_iron()],
		[_cyl(1.8, 2.2, 1.3), _xf(Vector3(0, 1.0, 0)), _p_rust()],
		[_cyl(0.7, 0.9, 3.4), _xf(Vector3(0, 1.3, 1.9), Vector3.ONE, Vector3(back, 0, 0)), _p_iron()],
		[_sphere(), _xf(Vector3(0, 1.3, 3.7), Vector3(0.7, 0.7, 0.5)), _p_fire()],
		_p_horn(-2.2, -0.6, 2.2, 0.7), _p_horn(2.2, -0.6, 2.2, -0.7),
	]


static func _p_hulk() -> Array:
	return [
		[_box(Vector3(9.0, 3.0, 12.0)), _xf(Vector3.ZERO), _p_iron()],
		[_box(Vector3(6.0, 1.4, 8.0)), _xf(Vector3(0, 2.0, -0.6)), _p_rust()],
		[_box(Vector3(3.0, 2.0, 3.0)), _xf(Vector3(-5.6, 0.2, 0)), _p_iron()],
		[_box(Vector3(3.0, 2.0, 3.0)), _xf(Vector3(5.6, 0.2, 0)), _p_iron()],
		[_sphere(), _xf(Vector3(0, 2.6, 2.6), Vector3(1.6, 0.9, 1.2)), _p_fire()],
		[_box(Vector3(1.0, 0.6, 0.6)), _xf(Vector3(-2.4, 1.0, 6.1)), _p_fire(Color(1.0, 0.6, 0.15))],
		[_box(Vector3(1.0, 0.6, 0.6)), _xf(Vector3(2.4, 1.0, 6.1)), _p_fire(Color(1.0, 0.6, 0.15))],
		_p_horn(-3.4, 5.8, 3.0, 0.5), _p_horn(3.4, 5.8, 3.0, -0.5),
	]


static func _p_caller() -> Array:
	var rift := _p_fire(Color(0.85, 0.25, 1.0))
	var parts: Array = [
		[_sphere(), _xf(Vector3.ZERO, Vector3(2.2, 1.6, 2.2)), _p_flesh()],
		[_cyl(3.6, 3.6, 0.3), _xf(Vector3(0, 0.2, 0)), _p_iron()],
		[_cyl(2.6, 2.6, 0.5), _xf(Vector3(0, 0.3, 0)), rift],
	]
	for i in 5:
		var a := TAU * i / 5.0
		parts.append(_p_horn(sin(a) * 3.4, cos(a) * 3.4, 2.4, 0.0))
	return parts


static func _p_engine() -> Array:
	var parts: Array = []
	for side: float in [-9.0, 9.0]:
		parts.append([_cyl(4.4, 4.8, 2.0), _xf(Vector3(side, 0, 0)), _p_iron()])
		parts.append([_cyl(2.6, 3.0, 1.4), _xf(Vector3(side, 1.5, 0)), _p_rust()])
		parts.append([_sphere(), _xf(Vector3(side, 2.4, 0), Vector3(1.5, 0.9, 1.5)), _p_fire()])
	for i in 7:
		parts.append([_box(Vector3(1.4, 0.7, 1.0)), _xf(Vector3(-6.0 + i * 2.0, 0.2, 0), Vector3.ONE, Vector3(0, 0.6 if i % 2 == 0 else -0.6, 0)), _p_rust()])
	return parts


static func _p_gate_brazier() -> Array:
	return [
		[_cyl(3.0, 2.2, 1.8), _xf(Vector3.ZERO), _p_iron()],
		[_sphere(), _xf(Vector3(0, 1.4, 0), Vector3(2.4, 1.6, 2.4)), _p_fire()],
		[_sphere(), _xf(Vector3(0, 2.4, 0), Vector3(1.2, 1.0, 1.2)), _p_fire(Color(1.0, 0.8, 0.3))],
	]


static func _p_gatekeeper() -> Array:
	var parts: Array = [
		# A wall with two towers and a gate mouth.
		[_box(Vector3(46.0, 4.0, 8.0)), _xf(Vector3(0, 0, 1.0)), _p_iron()],
		[_box(Vector3(10.0, 6.0, 12.0)), _xf(Vector3(-18.0, 0.5, 1.0)), _p_iron()],
		[_box(Vector3(10.0, 6.0, 12.0)), _xf(Vector3(18.0, 0.5, 1.0)), _p_iron()],
		[_box(Vector3(24.0, 3.0, 8.0)), _xf(Vector3(0, 1.5, -6.0)), _p_rust()],
		[_box(Vector3(12.0, 2.0, 5.0)), _xf(Vector3(0, 1.0, 7.5)), _p_rust()],
		[_sphere(), _xf(Vector3(0, 3.2, 1.0), Vector3(5.0, 2.4, 4.0)), _p_fire()],
		[_sphere(), _xf(Vector3(0, 4.2, 1.6), Vector3(2.2, 1.4, 1.8)), _p_fire(Color(1.0, 0.85, 0.3))],
	]
	for i in 9:
		parts.append([_box(Vector3(1.6, 2.0, 1.6)), _xf(Vector3(-20.0 + i * 5.0, 3.0, 5.0)), _p_iron()])
	parts.append(_p_horn(-22.0, 6.5, 6.0, 0.35))
	parts.append(_p_horn(22.0, 6.5, 6.0, -0.35))
	return parts


static func _p_king_horn() -> Array:
	return [
		[_cyl(2.6, 3.2, 1.4), _xf(Vector3.ZERO), _p_iron()],
		[_cyl(0.0, 1.9, 7.0), _xf(Vector3(0, 1.0, -1.0), Vector3.ONE, Vector3(-0.9, 0, 0)), _mat(Color(0.8, 0.74, 0.62), 0.1, 0.45)],
		[_sphere(), _xf(Vector3(0, 0.9, 1.6), Vector3(0.9, 0.7, 0.9)), _p_fire(Color(0.85, 0.25, 1.0))],
	]


static func _p_king_fist() -> Array:
	var parts: Array = [
		[_box(Vector3(6.0, 3.4, 6.5)), _xf(Vector3.ZERO), _p_iron()],
		[_box(Vector3(4.6, 1.0, 5.0)), _xf(Vector3(0, 2.0, 0)), _p_rust()],
		[_sphere(), _xf(Vector3(0, 2.6, 0.6), Vector3(1.5, 0.9, 1.5)), _p_fire(Color(0.3, 1.0, 1.0))],
	]
	for i in 4:
		parts.append([_box(Vector3(1.1, 1.6, 2.0)), _xf(Vector3(-2.1 + i * 1.4, 0.2, 4.0)), _p_iron()])
	return parts


static func _p_king_rift() -> Array:
	var rift := _p_fire(Color(0.85, 0.25, 1.0))
	return [
		[_cyl(3.6, 3.6, 0.6), _xf(Vector3.ZERO), _p_iron()],
		[_cyl(2.8, 2.8, 0.9), _xf(Vector3(0, 0.3, 0)), rift],
		[_sphere(), _xf(Vector3(0, 1.0, 0), Vector3(1.4, 1.0, 1.4)), _p_fire(Color(1.0, 0.7, 1.0))],
	]


static func _p_furnace_king() -> Array:
	var parts: Array = [
		# Torso: a furnace with a grate of fire in its chest.
		[_box(Vector3(20.0, 6.0, 20.0)), _xf(Vector3.ZERO), _p_iron()],
		[_box(Vector3(14.0, 2.0, 14.0)), _xf(Vector3(0, 3.6, 0)), _p_rust()],
		[_sphere(), _xf(Vector3(0, 4.4, 2.0), Vector3(5.0, 2.4, 5.0)), _p_fire()],
		# Head and crown towards the bottom of the screen (it faces the player).
		[_box(Vector3(9.0, 5.0, 8.0)), _xf(Vector3(0, 1.0, 12.0)), _p_iron()],
		[_sphere(), _xf(Vector3(-2.2, 3.8, 14.6), Vector3(1.1, 0.8, 0.9)), _p_fire(Color(1.0, 0.85, 0.3))],
		[_sphere(), _xf(Vector3(2.2, 3.8, 14.6), Vector3(1.1, 0.8, 0.9)), _p_fire(Color(1.0, 0.85, 0.3))],
		# Shoulders and arms out to the fists.
		[_box(Vector3(12.0, 4.0, 9.0)), _xf(Vector3(-15.0, 0.2, 2.0)), _p_iron()],
		[_box(Vector3(12.0, 4.0, 9.0)), _xf(Vector3(15.0, 0.2, 2.0)), _p_iron()],
		[_box(Vector3(6.0, 3.0, 7.0)), _xf(Vector3(-22.0, 0.0, 4.0)), _p_rust()],
		[_box(Vector3(6.0, 3.0, 7.0)), _xf(Vector3(22.0, 0.0, 4.0)), _p_rust()],
		# Back: the horn mounts and the rift.
		[_box(Vector3(22.0, 4.0, 9.0)), _xf(Vector3(0, 0.4, -12.0)), _p_iron()],
		[_box(Vector3(8.0, 3.0, 6.0)), _xf(Vector3(0, 0.6, -17.0)), _p_rust()],
	]
	for i in 7:
		parts.append([_box(Vector3(0.9, 1.0, 5.0)), _xf(Vector3(-4.5 + i * 1.5, 4.6, 2.0)), _p_iron()])
	for i in 5:
		parts.append(_p_horn(-4.0 + i * 2.0, 15.6, 3.0 + (2 - absi(i - 2)) * 1.2, 0.0))
	return parts
