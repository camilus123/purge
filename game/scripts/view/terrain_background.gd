class_name TerrainBackground
extends Node3D
## Low-altitude background: a procedural ground plane with real 3D buildings on the city
## blocks, so they shift in perspective as the ship flies over. Buildings are streamed
## row by row as the ground scrolls; only the row entering the screen is rewritten.

const GROUND_Y := -34.0
const CELL := 8.0
const COLS := 20          # cells across, centred on x = 0
const ROWS := 32          # cells along the flight direction
const TOP_Z := -128.0     # world z where new rows appear
const GROUND_TEXTURES := ["grass", "soil", "forest", "sand", "concrete", "asphalt", "rock", "crust", "lava"]
const HOUSE_ROOFS: Array[Color] = [Color(0.62, 0.3, 0.22), Color(0.5, 0.36, 0.28), Color(0.4, 0.42, 0.46), Color(0.58, 0.5, 0.4), Color(0.34, 0.32, 0.3)]
const TIERS := 2          # boxes per building: the base and, on taller ones, a narrower upper part
# Trees stand on a finer grid than buildings: one possible tree per cell, over the same area.
const TREE_CELL := 2.0
const TREE_COLS := 80
const TREE_ROWS := 128

var ground_speed_scale: float = 1.0
var _urban_bias: float = 0.0
var _building_tint: Color = Color.WHITE

## Looks per theme; a level's background block may override any of these keys.
const THEMES := {
	"frontier": {},
	"ocean": {"ocean": 1.0, "urban_bias": -10.0, "cloud_cover": 0.45, "brightness": 0.6},
	"bloom": {"window_lit": 0.03, "growth": 0.4, "growth_color": [0.1, 0.16, 0.04], "brightness": 0.58, "light_tint": [0.95, 0.9, 1.0], "building_tint": [0.75, 0.55, 0.8], "cloud_cover": 0.15, "cloud_color": [0.32, 0.4, 0.16]},
	"bloom_storm": {"window_lit": 0.02, "growth": 0.6, "growth_color": [0.1, 0.16, 0.04], "brightness": 0.52, "light_tint": [0.85, 0.95, 0.75], "building_tint": [0.6, 0.5, 0.65], "cloud_cover": 0.42, "cloud_color": [0.3, 0.38, 0.12]},
	"bloom_heart": {"window_lit": 0.0, "growth": 0.9, "growth_color": [0.16, 0.05, 0.12], "brightness": 0.5, "light_tint": [1.0, 0.75, 0.9], "building_tint": [0.55, 0.3, 0.5], "cloud_cover": 0.25, "cloud_color": [0.5, 0.2, 0.4], "urban_bias": 0.3},
	"pyre_edge": {"crust": 1.0, "window_lit": 0.06, "ruin": 0.25, "tissue_tint": [0.05, 0.03, 0.025], "brightness": 0.58, "scorched": 0.25, "corruption_color": [0.07, 0.03, 0.025], "vein_color": [1.0, 0.36, 0.05], "vein_glow": 2.2,
		"cloud_cover": 0.15, "cloud_color": [0.2, 0.17, 0.16], "building_tint": [0.8, 0.6, 0.55]},
	"pyre": {"crust": 1.0, "window_lit": 0.1, "window_color": [1.0, 0.4, 0.1], "ruin": 0.6, "tissue_tint": [0.05, 0.03, 0.025], "brightness": 0.55, "scorched": 0.6, "corruption_color": [0.07, 0.03, 0.025], "vein_color": [1.0, 0.36, 0.05], "vein_glow": 2.4,
		"water_color": [1.0, 0.3, 0.04], "light_tint": [1.0, 0.82, 0.72], "cloud_cover": 0.3, "cloud_color": [0.16, 0.13, 0.12], "building_tint": [0.6, 0.4, 0.36]},
	"pyre_citadel": {"crust": 1.0, "window_lit": 0.16, "window_color": [1.0, 0.32, 0.06], "ruin": 0.85, "tissue_tint": [0.05, 0.03, 0.025], "brightness": 0.5, "scorched": 0.8, "urban_bias": 0.7, "corruption_color": [0.06, 0.025, 0.02], "vein_color": [1.0, 0.36, 0.05], "vein_glow": 2.4,
		"water_color": [1.0, 0.3, 0.04], "light_tint": [1.0, 0.75, 0.66], "cloud_cover": 0.25, "cloud_color": [0.14, 0.11, 0.1], "building_tint": [0.3, 0.2, 0.2]},
	"pyre_throne": {"hell": 1.0, "crust": 1.0, "window_lit": 0.2, "window_color": [1.0, 0.28, 0.05], "ruin": 0.95, "tissue_tint": [0.06, 0.025, 0.02], "brightness": 0.5, "scorched": 0.9, "urban_bias": 0.3, "corruption_color": [0.06, 0.02, 0.02], "vein_color": [1.0, 0.3, 0.04], "vein_glow": 2.6,
		"water_color": [1.0, 0.28, 0.03], "light_tint": [1.0, 0.7, 0.6], "cloud_cover": 0.35, "cloud_color": [0.13, 0.09, 0.09], "building_tint": [0.28, 0.16, 0.16]},
	"hellscape": {"rift": 1.0, "crust": 1.0, "tissue_tint": [0.09, 0.03, 0.01], "urban_bias": -10.0, "brightness": 0.55, "corruption_color": [0.1, 0.03, 0.02], "vein_color": [1.0, 0.36, 0.05], "vein_glow": 2.6},
	"hive": {"hive": 1.0, "urban_bias": -10.0, "brightness": 0.55},
	"city_dusk": {"street_light": 1.0, "window_lit": 0.42, "urban_bias": 0.55, "light_tint": [1.0, 0.72, 0.58], "brightness": 0.5, "cloud_cover": 0.18,
		"building_tint": [1.0, 0.75, 0.62]},
}
var _offset: Vector2 = Vector2.ZERO   # where on the endless map this level flies

var _ground_mat: ShaderMaterial
var _mm: MultiMesh
var _ocean: bool = false   # open sea: there is no river to keep clear of
## True when the islands of the open sea are real hills (the ground is a fine mesh pushed up).
var raised: bool = false
var ground_scroll: float = 0.0     # how far the ground has moved, for things that must follow it
const GRID := 6.0                  # one square of the raised ground's mesh
var _detail: bool = true    # false = no 3D buildings and no clouds (options)
var _mm_node: MultiMeshInstance3D
var _shadow_mm: MultiMesh
# The stage's designed map, if it has one: buildings are placed from it instead of from the rules.
var _map_ground: Image
var _map_roads: Image
var _map_cover: Image      # optional: orchards are read from it
var _map_roofs: Image      # optional: where real buildings stand, so trees keep off them
var _real_node: Node3D     # buildings with their real outlines, when the map has them
var _turning: Array[Node3D] = []   # parts of landmarks that turn (a big wheel)
# The alien growth placed on the map, if it has any: an image of where it is, and its 3D parts.
var _map_growth: Image
var _growth_tex: Texture2D
var _growth_height: float = 3.0
var _growth_node: Node3D
var _fire: bool = false            # the map's placed "growth" is rifts, lava and fire
# Materials that waver in the heat over lava: the ground, the trees, the buildings.
var _shimmering: Array[ShaderMaterial] = []
var _want_shimmer: bool = true
var _ground_tex: Texture2D        # the map's ground image, as a texture
var _lava_rivers: bool = false
var _under_clouds: Array[ShaderMaterial] = []     # materials of things the cloud layer must hide: they follow the scroll
# Inside the hive: the floor is raised and carries pods and tendrils of its own (there is no map).
var _hive: bool = false
# The Throne World: raised black rock in a sea of lava, with its own buildings and spires (no map).
var _hell: bool = false
static var _hell_meshes: Dictionary = {}     # kept between plays, by where the stage flies
# A map's real hills (see hill_rise() in ground_height.gdshaderinc): the image, and how high they stand.
var _hills_img: Image
var _hills_tex: Texture2D
const HILL_HEIGHT := 22.0
var _lifted: Array[ShaderMaterial] = []      # shadows laid over the hills, which need to know the scroll
# Inside the rift: a sea of lava with slabs of crust and walls (no map, no land).
var _rift: bool = false
static var _rift_meshes: Dictionary = {}
static var _hive_meshes: Dictionary = {}     # kept between plays, by where the stage flies
const TISSUE: Array[Color] = [Color(0.3, 0.09, 0.32), Color(0.24, 0.07, 0.28), Color(0.36, 0.12, 0.3), Color(0.2, 0.1, 0.26)]
const BAND := 64.0         # real buildings are grouped into meshes by this much distance along the stage
const TILE_ROOFS: Array[Color] = [Color(0.62, 0.27, 0.18), Color(0.55, 0.25, 0.17), Color(0.48, 0.26, 0.2), Color(0.42, 0.3, 0.26),
		Color(0.36, 0.34, 0.34), Color(0.58, 0.33, 0.2), Color(0.5, 0.22, 0.16)]
const FLAT_ROOFS: Array[Color] = [Color(0.5, 0.5, 0.52), Color(0.42, 0.43, 0.45), Color(0.6, 0.6, 0.58), Color(0.36, 0.4, 0.45),
		Color(0.55, 0.5, 0.45), Color(0.3, 0.31, 0.33)]
const HOUSE_WALLS: Array[Color] = [Color(0.85, 0.82, 0.74), Color(0.8, 0.76, 0.66), Color(0.88, 0.86, 0.82), Color(0.78, 0.7, 0.6)]
const HALL_WALLS: Array[Color] = [Color(0.7, 0.7, 0.7), Color(0.62, 0.64, 0.66), Color(0.75, 0.72, 0.66)]
var _tree_mm: MultiMesh
var _tree_node: MultiMeshInstance3D
var _tree_shadow_mm: MultiMesh
var _tree_shadow_node: MultiMeshInstance3D
var _tree_mat: ShaderMaterial
var _first_tree_row: int = 2147483647
var _map_rect: Rect2
var _shadow_node: MultiMeshInstance3D
var _first_row: int = 2147483647
var _palette: Array[Color] = [
	Color(0.55, 0.56, 0.6), Color(0.62, 0.58, 0.5), Color(0.4, 0.47, 0.56),
	Color(0.5, 0.5, 0.5), Color(0.66, 0.64, 0.6), Color(0.45, 0.36, 0.3),
]


## Must match urban() in terrain.gdshader.
static func urban(x: float, z: float) -> float:
	return sin(x * 0.021 + 1.7) * 0.6 + sin(z * 0.011 + 0.4) * 0.8 + sin((x + z) * 0.007) * 0.5


## The city value of the 32-unit block that contains (x, z). Must match block_urban() in terrain.gdshader.
static func block_urban(x: float, z: float) -> float:
	return urban(floorf(x / 32.0) * 32.0 + 16.0, floorf(z / 32.0) * 32.0 + 16.0)


## True where a building centred at ground position (x, z) would stand on a highway.
## Must match the highway lines in terrain.gdshader (straight, period 192 across, 256 along, half width 2.2).
static func on_highway(x: float, z: float) -> bool:
	var clear := 2.2 + 3.2
	var dx := absf(x - roundf(x / 192.0) * 192.0)
	var dz := absf(z - roundf(z / 256.0) * 256.0)
	# The roundabout where two highways cross (radius 7.8) needs room too.
	if dx * dx + dz * dz < (7.8 + 3.4) * (7.8 + 3.4):
		return true
	return dx < clear or dz < clear


## Distance from the centre line of the river at ground position (x, z); the water is about 4.5
## wide each side and the quay wall ends at 6.5. Must match river_x in terrain.gdshader.
static func river_distance(x: float, z: float) -> float:
	return absf(x - (sin(z * 0.008) * 13.0 + sin(z * 0.021 + 2.0) * 5.0 + 36.0))


static func _cell_random(i: int, j: int, salt: int) -> float:
	var h := (i * 73856093) ^ (j * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return float((h ^ (h >> 16)) & 0xFFFF) / 65535.0


## Drops the meshes kept between plays (the game is closing).
static func release_all() -> void:
	_hell_meshes.clear()
	_rift_meshes.clear()
	_hive_meshes.clear()


func setup(config: Dictionary) -> void:
	ground_speed_scale = config.get("ground_speed_scale", 2.5)
	var off: Array = config.get("map_offset", [0, 0])
	# Snapped to the building grid so the 3D buildings stay lined up with the painted blocks.
	_offset = Vector2(snappedf(float(off[0]), 32.0), snappedf(float(off[1]), 32.0))
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(360, 420)
	raised = float(_theme_look(config).get("ocean", 0.0)) > 0.5 and bool(config.get("detail", true)) and bool(config.get("raised", true))
	var growth_map: Dictionary = config.get("stage_map", {})
	var grown := growth_map.has("growth_tex") and bool(config.get("detail", true))
	if grown:
		_map_growth = growth_map["growth_img"]
		_growth_tex = growth_map["growth_tex"]
		_growth_height = 2.5 + 5.0 * float((growth_map["growth"] as Dictionary).get("level", 0.1))
		_fire = String((growth_map["growth"] as Dictionary).get("kind", "growth")) == "fire"
		if _fire:
			_growth_height = 0.0               # lava lies in the ground; it does not mound up
	_hive = float(_theme_look(config).get("hive", 0.0)) > 0.5 and bool(config.get("detail", true))
	_hell = float(_theme_look(config).get("hell", 0.0)) > 0.5 and bool(config.get("detail", true))
	_rift = float(_theme_look(config).get("rift", 0.0)) > 0.5 and bool(config.get("detail", true))
	if _hell or _rift:
		_want_shimmer = bool(config.get("shimmer", true))
	if growth_map.has("hills_tex") and bool(config.get("detail", true)) and bool(config.get("hills", true)):
		_hills_img = growth_map["hills_img"]
		_hills_tex = growth_map["hills_tex"]
	var fine := raised or (grown and not _fire) or _hive or _hell or _rift or _hills_img != null
	if fine:
		plane.subdivide_width = int(360 / GRID) - 1
		plane.subdivide_depth = int(420 / GRID) - 1
		ground.extra_cull_margin = 40.0
	ground.mesh = plane
	ground.position = Vector3(0, GROUND_Y, -10)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://shaders/terrain.gdshader")
	_ground_mat.set_shader_parameter("corruption_amount", float(config.get("corruption", 0.0)))
	_ground_mat.set_shader_parameter("map_offset", _offset)
	var look := _theme_look(config)
	if fine:
		apply_ground_shape(_ground_mat)
		_ground_mat.set_shader_parameter("raised_ground", 1.0)
		# The shader slides the mesh by one of its squares and jumps back; it must be told their size.
		_ground_mat.set_shader_parameter("grid_cell", GRID)
	if _fire:
		_ground_mat.set_shader_parameter("growth_fire", 1.0)
		_lava_rivers = _theme_look(config).has("water_color")
		_want_shimmer = bool(config.get("shimmer", true))
		_ground_mat.set_shader_parameter("lava_rivers", 1.0 if _lava_rivers else 0.0)
	for key: String in ["ocean", "urban_bias", "cloud_cover", "brightness", "light_tint", "building_tint", "hive", "cloud_color",
			"scorched", "vein_glow", "corruption_color", "vein_color", "water_color", "tissue_tint",
			"window_lit", "window_color", "ruin", "growth", "growth_color", "crust", "street_light", "relief"]:
		if config.has(key):
			look[key] = config[key]
	_urban_bias = look.get("urban_bias", 0.0)
	_ocean = float(look.get("ocean", 0.0)) > 0.5
	if look.has("cloud_color"):
		var cc: Array = look["cloud_color"]
		_ground_mat.set_shader_parameter("cloud_color", Color(cc[0], cc[1], cc[2]))
	for pair: Array in [["corruption_color", "corruption"], ["vein_color", "creep_vein"], ["water_color", "water"], ["tissue_tint", "tissue_tint"]]:
		if look.has(pair[0]):
			var c: Array = look[pair[0]]
			_ground_mat.set_shader_parameter(pair[1], Color(c[0], c[1], c[2]))
	_detail = bool(config.get("detail", true))
	if not _detail:
		look["cloud_cover"] = 0.0
	look["brightness"] = float(look.get("brightness", 0.62)) * float(config.get("brightness_scale", 1.0))
	for key: String in ["ocean", "urban_bias", "cloud_cover", "brightness", "hive", "scorched", "vein_glow", "street_light", "relief"]:
		if look.has(key):
			_ground_mat.set_shader_parameter(key, float(look[key]))
	if look.has("light_tint"):
		var lt: Array = look["light_tint"]
		_ground_mat.set_shader_parameter("light_tint", Color(lt[0], lt[1], lt[2]))
	if look.has("building_tint"):
		var bt: Array = look["building_tint"]
		_building_tint = Color(bt[0], bt[1], bt[2])
	# Photo detail for the ground, when the textures are installed (all of them, or none).
	var ground_tex: Dictionary = config.get("ground_textures", {})
	if ground_tex.size() == GROUND_TEXTURES.size():
		for n: String in GROUND_TEXTURES:
			_ground_mat.set_shader_parameter("tex_" + n, ground_tex[n][0])
			var avg: Color = ground_tex[n][1]
			_ground_mat.set_shader_parameter("avg_" + n, Vector3(avg.r, avg.g, avg.b))
		_ground_mat.set_shader_parameter("use_tex", true)
		_ground_mat.set_shader_parameter("crust", float(look.get("crust", 0.0)))
	var stage_map: Dictionary = config.get("stage_map", {})
	if not stage_map.is_empty():
		var r: Array = stage_map["rect"]
		_map_rect = Rect2(r[0], r[1], r[2], r[3])
		_map_ground = stage_map["ground_img"]
		_map_roads = stage_map["roads_img"]
		_ground_mat.set_shader_parameter("use_map", true)
		_ground_tex = stage_map["ground_tex"]
		_ground_mat.set_shader_parameter("map_ground", stage_map["ground_tex"])
		_ground_mat.set_shader_parameter("map_roads", stage_map["roads_tex"])
		_ground_mat.set_shader_parameter("map_over", stage_map["over_tex"])
		for extra: String in ["cover", "colour", "lamps"]:
			if stage_map.has(extra + "_tex"):
				_ground_mat.set_shader_parameter("map_" + extra, stage_map[extra + "_tex"])
				_ground_mat.set_shader_parameter("use_" + extra + "_map", true)
		if stage_map.has("relief_tex"):
			_ground_mat.set_shader_parameter("map_relief", stage_map["relief_tex"])
			_ground_mat.set_shader_parameter("use_relief_map", true)
		_ground_mat.set_shader_parameter("map_rect", Vector4(r[0], r[1], r[2], r[3]))
		apply_ground_shape(_ground_mat)
	if config.get("wave_texture") != null:
		_ground_mat.set_shader_parameter("tex_waves", config["wave_texture"])
		_ground_mat.set_shader_parameter("use_waves", true)
	ground.material_override = _ground_mat
	add_child(ground)

	var box := BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/building.gdshader")
	mat.set_shader_parameter("lit_fraction", float(look.get("window_lit", 0.05)))
	mat.set_shader_parameter("ruin", float(look.get("ruin", 0.0)))
	mat.set_shader_parameter("growth_amount", float(look.get("growth", 0.0)))
	for pair: Array in [["window_color", "window_light"], ["growth_color", "growth"]]:
		if look.has(pair[0]):
			var wc: Array = look[pair[0]]
			mat.set_shader_parameter(pair[1], Color(wc[0], wc[1], wc[2]))
	box.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = box
	_mm.instance_count = COLS * ROWS * TIERS
	_mm.custom_aabb = AABB(Vector3(-1e6, -100, -1e6), Vector3(2e6, 200, 2e6))
	_mm_node = MultiMeshInstance3D.new()
	_mm_node.multimesh = _mm
	_mm_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mm_node.visible = _detail
	add_child(_mm_node)
	# One shadow per building plot, laid on the ground on the side away from the sun.
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	var shadow_mat := ShaderMaterial.new()
	shadow_mat.shader = load("res://shaders/ground_shadow.gdshader")
	quad.material = shadow_mat
	_shadow_mm = MultiMesh.new()
	_shadow_mm.transform_format = MultiMesh.TRANSFORM_3D
	_shadow_mm.mesh = quad
	_shadow_mm.instance_count = COLS * ROWS
	_shadow_mm.custom_aabb = AABB(Vector3(-1e6, -100, -1e6), Vector3(2e6, 200, 2e6))
	_shadow_node = MultiMeshInstance3D.new()
	_shadow_node.multimesh = _shadow_mm
	_shadow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_node.visible = _detail and bool(config.get("shadows", true))
	add_child(_shadow_node)
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	if _map_ground != null and _detail and stage_map.has("buildings"):
		_setup_real_buildings(config, look, stage_map)
	if _map_growth != null or _hive:
		_setup_growth(look, stage_map)
	if _hell:
		_setup_hell(look)
	if _rift:
		_setup_rift(look)
	if (_map_ground != null or raised) and _detail and bool(config.get("trees", true)):
		_setup_trees(config, look, stage_map)
	for i in COLS * ROWS:
		_shadow_mm.set_instance_transform(i, hidden)
	for i in COLS * ROWS * TIERS:
		_mm.set_instance_transform(i, hidden)


## Things standing on the ground are hidden by the cloud layer painted over it.
func _put_under_clouds(mat: ShaderMaterial, look: Dictionary) -> void:
	mat.set_shader_parameter("cloud_cover", float(look.get("cloud_cover", 0.0)))
	if look.has("cloud_color"):
		var cc: Array = look["cloud_color"]
		mat.set_shader_parameter("cloud_color", Color(cc[0], cc[1], cc[2]))
	mat.set_shader_parameter("map_offset", _offset)
	mat.set_shader_parameter("ground_level", GROUND_Y)
	_under_clouds.append(mat)


## Tells a material about the shape of this stage's ground (the map's place and the growth's
## mounds), for anything that must stand on it or lie over it.
func apply_ground_shape(mat: ShaderMaterial) -> void:
	if _map_ground != null:
		mat.set_shader_parameter("map_rect", Vector4(_map_rect.position.x, _map_rect.position.y, _map_rect.size.x, _map_rect.size.y))
	mat.set_shader_parameter("hell_world", 1.0 if _hell else 0.0)
	mat.set_shader_parameter("rift_world", 1.0 if _rift else 0.0)
	if ((_fire and _map_ground != null) or _hell or _rift) and mat.shader != null and mat.shader.resource_path != "res://shaders/shadow_blob.gdshader":
		mat.set_shader_parameter("heat_rivers", 1.0 if _lava_rivers else 0.0)
		if _ground_tex != null:
			mat.set_shader_parameter("heat_water", _ground_tex)
		mat.set_shader_parameter("heat_shimmer", 1.0 if _want_shimmer else 0.0)
		if not mat in _shimmering:
			_shimmering.append(mat)
	# (Always said one way or the other: the ships' shadow material is kept from stage to stage.)
	mat.set_shader_parameter("use_growth_map", _map_growth != null)
	mat.set_shader_parameter("use_hill_map", _hills_img != null)
	if _hills_img != null:
		mat.set_shader_parameter("map_hills", _hills_tex)
		mat.set_shader_parameter("hill_height", HILL_HEIGHT)
	mat.set_shader_parameter("hive_floor", 1.0 if _hive else 0.0)
	if _map_growth != null:
		mat.set_shader_parameter("map_growth", _growth_tex)
		mat.set_shader_parameter("growth_height", _growth_height)


## The growth image at a map position: r sites, g tendrils, b sickness (see ground_height.gdshaderinc).
func _growth_at(x: float, y: float) -> Color:
	if _map_growth == null:
		return Color(0, 0, 0, 0)
	var mx := int((x - _map_rect.position.x) / _map_rect.size.x * _map_growth.get_width())
	var my := int((y - _map_rect.position.y) / _map_rect.size.y * _map_growth.get_height())
	if mx < 0 or my < 0 or mx >= _map_growth.get_width() or my >= _map_growth.get_height():
		return Color(0, 0, 0, 0)
	return _map_growth.get_pixel(mx, my)


## How far a growth site pushes the ground up at a map position. Must match growth_rise() in ground_height.gdshaderinc.
func _growth_rise(x: float, y: float) -> float:
	if _hive:
		return _hive_rise(x, y)
	if _hell:
		return _hell_rise(x, y)
	if _rift:
		return _rift_rise(x, y)
	var inside := (_growth_at(x, y).r - 0.5) * 32.0
	return _hill_rise(x, y) + (_growth_height * (1.0 - exp(-inside / 5.0)) if inside > 0.0 else 0.0)


## How far the map's real hills stand up at a map position. Must match hill_rise() in ground_height.gdshaderinc.
func _hill_rise(x: float, y: float) -> float:
	if _hills_img == null:
		return 0.0
	var w := _hills_img.get_width()
	var h := _hills_img.get_height()
	var fx := clampf((x - _map_rect.position.x) / _map_rect.size.x, 0.0, 1.0) * w - 0.5
	var fy := clampf((y - _map_rect.position.y) / _map_rect.size.y, 0.0, 1.0) * h - 0.5
	var x0 := clampi(floori(fx), 0, w - 1)
	var y0 := clampi(floori(fy), 0, h - 1)
	var x1 := mini(x0 + 1, w - 1)
	var y1 := mini(y0 + 1, h - 1)
	var tx := clampf(fx - x0, 0.0, 1.0)
	var ty := clampf(fy - y0, 0.0, 1.0)
	var top := lerpf(_hills_img.get_pixel(x0, y0).r, _hills_img.get_pixel(x1, y0).r, tx)
	var bottom := lerpf(_hills_img.get_pixel(x0, y1).r, _hills_img.get_pixel(x1, y1).r, tx)
	return lerpf(top, bottom, ty) * HILL_HEIGHT


## The rift's shapes at a ground position. Must match rift_f(), rift_wall(), rift_slab() and
## rift_rise() in ground_height.gdshaderinc.
static func _rift_f(x: float, y: float) -> float:
	return sin(x * 0.047 + 0.6) * sin(y * 0.039 + 1.1) + 0.55 * sin((x * 0.8 + y) * 0.061 + 2.3) + 0.45 * sin((x - y * 0.7) * 0.083)


static func _rift_wall(x: float, y: float) -> float:
	return smoothstep(30.0, 56.0, absf(x + sin(y * 0.017) * 7.0) + sin(y * 0.13) * 3.0 + sin(y * 0.37 + x * 0.21) * 1.5)


static func _rift_rise(x: float, y: float) -> float:
	var wall := _rift_wall(x, y)
	var slab := smoothstep(0.6, 0.72, _rift_f(x, y)) * (1.0 - smoothstep(0.0, 0.25, wall))
	return slab * (2.6 + 0.5 * sin(x * 0.11 + y * 0.07)) + wall * wall * 18.0


## What stands in the rift: spikes on the slabs of crust, needles of rock on the walls, and
## fountains of fire out in the open lava.
func _setup_rift(look: Dictionary) -> void:
	var key := "%d,%d" % [int(_offset.x), int(_offset.y)]
	if not _rift_meshes.has(key):
		_rift_meshes[key] = _rift_world_meshes()
	var rock_mat := ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/hell_building.gdshader")
	rock_mat.set_shader_parameter("brightness", float(look.get("brightness", 0.55)))
	if look.has("vein_color"):
		var vc: Array = look["vein_color"]
		rock_mat.set_shader_parameter("fire", Color(vc[0], vc[1], vc[2]))
	_put_under_clouds(rock_mat, look)
	apply_ground_shape(rock_mat)
	var flame_mat := ShaderMaterial.new()
	flame_mat.shader = load("res://shaders/flame.gdshader")
	_growth_node = Node3D.new()
	add_child(_growth_node)
	for pair: Array in _rift_meshes[key]:
		for n in 2:
			if pair[n] == null:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = pair[n]
			mi.material_override = rock_mat if n == 0 else flame_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_growth_node.add_child(mi)


func _rift_world_meshes() -> Array:
	const PLOT := 11.0
	var rocks := {}
	var fires := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 1414
	var y := _offset.y + 260.0
	var far := _offset.y - 7000.0
	while y > far:
		y -= PLOT
		var x := -84.0
		while x < 84.0:
			x += PLOT
			var px := x + rng.randf_range(-3.0, 3.0) + _offset.x
			var py := y + rng.randf_range(-3.0, 3.0)
			var f := _rift_f(px, py)
			var wall := _rift_wall(px, py)
			var pick := rng.randf()
			var at := Vector3(px, GROUND_Y + _rift_rise(px, py) - 0.3, py)
			if wall > 0.3:
				if pick < 0.3:
					# A needle of rock on the wall, leaning out over the sea.
					var lean := Vector2(-signf(px - _offset.x), 0.0) * rng.randf_range(0.1, 0.5)
					_hell_cone(_hell_band(rocks, py), at, rng.randf_range(1.0, 2.2), 0.0, rng.randf_range(4.0, 10.0), 5,
							Color(0.1, 0.082, 0.078) * rng.randf_range(0.8, 1.2), 0.0, lean)
			elif f > 0.8:
				if pick < 0.3:
					_hell_spikes(_hell_band(rocks, py), at, rng, 12.0, pick < 0.08)
			elif f < 0.3 and wall < 0.02 and pick > 0.988:
				# A fountain of fire out in the open lava.
				var d := _flame_band(fires, py)
				var spread := rng.randf_range(2.8, 4.6)
				for k in rng.randi_range(28, 46):
					var a := rng.randf() * TAU
					var out_ := sqrt(rng.randf()) * spread
					_add_flame(d, Vector3(px + cos(a) * out_, GROUND_Y, py + sin(a) * out_), rng.randf_range(0.8, 1.7),
							rng.randf_range(2.6, 6.0) * (1.0 - 0.45 * out_ / spread), rng.randf())
	var out := []
	var all_bands := {}
	for band: int in rocks:
		all_bands[band] = true
	for band: int in fires:
		all_bands[band] = true
	for band: int in all_bands:
		var rock_mesh: ArrayMesh = null
		var fire_mesh: ArrayMesh = null
		if rocks.has(band) and not (rocks[band]["i"] as PackedInt32Array).is_empty():
			var bd: Dictionary = rocks[band]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = bd["v"]
			arrays[Mesh.ARRAY_NORMAL] = bd["n"]
			arrays[Mesh.ARRAY_COLOR] = bd["c"]
			arrays[Mesh.ARRAY_TEX_UV] = bd["uv"]
			arrays[Mesh.ARRAY_INDEX] = bd["i"]
			rock_mesh = ArrayMesh.new()
			rock_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if fires.has(band) and not (fires[band]["i"] as PackedInt32Array).is_empty():
			var fd: Dictionary = fires[band]
			var fa := []
			fa.resize(Mesh.ARRAY_MAX)
			fa[Mesh.ARRAY_VERTEX] = fd["v"]
			fa[Mesh.ARRAY_COLOR] = fd["c"]
			fa[Mesh.ARRAY_TEX_UV] = fd["uv"]
			fa[Mesh.ARRAY_INDEX] = fd["i"]
			fire_mesh = ArrayMesh.new()
			fire_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fa)
		out.append([rock_mesh, fire_mesh])
	return out


## The Throne World's land at a ground position, on the scale where lava lies at HELL_LAVA.
## Must match hell_h() in ground_height.gdshaderinc.
const HELL_LAVA := -0.25
static func _hell_h(x: float, y: float) -> float:
	var broad := sin(x * 0.021 + 1.7) * sin(y * 0.017 + 0.4)
	var cross := sin((x + y) * 0.033 + 2.1) * 0.5 + sin((x - y * 1.3) * 0.027) * 0.5
	var crag := 1.0 - absf(sin(x * 0.045 + sin(y * 0.031) * 1.5))
	return broad * 0.9 + cross * 0.6 + crag * crag * 0.7


## How far that land stands above the lava. Must match hell_rise() in ground_height.gdshaderinc.
static func _hell_rise(x: float, y: float) -> float:
	return minf(pow(maxf(_hell_h(x, y) - HELL_LAVA, 0.0), 1.3) * 5.5, 13.0)


## The Throne World's own buildings and spires, standing on its rock.
func _setup_hell(look: Dictionary) -> void:
	var key := "%d,%d" % [int(_offset.x), int(_offset.y)]
	if not _hell_meshes.has(key):
		_hell_meshes[key] = _hell_world_meshes()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hell_building.gdshader")
	mat.set_shader_parameter("brightness", float(look.get("brightness", 0.5)))
	if look.has("light_tint"):
		var lt: Array = look["light_tint"]
		mat.set_shader_parameter("light_tint", Color(lt[0], lt[1], lt[2]))
	if look.has("vein_color"):
		var vc: Array = look["vein_color"]
		mat.set_shader_parameter("fire", Color(vc[0], vc[1], vc[2]))
	_put_under_clouds(mat, look)
	apply_ground_shape(mat)
	_growth_node = Node3D.new()
	add_child(_growth_node)
	for mesh: ArrayMesh in _hell_meshes[key]:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_growth_node.add_child(mi)


## Places and builds them: the land is cut into plots; a plot on dry rock may hold a horned tower,
## a stepped altar with a molten top, a cluster of obsidian spikes or a bare rock needle. They
## gather in strongholds (a slow pattern decides where) with wasteland between.
func _hell_world_meshes() -> Array:
	const PLOT := 13.0
	var bands := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 6660
	var y := _offset.y + 260.0
	var far := _offset.y - 9200.0
	while y > far:
		y -= PLOT
		var x := -84.0
		while x < 84.0:
			x += PLOT
			var px := x + rng.randf_range(-3.5, 3.5) + _offset.x
			var py := y + rng.randf_range(-3.5, 3.5)
			var h := _hell_h(px, py)
			var pick := rng.randf()
			if h < HELL_LAVA + 0.22:
				continue                                  # lava, or its very shore
			var ground := GROUND_Y + _hell_rise(px, py) - 0.3
			var hold := sin(px * 0.013 + 0.7) * sin(py * 0.009 + 1.9) + sin((px - py) * 0.006) * 0.5      # > 0.25: a stronghold
			var room := 21.0 - _hell_rise(px, py)           # how tall a thing may be here and stay below the ships
			var d := _hell_band(bands, py)
			var at := Vector3(px, ground, py)
			if hold > 0.25 and pick < 0.2:
				_hell_tower(d, at, rng, room)
			elif hold > 0.25 and pick < 0.34:
				_hell_altar(d, at, rng)
			elif (hold > 0.1 and pick < 0.62) or pick > 0.93:
				_hell_spikes(d, at, rng, room, hold > 0.1)
			elif pick > 0.72:
				# A bare needle of rock.
				_hell_cone(d, at, rng.randf_range(0.9, 1.9), 0.0, minf(rng.randf_range(4.0, 11.0), room), 5,
						Color(0.11, 0.09, 0.085), 0.0, Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2)))
	var out := []
	for band: int in bands:
		var bd: Dictionary = bands[band]
		if (bd["i"] as PackedInt32Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = bd["v"]
		arrays[Mesh.ARRAY_NORMAL] = bd["n"]
		arrays[Mesh.ARRAY_COLOR] = bd["c"]
		arrays[Mesh.ARRAY_TEX_UV] = bd["uv"]
		arrays[Mesh.ARRAY_INDEX] = bd["i"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.append(mesh)
	return out


func _hell_band(bands: Dictionary, y: float) -> Dictionary:
	var band := floori(y / BAND)
	if not bands.has(band):
		bands[band] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(), "i": PackedInt32Array()}
	return bands[band]


## A tapering many-sided post standing on `at`: `bottom` and `top` are its radii (top 0 makes a
## spike), `lean` tilts its top sideways by that share of its height. `kind` is the shader's code
## for the piece (0 rock, 0.5 building, 1 molten). With `cap` its top is closed with a flat lid of kind `cap_kind`.
func _hell_cone(d: Dictionary, at: Vector3, bottom: float, top: float, height: float, sides: int, shade: Color, kind: float,
		lean: Vector2 = Vector2.ZERO, cap: bool = false, cap_kind: float = 0.0) -> void:
	var v: PackedVector3Array = d["v"]
	var nr: PackedVector3Array = d["n"]
	var col: PackedColorArray = d["c"]
	var uv: PackedVector2Array = d["uv"]
	var idx: PackedInt32Array = d["i"]
	var c := shade.srgb_to_linear()
	c.a = kind
	var first := v.size()
	var off := Vector3(lean.x * height, height, lean.y * height)
	var slope := (bottom - top) / maxf(height, 0.01)
	for q in sides + 1:
		var a := TAU * q / sides
		var out := Vector3(cos(a), 0.0, sin(a))
		v.append(at + out * bottom)
		v.append(at + off + out * top)
		var n := (out + Vector3(0.0, slope, 0.0)).normalized()
		nr.append(n)
		nr.append(n)
		col.append(c)
		col.append(c)
		uv.append(Vector2(float(q) / sides, 0.0))
		uv.append(Vector2(float(q) / sides, 1.0))
	for q in sides:
		var a0 := first + q * 2
		idx.append_array([a0, a0 + 1, a0 + 2, a0 + 2, a0 + 1, a0 + 3])
	if cap and top > 0.01:
		var lid := shade.srgb_to_linear()
		lid.a = cap_kind
		var centre := v.size()
		v.append(at + off)
		nr.append(Vector3.UP)
		col.append(lid)
		uv.append(Vector2(0.5, 1.0))
		for q in sides:
			var a := TAU * q / sides
			v.append(at + off + Vector3(cos(a), 0.0, sin(a)) * top)
			nr.append(Vector3.UP)
			col.append(lid)
			uv.append(Vector2(float(q) / sides, 1.0))
		for q in sides:
			idx.append_array([centre, centre + 1 + q, centre + 1 + (q + 1) % sides])
	d["v"] = v
	d["n"] = nr
	d["c"] = col
	d["uv"] = uv
	d["i"] = idx


## A black tower: a tapering shaft with slits of fire in it, a ring of teeth round its top with
## fire in the crown, and two great horns curving out and up.
func _hell_tower(d: Dictionary, at: Vector3, rng: RandomNumberGenerator, room: float) -> void:
	var stone := Color(0.1, 0.075, 0.075) * rng.randf_range(0.8, 1.2)
	var wide := rng.randf_range(2.7, 4.0)
	var tall := minf(rng.randf_range(8.0, 14.0), room - 3.0)
	if tall < 4.0:
		return
	_hell_cone(d, at, wide * 1.35, wide * 1.1, tall * 0.18, 8, stone * 0.9, 0.0)                       # the foot
	_hell_cone(d, at + Vector3(0.0, tall * 0.18, 0.0), wide, wide * 0.72, tall * 0.82, 8, stone, 0.5, Vector2.ZERO, true, 1.0)
	var top := at + Vector3(0.0, tall, 0.0)
	for k in 8:
		var a := TAU * k / 8.0
		_hell_cone(d, top + Vector3(cos(a), 0.0, sin(a)) * wide * 0.66, 0.34, 0.0, 1.5, 4, stone * 1.1, 0.0, Vector2(cos(a), sin(a)) * 0.25)
	# The horns: each in two pieces, out and then up, so that it curves.
	var turn := rng.randf() * TAU
	for side: float in [0.0, PI]:
		var a := turn + side
		var out := Vector2(cos(a), sin(a))
		var root := at + Vector3(out.x * wide * 0.7, tall * 0.72, out.y * wide * 0.7)
		_hell_cone(d, root, 0.75, 0.5, 2.2, 5, stone * 1.25, 0.0, out * 1.1)
		_hell_cone(d, root + Vector3(out.x * 2.42, 2.2, out.y * 2.42), 0.5, 0.0, 3.0, 5, stone * 1.35, 0.0, out * 0.3)


## A stepped altar: square tiers, each smaller than the one below, with a molten pool on top.
func _hell_altar(d: Dictionary, at: Vector3, rng: RandomNumberGenerator) -> void:
	var stone := Color(0.115, 0.085, 0.08) * rng.randf_range(0.85, 1.15)
	var size := rng.randf_range(5.4, 7.6)
	var tiers := rng.randi_range(3, 4)
	var step_h := rng.randf_range(0.9, 1.3)
	var turn := Vector3(0.0, 0.0, 0.0)
	var base := at
	for k in tiers:
		var r0 := size * (1.0 - float(k) / (tiers + 0.6))
		var r1 := r0 * 0.9
		var last := k == tiers - 1
		_hell_cone(d, base, r0, r1, step_h, 4, stone * (1.0 + 0.08 * k), 0.5 if k == 0 else 0.0, Vector2.ZERO, true, 1.0 if last else 0.0)
		base += Vector3(0.0, step_h, 0.0)
	# A spike at each corner of the lowest tier.
	for k in 4:
		var a := TAU * (k + 0.0) / 4.0
		_hell_cone(d, at + Vector3(cos(a), 0.0, sin(a)) * size * 0.98, 0.45, 0.0, step_h * tiers + 1.6, 4, stone * 1.2, 0.0)


## A cluster of obsidian spikes thrusting out of the rock at all angles; in a stronghold they are
## worked, with fire in them.
func _hell_spikes(d: Dictionary, at: Vector3, rng: RandomNumberGenerator, room: float, worked: bool) -> void:
	var glass := Color(0.07, 0.06, 0.085) * rng.randf_range(0.8, 1.3)
	for k in rng.randi_range(3, 7):
		var a := rng.randf() * TAU
		var out := rng.randf_range(0.0, 2.6)
		var tall := minf(rng.randf_range(3.0, 12.0) * (1.0 - out * 0.2), room)
		if tall < 1.5:
			continue
		var foot := at + Vector3(cos(a) * out, 0.0, sin(a) * out)
		_hell_cone(d, foot, rng.randf_range(0.5, 1.1), 0.0, tall, 5, glass, 0.5 if (worked and k == 0) else 0.0,
				Vector2(cos(a), sin(a)) * rng.randf_range(0.05, 0.4))


## The height of the hive's floor at a ground position. Must match hive_rise() in ground_height.gdshaderinc.
static func _hive_rise(x: float, y: float) -> float:
	var rib := 0.5 + 0.5 * sin(y * 0.35 + sin(x * 0.08) * 3.0)
	rib = rib * rib * rib
	var wall := smoothstep(22.0, 50.0, absf(x + sin(y * 0.02) * 6.0))
	var swell := sin(x * 0.045 + 1.3) * sin(y * 0.031 + 0.4) + 0.6 * sin((x - y) * 0.017)
	return rib * 3.2 + wall * wall * 17.0 + (swell * 0.5 + 0.8) * 2.6 * (1.0 - wall)


## Pods and tendrils for the inside of the hive, made up here: clusters of pods on the floor and
## up the walls, each sending tendrils out, and long cords running the length of the passage.
func _hive_growth() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var sites := []
	var tendrils := []
	var y := _offset.y + 240.0
	var far := _offset.y - 7000.0
	while y > far:
		y -= rng.randf_range(38.0, 80.0)
		var on_wall := rng.randf() > 0.6
		var x := (rng.randf_range(36.0, 52.0) * (1.0 if rng.randf() > 0.5 else -1.0)) if on_wall else rng.randf_range(-36.0, 36.0)
		x -= sin(y * 0.02) * 6.0                         # the passage sways; stay with it
		var r := rng.randf_range(7.0, 16.0)
		sites.append([x + _offset.x, y, r])
		for k in rng.randi_range(4, 7):
			var a := rng.randf() * TAU
			var p := Vector2(x + _offset.x + cos(a) * r * 0.5, y + sin(a) * r * 0.5)
			var w0 := rng.randf_range(0.7, 1.5)
			var reach := r * rng.randf_range(2.0, 4.5)
			var line := []
			var gone := 0.0
			while gone < reach:
				line.append_array([p.x, p.y, w0 * (1.0 - gone / reach) * 0.9 + 0.14])
				a += rng.randfn(0.0, 0.25)
				p += Vector2(cos(a), sin(a)) * 2.0
				gone += 2.0
			tendrils.append(line)
	# The long cords: they run with the passage, wandering from side to side.
	for cord in 7:
		var cy := _offset.y + 240.0
		var cx := rng.randf_range(-40.0, 40.0)
		var phase := rng.randf() * TAU
		var thick := rng.randf_range(0.9, 1.9)
		var line := []
		while cy > far:
			var sway := sin(cy * 0.013 + phase) * 9.0 + sin(cy * 0.047 + phase * 2.0) * 2.5
			line.append_array([cx + sway - sin(cy * 0.02) * 6.0 + _offset.x, cy, thick * (0.8 + 0.2 * sin(cy * 0.09 + phase))])
			cy -= 2.5
			if line.size() > 3 * 320:
				tendrils.append(line)
				line = line.slice(line.size() - 3)       # carry on from the same point in a new piece
		tendrils.append(line)
	return {"level": 0.9, "sites": sites, "tendrils": tendrils}


## The growth's solid parts: a tube along every tendril and pods on every site.
func _setup_growth(look: Dictionary, stage_map: Dictionary) -> void:
	if _fire:
		_setup_flames(stage_map)
		return
	var made: Array
	if _hive:
		var key := "%d,%d" % [int(_offset.x), int(_offset.y)]
		if not _hive_meshes.has(key):
			_hive_meshes[key] = _growth_meshes(_hive_growth())
		made = _hive_meshes[key]
	else:
		var growth_key := "growth_meshes" + ("_hills" if _hills_img != null else "")
		if not stage_map.has(growth_key):
			stage_map[growth_key] = _growth_meshes(stage_map["growth"])
		made = stage_map[growth_key]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/growth.gdshader")
	mat.set_shader_parameter("brightness", float(look.get("brightness", 0.62)))
	if look.has("light_tint"):
		var lt: Array = look["light_tint"]
		mat.set_shader_parameter("light_tint", Color(lt[0], lt[1], lt[2]))
	if look.has("vein_color"):
		var vc: Array = look["vein_color"]
		mat.set_shader_parameter("vein", Color(vc[0], vc[1], vc[2]))
	mat.set_shader_parameter("vein_glow", maxf(float(look.get("vein_glow", 1.0)), 1.6))
	_put_under_clouds(mat, look)
	# Where the growth has nearly everything it fills the screen: its smaller marks are left out there.
	if not _hive and float((stage_map.get("growth", {}) as Dictionary).get("level", 0.0)) > 0.7:
		mat.set_shader_parameter("fine_skin", 0.0)
	_growth_node = Node3D.new()
	add_child(_growth_node)
	for mesh: ArrayMesh in made:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_growth_node.add_child(mi)


## Heat shimmer over lava ("Heat shimmer" in the options): the ground, the trees and the
## buildings waver together. It can be switched while a stage is running.
func set_full_shimmer(on: bool) -> void:
	_want_shimmer = on
	for mat: ShaderMaterial in _shimmering:
		mat.set_shader_parameter("heat_shimmer", 1.0 if (on and (_fire or _hell or _rift)) else 0.0)


## Fire along the rifts and the lava flows of a burning world: flames standing at their edges.
func _setup_flames(stage_map: Dictionary) -> void:
	var flame_key := "flame_meshes" + ("_hills" if _hills_img != null else "")
	if not stage_map.has(flame_key):
		stage_map[flame_key] = _flame_meshes(stage_map["growth"])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/flame.gdshader")
	_growth_node = Node3D.new()
	add_child(_growth_node)
	for mesh: ArrayMesh in stage_map[flame_key]:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_growth_node.add_child(mi)


func _flame_meshes(growth: Dictionary) -> Array:
	var bands := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 613
	# A few rifts throw up a fountain of fire: a tight crowd of flames at their heart. (Lone
	# flames dotted along every rift and flow looked like bobbing lights and were taken out.)
	for site: Array in growth.get("sites", []):
		if rng.randf() > 0.4:
			continue
		var x := float(site[0])
		var y := float(site[1])
		var spread := rng.randf_range(2.6, 4.4)
		for k in rng.randi_range(26, 44):
			var a := rng.randf() * TAU
			var out_ := sqrt(rng.randf()) * spread
			var px := x + cos(a) * out_
			var py := y + sin(a) * out_
			# Tallest in the middle of the fountain.
			var tall := rng.randf_range(2.4, 5.4) * (1.0 - 0.45 * out_ / spread)
			_add_flame(_flame_band(bands, py), Vector3(px, GROUND_Y + _hill_rise(px, py), py), rng.randf_range(0.8, 1.7), tall, rng.randf())
	var out := []
	for band: int in bands:
		var d: Dictionary = bands[band]
		if (d["i"] as PackedInt32Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = d["v"]
		arrays[Mesh.ARRAY_COLOR] = d["c"]
		arrays[Mesh.ARRAY_TEX_UV] = d["uv"]
		arrays[Mesh.ARRAY_INDEX] = d["i"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.append(mesh)
	return out


func _flame_band(bands: Dictionary, y: float) -> Dictionary:
	var band := floori(y / BAND)
	if not bands.has(band):
		bands[band] = {"v": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(), "i": PackedInt32Array()}
	return bands[band]


## One flame: a teardrop standing on `at`, widest low down and drawn out to a point.
func _add_flame(d: Dictionary, at: Vector3, radius: float, height: float, seed: float) -> void:
	const AROUND := 9
	const LEVELS: Array[float] = [0.0, 0.22, 0.5, 0.78]
	const WIDTH: Array[float] = [0.55, 1.0, 0.72, 0.36]
	var v: PackedVector3Array = d["v"]
	var col: PackedColorArray = d["c"]
	var uv: PackedVector2Array = d["uv"]
	var idx: PackedInt32Array = d["i"]
	var first := v.size()
	var c := Color(radius, 0.0, 0.0, seed)             # red: how far it sways; alpha: its own timing
	for level in LEVELS.size():
		for q in AROUND:
			var a := TAU * (q + 0.5 * (level % 2)) / AROUND
			v.append(at + Vector3(cos(a) * radius * WIDTH[level], height * LEVELS[level], sin(a) * radius * WIDTH[level]))
			col.append(c)
			uv.append(Vector2(0.0, LEVELS[level]))
	v.append(at + Vector3(0.0, height, 0.0))
	col.append(c)
	uv.append(Vector2(0.0, 1.0))
	for level in LEVELS.size() - 1:
		for q in AROUND:
			var a0 := first + level * AROUND + q
			var a1 := first + level * AROUND + (q + 1) % AROUND
			idx.append_array([a0, a0 + AROUND, a1, a1, a0 + AROUND, a1 + AROUND])
	var tip := v.size() - 1
	for q in AROUND:
		idx.append_array([first + (LEVELS.size() - 1) * AROUND + q, tip, first + (LEVELS.size() - 1) * AROUND + (q + 1) % AROUND])
	# Seen from above a hollow shape is only a ring of light, so the foot is closed with a disc
	# (the white-hot heart of the fire) and a second disc higher up fills the body.
	for lift: float in [0.04, 0.3]:
		var centre := v.size()
		v.append(at + Vector3(0.0, height * lift, 0.0))
		col.append(c)
		uv.append(Vector2(0.0, lift))
		for q in AROUND:
			var a := TAU * q / AROUND
			v.append(at + Vector3(cos(a) * radius * 0.85, height * lift, sin(a) * radius * 0.85))
			col.append(c)
			uv.append(Vector2(0.0, lift + 0.35))
		for q in AROUND:
			idx.append_array([centre, centre + 1 + q, centre + 1 + (q + 1) % AROUND])
	d["v"] = v
	d["c"] = col
	d["uv"] = uv
	d["i"] = idx


func _growth_meshes(growth: Dictionary) -> Array:
	var level := float(growth.get("level", 0.1))
	var bands := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 977
	for t: Array in growth.get("tendrils", []):
		if t.size() < 9:
			continue
		_add_tendril(_growth_band(bands, float(t[1])), t, rng)
	for site: Array in growth.get("sites", []):
		var d := _growth_band(bands, float(site[1]))
		var x := float(site[0])
		var y := float(site[1])
		var r := float(site[2])
		# One great bloom in the middle, and pods crowding the mound round it.
		_add_pod(d, Vector3(x, GROUND_Y + _growth_rise(x, y) + r * 0.05, y), r * 0.2, 0.75, TISSUE[0] * 1.15, 1.0)
		for k in clampi(int(r * r * 0.3), 10, 220):
			var a := rng.randf() * TAU
			var out := sqrt(rng.randf()) * r * 1.05
			var px := x + cos(a) * out
			var py := y + sin(a) * out
			if (not _hive and (_growth_at(px, py).r - 0.5) * 32.0 < 1.2) or out < r * 0.24:
				continue
			var size := (0.55 + rng.randf() * rng.randf() * 2.6) * (0.85 + level * 0.6)
			var shade := TISSUE[rng.randi() % TISSUE.size()] * (0.75 + rng.randf() * 0.5)
			_add_pod(d, Vector3(px, GROUND_Y + _growth_rise(px, py) + size * 0.2, py), size, 0.7 + rng.randf() * 0.5, shade, 1.0 if rng.randf() > 0.78 else 0.12)
	var out_meshes := []
	for band: int in bands:
		var d: Dictionary = bands[band]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = d["v"]
		arrays[Mesh.ARRAY_NORMAL] = d["n"]
		arrays[Mesh.ARRAY_COLOR] = d["c"]
		arrays[Mesh.ARRAY_TEX_UV] = d["uv"]
		arrays[Mesh.ARRAY_INDEX] = d["i"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out_meshes.append(mesh)
	return out_meshes


func _growth_band(bands: Dictionary, y: float) -> Dictionary:
	var band := floori(y / BAND)
	if not bands.has(band):
		bands[band] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(), "i": PackedInt32Array()}
	return bands[band]


## A tendril: [x, y, half width, ...] along its length. A low arched tube on the ground, tapering.
func _add_tendril(d: Dictionary, t: Array, rng: RandomNumberGenerator) -> void:
	const ACROSS := 5
	var v: PackedVector3Array = d["v"]
	var nr: PackedVector3Array = d["n"]
	var col: PackedColorArray = d["c"]
	var uv: PackedVector2Array = d["uv"]
	var idx: PackedInt32Array = d["i"]
	var count := t.size() / 3
	var shade := (TISSUE[rng.randi() % TISSUE.size()] * (0.8 + rng.randf() * 0.4)).srgb_to_linear()
	shade.a = 0.55 + rng.randf() * 0.45
	var along := 0.0
	var first := v.size()
	for k in count:
		var p := Vector2(t[k * 3], t[k * 3 + 1])
		var w := float(t[k * 3 + 2])
		var a := Vector2(t[maxi(k - 1, 0) * 3], t[maxi(k - 1, 0) * 3 + 1])
		var b := Vector2(t[mini(k + 1, count - 1) * 3], t[mini(k + 1, count - 1) * 3 + 1])
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		if k > 0:
			along += p.distance_to(Vector2(t[(k - 1) * 3], t[(k - 1) * 3 + 1]))
		var base := GROUND_Y + _growth_rise(p.x, p.y) - 0.04
		if _hive:
			# The hive's floor is drawn with a coarser mesh than its ribs are fine, so a cord laid
			# exactly on the true floor dips under the drawn one. Lay it on the highest point nearby.
			base = GROUND_Y + 0.25 + maxf(maxf(_hive_rise(p.x - GRID * 0.5, p.y), _hive_rise(p.x + GRID * 0.5, p.y)),
					maxf(maxf(_hive_rise(p.x, p.y - GRID * 0.5), _hive_rise(p.x, p.y + GRID * 0.5)), _hive_rise(p.x, p.y)))
		for q in ACROSS:
			var phi := PI * q / (ACROSS - 1)
			var cx := cos(phi)
			var sy := sin(phi)
			v.append(Vector3(p.x + side.x * cx * w, base + sy * w * 0.8, p.y + side.y * cx * w))
			nr.append(Vector3(side.x * cx, sy, side.y * cx).normalized())
			col.append(shade)
			uv.append(Vector2(along, sy))
		if k > 0:
			var r0 := first + (k - 1) * ACROSS
			var r1 := first + k * ACROSS
			for q in ACROSS - 1:
				idx.append_array([r0 + q, r1 + q, r0 + q + 1, r0 + q + 1, r1 + q, r1 + q + 1])
	d["v"] = v
	d["n"] = nr
	d["c"] = col
	d["uv"] = uv
	d["i"] = idx


## A pod: a squat ball half sunk in the mound. `glow` 1 makes its crown light up.
func _add_pod(d: Dictionary, at: Vector3, radius: float, tall: float, shade: Color, glow: float) -> void:
	# Big ones are rounder; the many small ones stay cheap.
	var AROUND := 16 if radius > 2.4 else (10 if radius > 1.2 else 7)
	var UP := 6 if radius > 2.4 else 4
	var v: PackedVector3Array = d["v"]
	var nr: PackedVector3Array = d["n"]
	var col: PackedColorArray = d["c"]
	var uv: PackedVector2Array = d["uv"]
	var idx: PackedInt32Array = d["i"]
	var c := shade.srgb_to_linear()
	c.a = glow
	var first := v.size()
	for ring in UP + 1:
		var lat := PI * 0.5 * ring / UP - 0.25 * (1.0 - float(ring) / UP)        # from a little below the middle to the top
		for q in AROUND:
			var a := TAU * q / AROUND
			var n := Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat))
			v.append(at + Vector3(n.x * radius, n.y * radius * tall, n.z * radius))
			nr.append(n)
			col.append(c)
			uv.append(Vector2(0.0, float(ring) / UP))
	for ring in UP:
		for q in AROUND:
			var a0 := first + ring * AROUND + q
			var a1 := first + ring * AROUND + (q + 1) % AROUND
			idx.append_array([a0, a0 + AROUND, a1, a1, a0 + AROUND, a1 + AROUND])
	d["v"] = v
	d["n"] = nr
	d["c"] = col
	d["uv"] = uv
	d["i"] = idx


## Buildings with their real outlines, for a map that lists them. They replace the stand-in boxes.
func _setup_real_buildings(config: Dictionary, look: Dictionary, stage_map: Dictionary) -> void:
	_map_roofs = stage_map.get("roofs_img")
	# The meshes are made once and kept with the map, so restarting the stage costs nothing.
	var building_key := "building_meshes" + ("_hills" if _hills_img != null else "")
	if not stage_map.has(building_key):
		stage_map[building_key] = _real_building_meshes(stage_map["buildings"])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/real_building.gdshader")
	_put_under_clouds(mat, look)
	apply_ground_shape(mat)
	mat.set_shader_parameter("lit_fraction", float(look.get("window_lit", 0.0)) if look.has("street_light") else 0.0)
	if look.has("window_color"):
		var wc: Array = look["window_color"]
		mat.set_shader_parameter("window_light", Color(wc[0], wc[1], wc[2]))
	mat.set_shader_parameter("brightness", float(look.get("brightness", 0.62)))
	if look.has("light_tint"):
		var lt: Array = look["light_tint"]
		mat.set_shader_parameter("light_tint", Color(lt[0], lt[1], lt[2]))
	var shadow_mat := ShaderMaterial.new()
	shadow_mat.shader = load("res://shaders/flat_shadow.gdshader")
	_real_node = Node3D.new()
	add_child(_real_node)
	apply_ground_shape(shadow_mat)
	shadow_mat.set_shader_parameter("map_offset", _offset)
	_lifted.append(shadow_mat)
	for pair: Array in stage_map[building_key]:
		for n in 2:
			if pair[n] == null or (n == 1 and not bool(config.get("shadows", true))):
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = pair[n]
			mi.material_override = mat if n == 0 else shadow_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_real_node.add_child(mi)
	_ground_mat.set_shader_parameter("real_buildings", 1.0)
	# Famous places get the game's own models, standing where the real ones do.
	var maker := Landmarks.new()
	maker.brightness = float(look.get("brightness", 0.62))
	if look.has("light_tint"):
		var lt2: Array = look["light_tint"]
		maker.light_tint = Color(lt2[0], lt2[1], lt2[2])
	maker.dusk = float(look.get("window_lit", 0.0)) if look.has("street_light") else 0.0
	_turning.clear()
	for mark: Dictionary in stage_map.get("landmarks", []):
		var model := maker.build(String(mark.get("kind", "")), float(mark.get("length", 0.0)), float(mark.get("width", 0.0)))
		if model == null:
			continue
		model.position = Vector3(float(mark["x"]), GROUND_Y + _hill_rise(float(mark["x"]), float(mark["y"])), float(mark["y"]))
		model.rotation.y = -float(mark.get("angle", 0.0))
		_real_node.add_child(model)
		var wheel := model.get_node_or_null("Turning") as Node3D
		if wheel != null:
			_turning.append(wheel)
	for lm_mat in maker.materials:
		_put_under_clouds(lm_mat, look)


## One pair of meshes (buildings, their shadows) for each stretch of the stage. Each building is
## [flat roof?, height, ridge angle, centre x, centre y, half its short side, corner x, y, ...],
## corners in order, anticlockwise, in map units.
func _real_building_meshes(buildings: Array) -> Array:
	var bands := {}
	for b: Array in buildings:
		if b.size() < 12:
			continue
		var band := floori(float(b[4]) / BAND)
		if not bands.has(band):
			bands[band] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(),
					"uv2": PackedVector2Array(), "i": PackedInt32Array(), "sv": PackedVector3Array(), "si": PackedInt32Array()}
		_add_real_building(bands[band], b)
	var out := []
	for band: int in bands:
		var d: Dictionary = bands[band]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = d["v"]
		arrays[Mesh.ARRAY_NORMAL] = d["n"]
		arrays[Mesh.ARRAY_COLOR] = d["c"]
		arrays[Mesh.ARRAY_TEX_UV] = d["uv"]
		arrays[Mesh.ARRAY_TEX_UV2] = d["uv2"]
		arrays[Mesh.ARRAY_INDEX] = d["i"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var shadow: ArrayMesh = null
		if (d["si"] as PackedInt32Array).size() > 0:
			var sa := []
			sa.resize(Mesh.ARRAY_MAX)
			sa[Mesh.ARRAY_VERTEX] = d["sv"]
			sa[Mesh.ARRAY_INDEX] = d["si"]
			shadow = ArrayMesh.new()
			shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sa)
		out.append([mesh, shadow])
	return out


func _add_real_building(d: Dictionary, b: Array) -> void:
	var flat := int(b[0]) == 1
	var high := float(b[1])
	var axis := Vector2(cos(float(b[2])), sin(float(b[2])))
	var perp := Vector2(-axis.y, axis.x)
	var centre := Vector2(b[3], b[4])
	var half := maxf(float(b[5]), 0.05)
	var pts := PackedVector2Array()
	for k in range(6, b.size() - 1, 2):
		pts.append(Vector2(b[k], b[k + 1]))
	var n := pts.size()
	var ci := int(centre.x * 9.0)
	var cj := int(centre.y * 9.0)
	var seed := _cell_random(ci, cj, 31)
	var shade := 0.8 + 0.25 * _cell_random(ci, cj, 32)
	var roofs := FLAT_ROOFS if flat else TILE_ROOFS
	var walls := HALL_WALLS if flat else HOUSE_WALLS
	var roof_col := (roofs[int(_cell_random(ci, cj, 33) * (roofs.size() - 0.01))] * (shade * (1.0 if flat else 0.84))).srgb_to_linear()
	var wall_col := (walls[int(_cell_random(ci, cj, 34) * (walls.size() - 0.01))] * (0.78 * shade)).srgb_to_linear()
	roof_col.a = seed
	wall_col.a = seed
	var v: PackedVector3Array = d["v"]
	var nr: PackedVector3Array = d["n"]
	var col: PackedColorArray = d["c"]
	var uv: PackedVector2Array = d["uv"]
	var uv2: PackedVector2Array = d["uv2"]
	var idx: PackedInt32Array = d["i"]
	var caught := _growth_at(centre.x, centre.y)
	var y0 := GROUND_Y + _growth_rise(centre.x, centre.y) - (0.3 if caught.r > 0.5 else 0.0)
	var y1 := y0 + high
	var taken := maxf(caught.b * 0.7, smoothstep(0.45, 0.55, caught.r))
	if taken > 0.02:
		var rot := Color(0.014, 0.011, 0.01) if _fire else Color(0.05, 0.012, 0.055)
		roof_col = roof_col.lerp(Color(rot.r, rot.g, rot.b, roof_col.a), taken * 0.8)
		wall_col = wall_col.lerp(Color(rot.r, rot.g, rot.b, wall_col.a), taken * 0.7)
	# A plain four-cornered house gets a real pitched roof; other pitched roofs are drawn on a flat top.
	var gable := not flat and n == 4 and half > 0.3
	var first_short := 0
	var rise := 0.0
	if gable:
		rise = minf(half * 0.62, 0.95)
		if absf((pts[1] - pts[0]).normalized().dot(axis)) > absf((pts[2] - pts[1]).normalized().dot(axis)):
			first_short = 1
	# Walls.
	var along := 0.0
	for k in n:
		var a := pts[k]
		var c := pts[(k + 1) % n]
		var run := a.distance_to(c)
		if run < 0.001:
			continue
		var out := Vector3((c.y - a.y) / run, 0.0, -(c.x - a.x) / run)
		var base := v.size()
		v.append_array([Vector3(a.x, y0, a.y), Vector3(c.x, y0, c.y), Vector3(c.x, y1, c.y), Vector3(a.x, y1, a.y)])
		uv.append_array([Vector2(along, 0.0), Vector2(along + run, 0.0), Vector2(along + run, high), Vector2(along, high)])
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
		var count := 4
		if gable and (k == first_short or k == first_short + 2):
			# The triangle of wall under the end of the roof.
			var m := (a + c) * 0.5
			v.append(Vector3(m.x, y1 + rise, m.y))
			uv.append(Vector2(along + run * 0.5, high + rise))
			idx.append_array([base + 3, base + 2, base + 4])
			count = 5
		for q in count:
			nr.append(out)
			col.append(wall_col)
			uv2.append(Vector2.ZERO)
		along += run
	# Roof.
	if gable:
		var s := first_short
		var ridge_a := (pts[s] + pts[s + 1]) * 0.5
		var ridge_b := (pts[s + 2] + pts[(s + 3) % 4]) * 0.5
		for side: Array in [[pts[s + 1], pts[s + 2], ridge_b, ridge_a], [pts[(s + 3) % 4], pts[s], ridge_a, ridge_b]]:
			var e0: Vector2 = side[0]
			var e1: Vector2 = side[1]
			var r1: Vector2 = side[2]
			var r0: Vector2 = side[3]
			var p0 := Vector3(e0.x, y1, e0.y)
			var p1 := Vector3(e1.x, y1, e1.y)
			var p2 := Vector3(r1.x, y1 + rise, r1.y)
			var p3 := Vector3(r0.x, y1 + rise, r0.y)
			var up := (p1 - p0).cross(p3 - p0).normalized()
			if up.y < 0.0:
				up = -up
			var across := 1.0 if (e0 - centre).dot(perp) > 0.0 else -1.0
			var base := v.size()
			v.append_array([p0, p1, p2, p3])
			uv.append_array([Vector2(across, 0.0), Vector2(across, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0)])
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
			for q in 4:
				nr.append(up)
				col.append(roof_col)
				uv2.append(Vector2.ZERO)
	else:
		var tris := Geometry2D.triangulate_polygon(pts)
		var base := v.size()
		for p in pts:
			v.append(Vector3(p.x, y1, p.y))
			nr.append(Vector3.UP)
			col.append(roof_col)
			uv.append(Vector2(clampf((p - centre).dot(perp) / half, -1.0, 1.0), 1.0 if flat else 0.0))
			uv2.append(Vector2.ZERO if flat else perp)
		for t in tris:
			idx.append(base + t)
	# Shadow: everything the outline sweeps over as it is carried away from the sun to the ground.
	var top := high + rise * 0.5
	var reach := Vector2(top * 0.3, top * 0.44)
	var both := pts.duplicate()
	for p in pts:
		both.append(p + reach)
	var hull := Geometry2D.convex_hull(both)
	if hull.size() >= 4:
		var sv: PackedVector3Array = d["sv"]
		var si: PackedInt32Array = d["si"]
		var base := sv.size()
		for k in hull.size() - 1:
			sv.append(Vector3(hull[k].x, y0 + 0.07 + (0.3 if caught.r > 0.5 else 0.0), hull[k].y))
		for k in range(1, hull.size() - 2):
			si.append_array([base, base + k, base + k + 1])
		d["sv"] = sv
		d["si"] = si
	d["v"] = v
	d["n"] = nr
	d["c"] = col
	d["uv"] = uv
	d["uv2"] = uv2
	d["i"] = idx


## Trees for a stage with a map: woods, orchards, gardens and the odd tree in the open.
func _setup_trees(config: Dictionary, look: Dictionary, stage_map: Dictionary) -> void:
	_map_cover = stage_map.get("cover_img")
	_tree_mat = ShaderMaterial.new()
	_tree_mat.shader = load("res://shaders/tree.gdshader")
	_tree_mat.set_shader_parameter("brightness", float(look.get("brightness", 0.62)))
	if look.has("light_tint"):
		var lt: Array = look["light_tint"]
		_tree_mat.set_shader_parameter("light_tint", Color(lt[0], lt[1], lt[2]))
	_tree_mat.set_shader_parameter("map_offset", _offset)
	_tree_mat.set_shader_parameter("ground_level", GROUND_Y)
	_tree_mat.set_shader_parameter("cloud_cover", float(look.get("cloud_cover", 0.0)))
	if look.has("cloud_color"):
		var cc: Array = look["cloud_color"]
		_tree_mat.set_shader_parameter("cloud_color", Color(cc[0], cc[1], cc[2]))
	apply_ground_shape(_tree_mat)
	_tree_mat.set_shader_parameter("fire_trees", 1.0 if _fire else 0.0)
	if stage_map.has("colour_tex"):
		_tree_mat.set_shader_parameter("map_colour", stage_map["colour_tex"])
		_tree_mat.set_shader_parameter("use_colour_map", true)
	var mesh := _tree_mesh()
	mesh.surface_set_material(0, _tree_mat)
	var everywhere := AABB(Vector3(-1e6, -100, -1e6), Vector3(2e6, 200, 2e6))
	_tree_mm = MultiMesh.new()
	_tree_mm.transform_format = MultiMesh.TRANSFORM_3D
	_tree_mm.use_colors = true
	_tree_mm.mesh = mesh
	_tree_mm.instance_count = TREE_COLS * TREE_ROWS
	_tree_mm.custom_aabb = everywhere
	_tree_node = MultiMeshInstance3D.new()
	_tree_node.multimesh = _tree_mm
	_tree_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tree_node)
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	var shadow_mat := ShaderMaterial.new()
	shadow_mat.shader = load("res://shaders/tree_shadow.gdshader")
	apply_ground_shape(shadow_mat)
	shadow_mat.set_shader_parameter("map_offset", _offset)
	_lifted.append(shadow_mat)
	quad.material = shadow_mat
	_tree_shadow_mm = MultiMesh.new()
	_tree_shadow_mm.transform_format = MultiMesh.TRANSFORM_3D
	_tree_shadow_mm.mesh = quad
	_tree_shadow_mm.instance_count = TREE_COLS * TREE_ROWS
	_tree_shadow_mm.custom_aabb = everywhere
	_tree_shadow_node = MultiMeshInstance3D.new()
	_tree_shadow_node.multimesh = _tree_shadow_mm
	_tree_shadow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tree_shadow_node.visible = bool(config.get("shadows", true))
	add_child(_tree_shadow_node)
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	for i in TREE_COLS * TREE_ROWS:
		_tree_mm.set_instance_transform(i, hidden)
		_tree_shadow_mm.set_instance_transform(i, hidden)
	if _map_ground == null:
		# Islands: every place gets a tree and tree.gdshader keeps the ones that stand in a wood,
		# lifted onto the hills. Their shadows are left to the shading of the wood's floor.
		_tree_mat.set_shader_parameter("islands", 1.0)
		_tree_shadow_node.visible = false
	# The ground under real trees is the shaded floor of the wood, not a picture of treetops.
	_ground_mat.set_shader_parameter("trees_3d", 1.0)


## A crown as rings of points round the trunk. Each point holds its direction (x, z; the length
## varies to make the crown lumpy) and how far up it is (UV.x). tree.gdshader gives it its outline.
func _tree_mesh() -> ArrayMesh:
	const SIDES := 8
	const LEVELS: Array[float] = [0.0, 0.24, 0.5, 0.78]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for level in LEVELS.size():
		for sd in SIDES:
			var a := TAU * (sd + 0.5 * (level % 2)) / SIDES
			var reach := rng.randf_range(0.84, 1.16)
			verts.append(Vector3(cos(a) * reach, 0.0, sin(a) * reach))
			uvs.append(Vector2(LEVELS[level], 0.0))
	verts.append(Vector3.ZERO)
	uvs.append(Vector2(1.0, 0.0))
	var top := verts.size() - 1
	for level in LEVELS.size() - 1:
		for sd in SIDES:
			var a0 := level * SIDES + sd
			var a1 := level * SIDES + (sd + 1) % SIDES
			var b0 := a0 + SIDES
			var b1 := a1 + SIDES
			idx.append_array([a0, b0, a1, a1, b0, b1])
	for sd in SIDES:
		idx.append_array([(LEVELS.size() - 1) * SIDES + sd, top, (LEVELS.size() - 1) * SIDES + (sd + 1) % SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_tree_row(j: int) -> void:
	var slot := posmod(j, TREE_ROWS) * TREE_COLS
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	if _map_ground == null:
		for c in TREE_COLS:
			var i := c - TREE_COLS / 2
			var size := _cell_random(i, j, 22)
			var gx := (i + 0.5) * TREE_CELL + (_cell_random(i, j, 27) - 0.5) * TREE_CELL * 0.8
			var gz := (j + 0.5) * TREE_CELL + (_cell_random(i, j, 28) - 0.5) * TREE_CELL * 0.8
			var tone := 0.8 + 0.4 * _cell_random(i, j, 25)
			var leaf := Color(0.13 * tone, 0.31 * tone, 0.09 * tone).srgb_to_linear()
			if _cell_random(i, j, 26) > 0.8:
				leaf = Color(0.2 * tone, 0.34 * tone, 0.08 * tone).srgb_to_linear()
			leaf.a = 0.0
			var radius := 0.95 + size * 0.6
			var height := 1.9 + size * 1.3 + _cell_random(i, j, 23) * 0.6
			var turn := Basis(Vector3.UP, _cell_random(i, j, 29) * TAU)
			_tree_mm.set_instance_transform(slot + c, Transform3D(turn * Basis.from_scale(Vector3(radius, height, radius)), Vector3(gx, GROUND_Y, gz)))
			_tree_mm.set_instance_color(slot + c, leaf)
		return
	var gw := _map_ground.get_width()
	var gh := _map_ground.get_height()
	for c in TREE_COLS:
		var i := c - TREE_COLS / 2
		var t := hidden
		var ts := hidden
		var gx := (i + 0.5) * TREE_CELL
		var gz := (j + 0.5) * TREE_CELL
		var mx := int((gx + _offset.x - _map_rect.position.x) / _map_rect.size.x * gw)
		var my := int((gz + _offset.y - _map_rect.position.y) / _map_rect.size.y * gh)
		if mx >= 0 and my >= 0 and mx < gw and my < gh:
			var g := _map_ground.get_pixel(mx, my)
			var rd := _map_roads.get_pixel(mx, my)
			var clear_of_road := rd.r * rd.r * 16.0 > rd.g * 8.0 + 1.3
			var orchard := false
			var paved := false
			if _map_cover != null:
				var cv := _map_cover.get_pixel(mx, my)
				orchard = cv.g > 0.5
				paved = cv.a > 0.3 or cv.b > 0.4
			if _map_roofs != null and _map_roofs.get_pixel(mx, my).r > 0.3:
				paved = true                # a building stands here
			var chance := _cell_random(i, j, 21)
			var size := _cell_random(i, j, 22)
			var wood := g.r > 0.5
			var grows := false
			var radius := 0.0
			var height := 0.0
			var jitter := 0.8
			if g.a > 0.42 or not clear_of_road or paved:
				pass
			elif wood:
				grows = chance > 0.06
				radius = 0.95 + size * 0.6
				height = 1.9 + size * 1.3 + _cell_random(i, j, 23) * 0.6
			elif orchard:
				# Rows of small trees, every other cell along a row so the rows read from above.
				grows = posmod(i, 2) == 0
				radius = 0.55 + size * 0.12
				height = 1.1 + size * 0.3
				jitter = 0.1
			elif g.b > 0.25 and g.b < 0.75:
				# Gardens: a tree here and there, clear of where the houses stand (the middle of each 8-unit plot).
				var ox := absf(fposmod(gx, CELL) - CELL * 0.5)
				var oz := absf(fposmod(gz, CELL) - CELL * 0.5)
				grows = chance > 0.86 and (_map_roofs != null or maxf(ox, oz) > 2.9)
				radius = 0.7 + size * 0.45
				height = 1.7 + size * 1.3
			elif g.b <= 0.25 and g.g < 0.5:
				grows = chance > 0.985          # a lone tree in the open, never in a ploughed field
				radius = 0.9 + size * 0.6
				height = 2.2 + size * 1.6
			if grows:
				# Conifers come in stands (and more of them the further into the hills), mixed with broadleaf.
				var stand := sin(gx * 0.045 + 1.3) * sin(gz * 0.031 + 0.4) + sin((gx - gz) * 0.017) * 0.6
				var conifer := wood and stand + (_cell_random(i, j, 24) - 0.5) * 0.9 > 0.35
				var tone := 0.8 + 0.4 * _cell_random(i, j, 25)
				var leaf := Color(0.15 * tone, 0.33 * tone, 0.09 * tone).srgb_to_linear()
				leaf.a = 0.0
				if conifer:
					radius *= 0.8
					height *= 1.3
					leaf = Color(0.075 * tone, 0.23 * tone, 0.085 * tone).srgb_to_linear()
					leaf.a = 1.0
				elif _cell_random(i, j, 26) > 0.8:
					leaf = Color(0.24 * tone, 0.35 * tone, 0.08 * tone).srgb_to_linear()
					leaf.a = 0.0       # a yellower one now and then
				gx += (_cell_random(i, j, 27) - 0.5) * TREE_CELL * jitter
				gz += (_cell_random(i, j, 28) - 0.5) * TREE_CELL * jitter
				var turn := Basis(Vector3.UP, _cell_random(i, j, 29) * TAU)
				t = Transform3D(turn * Basis.from_scale(Vector3(radius, height, radius)), Vector3(gx, GROUND_Y, gz))
				_tree_mm.set_instance_color(slot + c, leaf)
				var reach := Vector2(height * 0.34, height * 0.5)
				ts = Transform3D(Basis.from_scale(Vector3(radius * 2.1 + reach.x, 1.0, radius * 2.1 + reach.y)),
						Vector3(gx + reach.x * 0.5, GROUND_Y + 0.06, gz + reach.y * 0.5))
		_tree_mm.set_instance_transform(slot + c, t)
		_tree_shadow_mm.set_instance_transform(slot + c, ts)


func _theme_look(config: Dictionary) -> Dictionary:
	return (THEMES.get(String(config.get("theme", "frontier")), {}) as Dictionary).duplicate()


## Where on the endless ground this stage flies (added to a position to get ground coordinates).
func map_offset() -> Vector2:
	return _offset


## True where the ground is not level (hills, growth mounds, the hive, hell and rift floors).
func has_relief() -> bool:
	return _hills_img != null or _map_growth != null or _hive or _hell or _rift


## How far the ground stands above level at the place seen under a playfield point: the point the
## camera's line of sight through (px, 0, py) meets. `eye` is the camera's position.
func rise_under(px: float, py: float, eye: Vector3) -> float:
	var rise := 0.0
	for pass_no in 2:
		var t := (eye.y - GROUND_Y - rise) / eye.y
		rise = _growth_rise(px * t + _offset.x, eye.z + (py - eye.z) * t - ground_scroll + _offset.y)
	return rise


## scroll: the simulation's scroll distance.
func update(scroll: float) -> void:
	ground_scroll = scroll * ground_speed_scale
	_ground_mat.set_shader_parameter("scroll", ground_scroll)
	_mm_node.position.z = ground_scroll
	_shadow_node.position.z = ground_scroll
	# Rows are indexed in ground space; as the ground slides down the screen, lower indices appear at the top.
	var first := floori((TOP_Z - ground_scroll) / CELL)
	if _first_row == 2147483647 or absi(first - _first_row) >= ROWS:
		for j in range(first, first + ROWS):
			_build_row(j)
	else:
		for j in range(first, _first_row):
			_build_row(j)
	_first_row = first
	for mat in _under_clouds:
		mat.set_shader_parameter("scroll", ground_scroll)
	if _hills_img != null:
		for mat in _lifted:
			mat.set_shader_parameter("scroll", ground_scroll)

	if _growth_node != null:
		_growth_node.position = Vector3(-_offset.x, 0.0, ground_scroll - _offset.y)
	if _real_node != null:
		_real_node.position = Vector3(-_offset.x, 0.0, ground_scroll - _offset.y)
		for wheel in _turning:
			wheel.rotation.z = Time.get_ticks_msec() * 0.00012
	if _tree_mm != null:
		_tree_mat.set_shader_parameter("scroll", ground_scroll)
		_tree_node.position.z = ground_scroll
		_tree_shadow_node.position.z = ground_scroll
		var first_t := floori((TOP_Z - ground_scroll) / TREE_CELL)
		if _first_tree_row == 2147483647 or absi(first_t - _first_tree_row) >= TREE_ROWS:
			for j in range(first_t, first_t + TREE_ROWS):
				_build_tree_row(j)
		else:
			for j in range(first_t, _first_tree_row):
				_build_tree_row(j)
		_first_tree_row = first_t


func _build_row(j: int) -> void:
	var slot := posmod(j, ROWS) * COLS * TIERS
	var gz := (j + 0.5) * CELL
	for c in COLS:
		var i := c - COLS / 2
		var gx := (i + 0.5) * CELL
		var u := urban(gx + _offset.x, gz + _offset.y) + _urban_bias
		var ub := block_urban(gx + _offset.x, gz + _offset.y) + _urban_bias
		var suburb := ub < 0.93
		var allowed := not _hell and ub > 0.75 and not on_highway(gx + _offset.x, gz + _offset.y) \
				and (_ocean or river_distance(gx + _offset.x, gz + _offset.y) > 6.5 + 3.4)
		if _map_ground != null:
			# Built-up land on the map, clear of its roads and its water.
			var mx := int((gx + _offset.x - _map_rect.position.x) / _map_rect.size.x * _map_ground.get_width())
			var my := int((gz + _offset.y - _map_rect.position.y) / _map_rect.size.y * _map_ground.get_height())
			allowed = false
			if mx >= 0 and my >= 0 and mx < _map_ground.get_width() and my < _map_ground.get_height():
				var g := _map_ground.get_pixel(mx, my)
				var rd := _map_roads.get_pixel(mx, my)
				# (Not where the map brings its own buildings: those stand there instead.)
				allowed = _real_node == null and g.b > 0.25 and g.a < 0.4 and rd.r * rd.r * 16.0 > rd.g * 8.0 + 2.5
				suburb = g.b < 0.75
				u = 0.8 if suburb else 1.0 + _cell_random(i, j, 12) * 0.5
		var t := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
		var t2 := t
		var ts := t
		var k := slot + c * TIERS
		# (Villages on a real map are small, so more of their plots are built on.)
		if allowed and _cell_random(i, j + int(_offset.y), 1) > ((0.2 if _map_ground != null else 0.42) if suburb else 0.18):
			# Taller towards the centre of a city.
			var height := 2.5 + _cell_random(i, j, 2) * 5.0 + maxf(0.0, u - 0.95) * 22.0 * _cell_random(i, j, 3)
			# Footprints stay clear of the streets on either side of the 8-unit cell.
			var w := 3.6 + _cell_random(i, j, 4) * 1.2
			var d := 3.6 + _cell_random(i, j, 5) * 1.2
			if suburb:
				# Houses: low, smaller, set back in their gardens.
				height = 1.4 + _cell_random(i, j, 2) * 1.8
				w = 2.4 + _cell_random(i, j, 4) * 1.6
				d = 2.4 + _cell_random(i, j, 5) * 1.6
			# The shadow reaches further the taller the building (same sun as the ships' shadows).
			var reach := Vector2(height * 0.2, height * 0.29)
			ts = Transform3D(Basis.from_scale(Vector3(w + reach.x, 1.0, d + reach.y)),
					Vector3(gx + reach.x * 0.5, GROUND_Y + 0.08, gz + reach.y * 0.5))
			var col := _palette[int(_cell_random(i, j, 6) * (_palette.size() - 0.01))] * _building_tint * (0.34 + 0.14 * _cell_random(i, j, 7))
			if suburb:
				col = HOUSE_ROOFS[int(_cell_random(i, j, 6) * (HOUSE_ROOFS.size() - 0.01))] * _building_tint * (0.42 + 0.14 * _cell_random(i, j, 7))
			var seed := _cell_random(i, j, 8)
			var shape := _cell_random(i, j, 9)
			if height > 7.0 and shape > 0.35:
				# A tower on a podium, or a tower that steps in near the top.
				var base_h := height * (0.3 if shape > 0.7 else 0.68)
				var inset := 0.62 if shape > 0.7 else 0.74
				var ox := (_cell_random(i, j, 10) - 0.5) * w * (1.0 - inset) * 0.8
				var oz := (_cell_random(i, j, 11) - 0.5) * d * (1.0 - inset) * 0.8
				t = Transform3D(Basis.from_scale(Vector3(w, base_h, d)), Vector3(gx, GROUND_Y + base_h * 0.5, gz))
				t2 = Transform3D(Basis.from_scale(Vector3(w * inset, height - base_h, d * inset)),
						Vector3(gx + ox, GROUND_Y + base_h + (height - base_h) * 0.5, gz + oz))
				_mm.set_instance_color(k + 1, Color(col.r * 1.08, col.g * 1.08, col.b * 1.08, fposmod(seed + 0.37, 1.0)))
			else:
				t = Transform3D(Basis.from_scale(Vector3(w, height, d)), Vector3(gx, GROUND_Y + height * 0.5, gz))
			_mm.set_instance_color(k, Color(col.r, col.g, col.b, seed))
		_mm.set_instance_transform(k, t)
		_mm.set_instance_transform(k + 1, t2)
		_shadow_mm.set_instance_transform(posmod(j, ROWS) * COLS + c, ts)
