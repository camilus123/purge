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
var _props: MultiMesh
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
			_build_props(_rock_mesh(), Color(0.17, 0.155, 0.145), false)
		"shipyard":
			_build_props(_girder_mesh(), Color(0.1, 0.11, 0.14), true)


func _rock_mesh() -> Mesh:
	# A low-poly sphere reads as a faceted rock once it is squashed and turned.
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 7
	m.rings = 4
	return m


func _girder_mesh() -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3(1, 1, 1)
	return m


func _build_props(mesh: Mesh, color: Color, girders: bool) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mat.metallic = 0.5 if girders else 0.0
	mesh.surface_set_material(0, mat)
	_props = MultiMesh.new()
	_props.transform_format = MultiMesh.TRANSFORM_3D
	_props.mesh = mesh
	_props.instance_count = PROP_COUNT
	_props.custom_aabb = AABB(Vector3(-400, -300, -400), Vector3(800, 400, 800))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = _props
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	_prop_speed.resize(PROP_COUNT)
	_prop_spin.resize(PROP_COUNT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 if girders else 1717
	for i in PROP_COUNT:
		# Kept well below the playfield so nothing looks like an obstacle on the flight plane.
		var depth := rng.randf_range(-170.0, -55.0)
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
			depth = snappedf(depth, 30.0) - 10.0
			_prop_spin[i] = 0.0
		else:
			var s := rng.randf_range(2.0, 7.0) * (1.0 + (-depth) / 150.0)
			basis = Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)) \
					* Basis.from_scale(Vector3(s, s * rng.randf_range(0.55, 0.9), s * rng.randf_range(0.7, 1.0)))
			_prop_spin[i] = rng.randf_range(-0.3, 0.3)
		_prop_base.append(Transform3D(basis, Vector3(x, depth, z)))
		# Nearer props pass by faster.
		_prop_speed[i] = 1.0 + (170.0 + depth) / 115.0 * 1.6


func update(scroll: float, time: float) -> void:
	_stars_mat.set_shader_parameter("scroll", scroll)
	var cycle := 700.0
	var pz := fposmod(scroll * 0.35 + 250.0, cycle) - cycle * 0.5
	_planet.position = Vector3(-90.0, -230.0, pz - 30.0)
	_planet_mat.set_shader_parameter("spin", _spin_start + time * 0.006)
	_planet_mat.set_shader_parameter("cloud_shift", time * 0.004)
	if _props == null:
		return
	for i in PROP_COUNT:
		var t := _prop_base[i]
		t.origin.z = fposmod(t.origin.z + scroll * _prop_speed[i], TILE) - TILE * 0.5 - 20.0
		if _prop_spin[i] != 0.0:
			t.basis = Basis(Vector3.UP, time * _prop_spin[i]) * t.basis
		_props.set_instance_transform(i, t)
