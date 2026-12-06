extends SceneTree
## Lays models out side by side, seen from above under the game's light, and saves a picture.
## Run through tools\model_sheet.ps1:  -Out sheet.png -Ids enemy.frontier.drone,enemy.frontier.dart
## --old shows the built-in placeholder for each id instead of its model file, for comparing.

var _out := ""
var _frames := 0
var ids: PackedStringArray = []
var old := false
var cell := 14.0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="):
			_out = arg.substr(8)
		elif arg.begins_with("--ids="):
			ids = arg.substr(6).split(",")
		elif arg.begins_with("--cell="):
			cell = float(arg.substr(7))
		elif arg == "--old":
			old = true


## Built on the first frame: the autoloads are not ready before that.
func _build() -> void:
	var assets: Node = root.get_node("Assets")
	var world := Node3D.new()
	root.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.08, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.52, 0.7)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	sun.light_energy = 1.9
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.shadow_enabled = true
	world.add_child(sun)
	var cols := mini(ids.size(), 4)
	var rows := ceili(ids.size() / float(cols))
	for i in ids.size():
		var node: Node3D
		if old:
			var mi := MeshInstance3D.new()
			mi.mesh = PlaceholderModels.get_mesh(String((assets.manifest["models"] as Dictionary)[ids[i]].get("placeholder", "")))
			node = mi
		else:
			node = assets.instantiate_model(ids[i])
		node.position = Vector3((i % cols - (cols - 1) * 0.5) * cell, 0.0, (i / cols - (rows - 1) * 0.5) * cell)
		world.add_child(node)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(rows * cell, cols * cell * 9.0 / 16.0)
	# The game looks down from a little behind; so does this.
	cam.position = Vector3(0.0, 200.0, 200.0 * tan(deg_to_rad(10.0)))
	world.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3(0, 0, -1))
	cam.current = true
	root.msaa_3d = Viewport.MSAA_8X


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_build()
	if _frames == 16:
		root.get_texture().get_image().save_png(_out)
		return true
	return false
