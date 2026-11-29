class_name OrbitBackground
extends Node3D
## High-altitude backdrop: a starfield, a planet far below and, depending on the theme,
## drifting asteroids or the girders of an orbital shipyard. The props sit at different
## depths, so the perspective camera gives them parallax for free.

const PROP_COUNT := 80
const TILE := 420.0          # props repeat along the flight direction after this distance

var _stars_mat: ShaderMaterial
var _planet: MeshInstance3D
var _planet_mat: ShaderMaterial
var _spin_start: float = 0.0
var _props: Array[MultiMesh] = []
var _prop_axis: PackedVector3Array
var _prop_count: int = PROP_COUNT
var _prop_base: Array[Transform3D] = []
var _prop_speed: PackedFloat32Array
var _prop_spin: PackedFloat32Array
var _theme: String = "space"


func setup(config: Dictionary) -> void:
	_theme = config.get("theme", "space")
	var stars := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(800, 1000)
	stars.mesh = plane
	_stars_mat = ShaderMaterial.new()
	_stars_mat.shader = load("res://shaders/starfield.gdshader")
	stars.material_override = _stars_mat
	stars.position = Vector3(0, -300, -60)
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stars)

	_planet = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 110.0
	sphere.height = 220.0
	sphere.radial_segments = 64
	sphere.rings = 32
	_planet.mesh = sphere
	_planet_mat = ShaderMaterial.new()
	_planet_mat.shader = load("res://shaders/planet.gdshader")
	_planet.material_override = _planet_mat
	_planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_planet.rotation_degrees = Vector3(20, 0, 15)
	add_child(_planet)
	# Photographs for the planet, named in the level and looked up in the asset manifest.
	for pair: Array in [["planet_texture", "surface_map"], ["planet_clouds", "cloud_map"], ["planet_night", "night_map"]]:
		var tex := Assets.texture(String(config.get(pair[0], "")))
		if tex != null:
			_planet_mat.set_shader_parameter(pair[1], tex)
			_planet_mat.set_shader_parameter("use_" + pair[1], true)
	if config.has("planet_texture") and Assets.texture(String(config["planet_texture"])) != null:
		# A real map: turn the globe so the chosen latitude is below the camera instead of the pole,
		# and the planet turns under the ship like ground passing below.
		_planet.rotation_degrees = Vector3(90.0 + float(config.get("planet_latitude", 25.0)), 0, 0)
	_planet_mat.set_shader_parameter("map_brightness", float(config.get("planet_brightness", 1.0)))
	_planet_mat.set_shader_parameter("cloud_threshold", float(config.get("planet_cloud_threshold", 0.35)))
	_spin_start = float(config.get("planet_longitude", 0.0)) / 360.0 * TAU

	match _theme:
		"asteroids":
			_build_props([_rock_mesh(1), _rock_mesh(2), _rock_mesh(3), _rock_mesh(4), _rock_mesh(5)], Color(0.3, 0.27, 0.25), false)
		"shipyard":
			_build_props([_truss_mesh(), _module_mesh(), _truss_mesh(), _solar_mesh(), _dock_mesh(), _tank_mesh()], Color(0.1, 0.11, 0.14), true)


## A craggy rock about one unit in radius: a sphere pushed in and out by noise, with a few
## craters punched into it. Each seed gives a different rock.
func _rock_mesh(rock_seed: int = 1) -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 72
	sphere.rings = 44
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var rng := RandomNumberGenerator.new()
	rng.seed = rock_seed * 7919
	var lumps := FastNoiseLite.new()
	lumps.seed = rock_seed
	lumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	lumps.frequency = 0.5
	lumps.fractal_octaves = 2
	lumps.fractal_gain = 0.35
	var bumps := FastNoiseLite.new()
	bumps.seed = rock_seed + 50
	bumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	bumps.frequency = 2.6
	bumps.fractal_octaves = 2
	var craters: Array = []
	# A few big impacts that show on the rock's outline, and more middling ones. (The small ones
	# are drawn by rock.gdshader.) Each: direction, width, depth.
	for c in rng.randi_range(2, 4):
		var wide := rng.randf_range(0.34, 0.6)
		craters.append([Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), wide, wide * rng.randf_range(0.22, 0.32)])
	for c in rng.randi_range(5, 8):
		var wide := rng.randf_range(0.14, 0.3)
		craters.append([Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), wide, wide * rng.randf_range(0.25, 0.4)])
	# Real asteroids are battered lumps with a few broad, nearly flat faces where pieces broke off.
	var faces: Array = []
	for c in rng.randi_range(3, 5):
		faces.append([Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf_range(0.72, 0.92)])
	var stretch := Vector3(rng.randf_range(0.85, 1.35), rng.randf_range(0.6, 0.9), rng.randf_range(0.8, 1.15))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in verts:
		var d := v.normalized()
		var r := 1.0 + lumps.get_noise_3dv(d * 1.2) * 0.26
		for face: Array in faces:
			var along := d.dot(face[0])
			if along > 0.05:
				# Blend towards the flat face smoothly, so its edge is a rounded shoulder, not a ridge.
				var limit: float = float(face[1]) / along
				var k := 9.0
				r = -log(exp(-k * r) + exp(-k * limit)) / k
		for crater: Array in craters:
			var dist: float = d.distance_to(crater[0]) / float(crater[1])
			if dist < 1.6:
				# A bowl with a flattish floor and a raised rim that falls away gently outside.
				var bowl := clampf(1.0 - dist * dist, 0.0, 1.0)
				r -= float(crater[2]) * (1.0 - (1.0 - bowl) * (1.0 - bowl))
				var off := dist - 1.0
				r += float(crater[2]) * 0.34 * exp(-off * off / (0.012 if off < 0.0 else 0.07))
		r += bumps.get_noise_3dv(d) * 0.022
		st.add_vertex(d * r * stretch)
	for idx in indices:
		st.add_index(idx)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------- shipyard structures
# Built from the same primitives and plated surface as the placeholder ships, in darker steel so
# they stay in the background. Each is centred on the origin and lies in the horizontal plane.

func _yard_materials() -> Dictionary:
	PlaceholderModels._style = 0
	PlaceholderModels._rim = Color(0.3, 0.4, 0.6)
	PlaceholderModels._seam = Color.BLACK
	PlaceholderModels._panel = 3.2
	return {
		"steel": PlaceholderModels._mat(Color(0.2, 0.21, 0.24), 0.7, 0.45),
		"dark": PlaceholderModels._mat(Color(0.1, 0.11, 0.13), 0.6, 0.55),
		"hull": PlaceholderModels._mat(Color(0.3, 0.3, 0.32), 0.55, 0.4),
		"paint": PlaceholderModels._mat(Color(0.42, 0.3, 0.08), 0.3, 0.55),
		"cell": PlaceholderModels._mat(Color(0.04, 0.1, 0.3), 0.85, 0.2),
		"white": PlaceholderModels._mat(Color(1, 1, 1), 0.0, 0.4, Color(0.9, 0.95, 1.0), 4.0),
		"red": PlaceholderModels._mat(Color(1, 0.2, 0.1), 0.0, 0.4, Color(1.0, 0.15, 0.05), 5.0),
		"amber": PlaceholderModels._mat(Color(1, 0.7, 0.2), 0.0, 0.4, Color(1.0, 0.6, 0.15), 4.0),
	}


## A lattice girder 72 long: four chords, square frames along it, and diagonal bracing.
func _truss_mesh() -> Mesh:
	var m := _yard_materials()
	var parts: Array = []
	var length := 72.0
	var half := 2.6
	for sx: float in [-half, half]:
		for sy: float in [-half, half]:
			parts.append([PlaceholderModels._box(Vector3(0.7, 0.7, length)), PlaceholderModels._xf(Vector3(sx, sy, 0)), m["steel"]])
	var bays := 12
	var bay := length / bays
	for i in bays + 1:
		var z := -length * 0.5 + i * bay
		for side: float in [-half, half]:
			parts.append([PlaceholderModels._box(Vector3(half * 2.0, 0.45, 0.45)), PlaceholderModels._xf(Vector3(0, side, z)), m["dark"]])
			parts.append([PlaceholderModels._box(Vector3(0.45, half * 2.0, 0.45)), PlaceholderModels._xf(Vector3(side, 0, z)), m["dark"]])
	var diag := sqrt(bay * bay + half * half * 4.0)
	var lean := atan2(half * 2.0, bay)
	for i in bays:
		var z := -length * 0.5 + (i + 0.5) * bay
		var dir := 1.0 if i % 2 == 0 else -1.0
		# Bracing on the top face (seen from the camera) and on one side.
		parts.append([PlaceholderModels._box(Vector3(0.4, 0.4, diag)), PlaceholderModels._xf(Vector3(0, half, z), Vector3.ONE, Vector3(0, lean * dir, 0)), m["dark"]])
		parts.append([PlaceholderModels._box(Vector3(0.4, 0.4, diag)), PlaceholderModels._xf(Vector3(half, 0, z), Vector3.ONE, Vector3(lean * dir, 0, 0)), m["dark"]])
	for z: float in [-length * 0.5, 0.0, length * 0.5]:
		parts.append([PlaceholderModels._sphere(), PlaceholderModels._xf(Vector3(0, half + 0.5, z), Vector3(0.5, 0.5, 0.5)), m["red" if z == 0.0 else "white"]])
	return PlaceholderModels._build(parts)


## A pressurised module: a fat cylinder with ribs, end caps, a docking tube and windows.
func _module_mesh() -> Mesh:
	var m := _yard_materials()
	var side := PI * 0.5
	var parts: Array = [
		[PlaceholderModels._cyl(6.0, 6.0, 30.0), PlaceholderModels._xf(Vector3.ZERO, Vector3.ONE, Vector3(side, 0, 0)), m["hull"]],
		[PlaceholderModels._sphere(), PlaceholderModels._xf(Vector3(0, 0, 15.0), Vector3(6.0, 6.0, 2.6)), m["hull"]],
		[PlaceholderModels._sphere(), PlaceholderModels._xf(Vector3(0, 0, -15.0), Vector3(6.0, 6.0, 2.6)), m["hull"]],
		[PlaceholderModels._cyl(2.4, 2.4, 9.0), PlaceholderModels._xf(Vector3(8.0, 0, 4.0), Vector3.ONE, Vector3(0, 0, side)), m["steel"]],
		[PlaceholderModels._cyl(3.0, 3.0, 1.2), PlaceholderModels._xf(Vector3(12.6, 0, 4.0), Vector3.ONE, Vector3(0, 0, side)), m["paint"]],
		[PlaceholderModels._box(Vector3(2.0, 1.0, 26.0)), PlaceholderModels._xf(Vector3(0, 6.0, 0)), m["dark"]],
	]
	for z: float in [-11.0, -3.5, 3.5, 11.0]:
		parts.append([PlaceholderModels._cyl(6.4, 6.4, 0.9), PlaceholderModels._xf(Vector3(0, 0, z), Vector3.ONE, Vector3(side, 0, 0)), m["steel"]])
	for i in 7:
		parts.append([PlaceholderModels._box(Vector3(0.9, 0.3, 1.4)), PlaceholderModels._xf(Vector3(-3.2, 5.2, -10.5 + i * 3.5), Vector3.ONE, Vector3(0, 0, 0.55)), m["amber" if i % 3 != 1 else "dark"]])
	parts.append([PlaceholderModels._sphere(), PlaceholderModels._xf(Vector3(0, 6.9, 12.0), Vector3(0.5, 0.5, 0.5)), m["red"]])
	return PlaceholderModels._build(parts)


## Solar wings: a boom with three pairs of dark glass panels.
func _solar_mesh() -> Mesh:
	var m := _yard_materials()
	var parts: Array = [
		[PlaceholderModels._box(Vector3(1.2, 1.2, 62.0)), PlaceholderModels._xf(Vector3.ZERO), m["steel"]],
		[PlaceholderModels._cyl(3.2, 3.2, 5.0), PlaceholderModels._xf(Vector3.ZERO), m["hull"]],
	]
	for i in 3:
		var z := -20.0 + i * 20.0
		for sx: float in [-1.0, 1.0]:
			parts.append([PlaceholderModels._box(Vector3(24.0, 0.25, 15.0)), PlaceholderModels._xf(Vector3(sx * 15.0, 0, z)), m["cell"]])
			parts.append([PlaceholderModels._box(Vector3(24.6, 0.4, 0.5)), PlaceholderModels._xf(Vector3(sx * 15.0, 0, z - 7.7)), m["steel"]])
			parts.append([PlaceholderModels._box(Vector3(24.6, 0.4, 0.5)), PlaceholderModels._xf(Vector3(sx * 15.0, 0, z + 7.7)), m["steel"]])
			parts.append([PlaceholderModels._box(Vector3(0.5, 0.4, 15.0)), PlaceholderModels._xf(Vector3(sx * 27.2, 0, z)), m["steel"]])
	return PlaceholderModels._build(parts)


## A dry dock: a cradle of ribs holding a half-plated ship, with a gantry crane over it.
func _dock_mesh() -> Mesh:
	var m := _yard_materials()
	var parts: Array = [
		[PlaceholderModels._box(Vector3(3.0, 2.0, 84.0)), PlaceholderModels._xf(Vector3(0, -6.0, 0)), m["steel"]],
		# The ship: plated for two thirds of its length, bare frames at the bow.
		[PlaceholderModels._box(Vector3(13.0, 6.0, 46.0)), PlaceholderModels._xf(Vector3(0, -1.0, -12.0)), m["hull"]],
		[PlaceholderModels._box(Vector3(8.0, 3.0, 20.0)), PlaceholderModels._xf(Vector3(0, 3.0, -20.0)), m["hull"]],
		[PlaceholderModels._box(Vector3(4.0, 2.0, 7.0)), PlaceholderModels._xf(Vector3(0, 5.2, -25.0)), m["paint"]],
		[PlaceholderModels._box(Vector3(9.0, 4.0, 3.0)), PlaceholderModels._xf(Vector3(0, -1.0, -36.5)), m["dark"]],
	]
	for i in 15:
		var z := -38.0 + i * 5.6
		for sx: float in [-1.0, 1.0]:
			parts.append([PlaceholderModels._box(Vector3(1.0, 12.0, 1.0)), PlaceholderModels._xf(Vector3(sx * 10.0, -1.0, z)), m["dark"]])
			parts.append([PlaceholderModels._box(Vector3(10.0, 1.0, 1.0)), PlaceholderModels._xf(Vector3(sx * 5.0, -6.5, z)), m["dark"]])
		if z > 12.0:
			# Bare frames where the hull is not yet plated.
			parts.append([PlaceholderModels._box(Vector3(12.0, 0.6, 0.6)), PlaceholderModels._xf(Vector3(0, 2.0, z)), m["steel"]])
			parts.append([PlaceholderModels._box(Vector3(0.6, 6.0, 0.6)), PlaceholderModels._xf(Vector3(-6.0, -1.0, z)), m["steel"]])
			parts.append([PlaceholderModels._box(Vector3(0.6, 6.0, 0.6)), PlaceholderModels._xf(Vector3(6.0, -1.0, z)), m["steel"]])
	for sx: float in [-10.0, 10.0]:
		parts.append([PlaceholderModels._box(Vector3(1.2, 1.2, 84.0)), PlaceholderModels._xf(Vector3(sx, 5.4, 0)), m["steel"]])
	# Gantry crane across the dock.
	parts.append([PlaceholderModels._box(Vector3(24.0, 1.6, 3.0)), PlaceholderModels._xf(Vector3(0, 7.0, 16.0)), m["paint"]])
	parts.append([PlaceholderModels._box(Vector3(3.0, 2.2, 3.6)), PlaceholderModels._xf(Vector3(4.0, 8.2, 16.0)), m["dark"]])
	for z: float in [-40.0, -20.0, 0.0, 20.0, 40.0]:
		parts.append([PlaceholderModels._sphere(), PlaceholderModels._xf(Vector3(-10.0, 6.4, z), Vector3(0.45, 0.45, 0.45)), m["white"]])
		parts.append([PlaceholderModels._sphere(), PlaceholderModels._xf(Vector3(10.0, 6.4, z), Vector3(0.45, 0.45, 0.45)), m["white"]])
	return PlaceholderModels._build(parts)


## Fuel tanks: four spheres in a frame with pipework.
func _tank_mesh() -> Mesh:
	var m := _yard_materials()
	var parts: Array = [
		[PlaceholderModels._box(Vector3(30.0, 0.8, 0.8)), PlaceholderModels._xf(Vector3(0, 0, -7.5)), m["steel"]],
		[PlaceholderModels._box(Vector3(30.0, 0.8, 0.8)), PlaceholderModels._xf(Vector3(0, 0, 7.5)), m["steel"]],
		[PlaceholderModels._box(Vector3(0.8, 0.8, 30.0)), PlaceholderModels._xf(Vector3(-7.5, 0, 0)), m["steel"]],
		[PlaceholderModels._box(Vector3(0.8, 0.8, 30.0)), PlaceholderModels._xf(Vector3(7.5, 0, 0)), m["steel"]],
		[PlaceholderModels._cyl(0.6, 0.6, 30.0), PlaceholderModels._xf(Vector3(0, 3.0, 0), Vector3.ONE, Vector3(PI * 0.5, 0, 0)), m["paint"]],
	]
	for sx: float in [-7.5, 7.5]:
		for sz: float in [-7.5, 7.5]:
			parts.append([PlaceholderModels._sphere(), PlaceholderModels._xf(Vector3(sx, 0, sz), Vector3(6.2, 6.2, 6.2)), m["hull"]])
			parts.append([PlaceholderModels._cyl(6.4, 6.4, 0.8), PlaceholderModels._xf(Vector3(sx, 0, sz)), m["paint"]])
			parts.append([PlaceholderModels._sphere(), PlaceholderModels._xf(Vector3(sx, 6.4, sz), Vector3(0.45, 0.45, 0.45)), m["amber"]])
	return PlaceholderModels._build(parts)


## Scatters props below the flight plane. Several meshes are shared out among the props in turn,
## so a field of asteroids is made of different rocks.
func _build_props(meshes: Array, color: Color, girders: bool) -> void:
	_prop_count = 26 if girders else PROP_COUNT   # yard structures are big; fewer of them
	var mat: Material = null
	if not girders:
		var rm := ShaderMaterial.new()
		rm.shader = load("res://shaders/rock.gdshader")
		rm.set_shader_parameter("albedo", color)
		var tex := Assets.texture("tex.rock") if Assets.has("textures", "tex.rock") else null
		if tex != null:
			rm.set_shader_parameter("rock_tex", tex)
			rm.set_shader_parameter("use_texture", true)
		mat = rm
	_props.clear()
	for mesh: Mesh in meshes:
		if mat != null:
			mesh.surface_set_material(0, mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = ceili(float(_prop_count) / meshes.size())
		mm.custom_aabb = AABB(Vector3(-400, -300, -400), Vector3(800, 400, 800))
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		_props.append(mm)
	_prop_speed.resize(_prop_count)
	_prop_spin.resize(_prop_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 if girders else 1717
	for i in _prop_count:
		# Kept well below the playfield so nothing looks like an obstacle on the flight plane.
		var depth := rng.randf_range(-98.0, -45.0)
		var x := rng.randf_range(-110.0, 110.0)
		var z := rng.randf_range(0.0, TILE)
		var basis: Basis
		if girders:
			# Structures lie along or across the flight path on a loose grid, like a yard laid out on plan.
			var size := rng.randf_range(0.9, 1.5)
			basis = Basis(Vector3.UP, PI * 0.5 * rng.randi_range(0, 3)) * Basis.from_scale(Vector3(size, size, size))
			x = snappedf(x, 26.0)
			z = snappedf(z, 30.0)
			depth = snappedf(depth, 18.0) - 6.0
			_prop_spin[i] = 0.0
		else:
			var s := rng.randf_range(2.0, 7.0) * (1.0 + (-depth) / 110.0)
			basis = Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)) \
					* Basis.from_scale(Vector3(s, s * rng.randf_range(0.55, 0.9), s * rng.randf_range(0.7, 1.0)))
			_prop_spin[i] = rng.randf_range(-0.35, 0.35)
		_prop_axis.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized())
		_prop_base.append(Transform3D(basis, Vector3(x, depth, z)))
		# Nearer props pass by faster.
		_prop_speed[i] = 1.0 + (108.0 + depth) / 63.0 * 1.6


func update(scroll: float, time: float) -> void:
	_stars_mat.set_shader_parameter("scroll", scroll)
	var cycle := 700.0
	var pz := fposmod(scroll * 0.35 + 250.0, cycle) - cycle * 0.5
	_planet.position = Vector3(-90.0, -230.0, pz - 30.0)
	_planet_mat.set_shader_parameter("spin", _spin_start + time * 0.006)
	_planet_mat.set_shader_parameter("cloud_shift", time * 0.004)
	if _props.is_empty():
		return
	var kinds := _props.size()
	for i in _prop_count:
		var t := _prop_base[i]
		t.origin.z = fposmod(t.origin.z + scroll * _prop_speed[i], TILE) - TILE * 0.5 - 20.0
		if _prop_spin[i] != 0.0:
			# Each rock tumbles about its own axis.
			t.basis = Basis(_prop_axis[i], time * _prop_spin[i]) * t.basis
		_props[i % kinds].set_instance_transform(i / kinds, t)
