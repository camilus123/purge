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
			_build_props([_girder_mesh()], Color(0.1, 0.11, 0.14), true)


## A craggy rock about one unit in radius: a sphere pushed in and out by noise, with a few
## craters punched into it. Each seed gives a different rock.
func _rock_mesh(rock_seed: int = 1) -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 48
	sphere.rings = 28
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
	for c in rng.randi_range(5, 9):
		craters.append([Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf_range(0.18, 0.55), rng.randf_range(0.04, 0.1)])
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
			if dist < 1.4:
				# A shallow bowl with a soft raised rim.
				var bowl := smoothstep(1.0, 0.0, dist)
				r -= float(crater[2]) * bowl * bowl * (3.0 - 2.0 * bowl)
				r += float(crater[2]) * 0.3 * maxf(0.0, 1.0 - absf(dist - 1.0) * 2.5)
		r += bumps.get_noise_3dv(d) * 0.022
		st.add_vertex(d * r * stretch)
	for idx in indices:
		st.add_index(idx)
	st.generate_normals()
	return st.commit()


func _girder_mesh() -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3(1, 1, 1)
	return m


## Scatters props below the flight plane. Several meshes are shared out among the props in turn,
## so a field of asteroids is made of different rocks.
func _build_props(meshes: Array, color: Color, girders: bool) -> void:
	var mat: Material
	if girders:
		var gm := StandardMaterial3D.new()
		gm.albedo_color = color
		gm.roughness = 0.9
		gm.metallic = 0.5
		mat = gm
	else:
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
		mesh.surface_set_material(0, mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = ceili(float(PROP_COUNT) / meshes.size())
		mm.custom_aabb = AABB(Vector3(-400, -300, -400), Vector3(800, 400, 800))
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		_props.append(mm)
	_prop_speed.resize(PROP_COUNT)
	_prop_spin.resize(PROP_COUNT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 if girders else 1717
	for i in PROP_COUNT:
		# Kept well below the playfield so nothing looks like an obstacle on the flight plane.
		var depth := rng.randf_range(-98.0, -45.0)
		var x := rng.randf_range(-110.0, 110.0)
		var z := rng.randf_range(0.0, TILE)
		var basis: Basis
		if girders:
			# Long beams along or across the flight path, in a few fixed sizes, like scaffolding.
			var along := rng.randf() < 0.5
			var length := rng.randf_range(40.0, 140.0)
			var thick := rng.randf_range(1.5, 4.0)
			basis = Basis.from_scale(Vector3(thick, thick, length) if along else Vector3(length, thick, thick))
			x = snappedf(x, 28.0)
			depth = snappedf(depth, 20.0) - 8.0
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
	for i in PROP_COUNT:
		var t := _prop_base[i]
		t.origin.z = fposmod(t.origin.z + scroll * _prop_speed[i], TILE) - TILE * 0.5 - 20.0
		if _prop_spin[i] != 0.0:
			# Each rock tumbles about its own axis.
			t.basis = Basis(_prop_axis[i], time * _prop_spin[i]) * t.basis
		_props[i % kinds].set_instance_transform(i / kinds, t)
