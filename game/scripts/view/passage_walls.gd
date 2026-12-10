class_name PassageWalls
extends MeshInstance3D
## The walls of a narrowing passage (a level's "walls"), as the hive's own tissue. The mesh is
## made once for the whole stage from the simulation's wall_edge(), so what is drawn is exactly
## what stops the ship; each frame it is only slid down the screen.

const STEP := 2.0                # mesh rows along the passage, in units
const LEAD := 80.0               # the passage is drawn this far before the stage's start
const SHADES: Array[Color] = [Color(0.3, 0.09, 0.32), Color(0.24, 0.07, 0.28), Color(0.36, 0.12, 0.3)]
# The wall's shape across: (how far outward from the edge, height). The play field is at height 0
# and the hive's floor at -34. The two points at the edge carry the glowing vein that marks it.
const PROFILE: Array[Vector2] = [Vector2(-3.0, -36.0), Vector2(-1.8, -20.0), Vector2(-0.9, -8.0), Vector2(-0.3, -1.2),
		Vector2(0.0, 0.0), Vector2(0.5, 0.7), Vector2(2.6, 1.6), Vector2(7.0, 2.4), Vector2(16.0, 2.0), Vector2(70.0, 2.0)]

var _sim: GameSim


func setup(sim: GameSim, look: Dictionary) -> void:
	_sim = sim
	var keys := sim.wall_keys
	if keys.is_empty():
		return
	# After its last mark the passage keeps that width. If that is open there is nothing more to
	# draw; if not, the walls go on for as long as a stage can last.
	var last := keys[keys.size() - 1]
	var end := last.x + (40.0 if last.y >= GameSim.WALL_OPEN else 9000.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := PROFILE.size()
	for side: float in [-1.0, 1.0]:
		var d := -LEAD
		var open_run := true
		var points: Array[Vector3] = []
		var dists: Array[float] = []
		while d <= end:
			# Stretches where the passage is fully open have no wall: the mesh breaks there.
			var is_open := sim.wall_half(d) >= GameSim.WALL_OPEN - 0.01 and sim.wall_half(d + STEP) >= GameSim.WALL_OPEN - 0.01 \
					and sim.wall_half(d - STEP) >= GameSim.WALL_OPEN - 0.01
			if is_open:
				if not open_run:
					_emit(st, points, dists, cols, side)
					points.clear()
					dists.clear()
				open_run = true
			else:
				open_run = false
				var edge := sim.wall_edge(d, side)
				for c in cols:
					var o := PROFILE[c].x
					var h := PROFILE[c].y
					# The top is not flat: slow swells and folds, more of them further out.
					var out := clampf(o / 8.0, 0.0, 1.0)
					h += out * (0.9 * sin(d * 0.19 + o * 0.45 + side) + 0.6 * sin(d * 0.47 - o * 0.3))
					# The face down to the floor bulges in and out along the way.
					var down := clampf(-PROFILE[c].y / 20.0, 0.0, 1.0)
					o -= down * (0.6 + 0.6 * sin(d * 0.13 + side * 2.0))
					points.append(Vector3(edge + side * o, h, -d))
				dists.append(d)
			d += STEP
		_emit(st, points, dists, cols, side)
	var arrays := st.commit_to_arrays()
	if (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.custom_aabb = AABB(Vector3(-200, -60, -end - 200), Vector3(400, 120, end + LEAD + 400))
	mesh = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/growth.gdshader")
	mat.set_shader_parameter("brightness", float(look.get("brightness", 0.62)))
	if look.has("vein_color"):
		var vc: Array = look["vein_color"]
		mat.set_shader_parameter("vein", Color(vc[0], vc[1], vc[2]))
	mat.set_shader_parameter("vein_glow", maxf(float(look.get("vein_glow", 1.0)), 1.6) * 1.4)
	mat.set_shader_parameter("fine_skin", 0.0)
	material_override = mat
	update()


## One unbroken run of wall: `points` holds `cols` points for each entry of `dists`.
func _emit(st: SurfaceTool, points: Array[Vector3], dists: Array[float], cols: int, side: float) -> void:
	var rows := dists.size()
	if rows < 2:
		return
	for r in rows - 1:
		for c in cols - 1:
			var quad: Array[Vector2i] = [Vector2i(r, c), Vector2i(r + 1, c), Vector2i(r + 1, c + 1), Vector2i(r, c), Vector2i(r + 1, c + 1), Vector2i(r, c + 1)]
			for q in quad:
				var i := q.x * cols + q.y
				# Slope from the neighbouring points, so the light follows the swells.
				var along := points[mini(q.x + 1, rows - 1) * cols + q.y] - points[maxi(q.x - 1, 0) * cols + q.y]
				var across := points[q.x * cols + mini(q.y + 1, cols - 1)] - points[q.x * cols + maxi(q.y - 1, 0)]
				var n := along.cross(across).normalized()
				# Outward from the tissue: up on the top, towards the middle of the passage on the face.
				if (n.y < 0.0) if q.y >= 4 else (n.x * side > 0.0):
					n = -n
				st.set_normal(n)
				# The shade drifts slowly along the way; darker down towards the floor and away from the edge.
				var drift := 0.5 + 0.5 * sin(dists[q.x] * 0.045 + side * 1.3)
				var shade := SHADES[0].lerp(SHADES[1], drift).lerp(SHADES[2], 0.5 + 0.5 * sin(dists[q.x] * 0.017 + 2.0 + side))
				var depth := clampf(1.0 + PROFILE[q.y].y / 60.0, 0.4, 1.0) * (1.0 - 0.45 * clampf(PROFILE[q.y].x / 16.0, 0.0, 1.0))
				st.set_color(Color(shade.r * depth, shade.g * depth, shade.b * depth, 1.0))
				st.set_uv(Vector2(dists[q.x] * 0.22 + 500.0, 1.0 if (q.y == 4 or q.y == 5) else 0.0))
				st.add_vertex(points[i])


## Follows the ground itself, not the rules' last step: the ground also drifts behind the
## results screen and the shop, when the rules are standing still.
func update() -> void:
	position.z = _sim.scroll * _sim._ground_rate
