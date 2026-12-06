class_name Landmarks
extends RefCounted
## Hand-made models of famous places for a stage map. A map's layout lists them ("landmarks":
## kind, x, y, angle, length, width); the map tool takes those from the real place. Each is built
## from a few plain shapes, standing on the ground at the origin with its long side along +x.
## Sizes are in map units and follow the same squeezed heights as the buildings round them.

var brightness: float = 0.62
var light_tint: Color = Color.WHITE
var dusk: float = 0.0            # 0 = day, otherwise the share of windows that are lit
var _shader: Shader = load("res://shaders/landmark.gdshader")
var materials: Array[ShaderMaterial] = []   # every material made, so the stage can put them under its clouds


func build(kind: String, length: float, width: float) -> Node3D:
	var root := Node3D.new()
	match kind:
		"dome_arena":
			_dome_arena(root, maxf(length, width) * 0.5)
		"tower_pyramid":
			_tower_pyramid(root, clampf(maxf(length, width), 7.0, 10.0))
		"tower_bridge":
			_tower_bridge(root, maxf(length, 30.0))
		"glass_spire":
			_glass_spire(root, clampf(maxf(length, width), 8.0, 12.0))
		"big_wheel":
			_big_wheel(root)
		"clock_tower":
			_clock_tower(root)
		"power_station":
			_power_station(root, maxf(length, 22.0), maxf(width, 18.0))
		"cathedral_dome":
			_cathedral_dome(root)
		"castle_keep":
			_castle_keep(root, clampf(maxf(length, width), 5.0, 8.0))
		"island_church", "town_church":
			_island_church(root)
		"hill_castle":
			_hill_castle(root)
		"walled_city":
			_walled_city(root, maxf(length, 50.0), maxf(width, 26.0))
		_:
			return null
	return root


func _mat(color: Color, glow: Color = Color.BLACK, windows: bool = false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("emission", glow * (1.0 if dusk > 0.0 else 0.25))
	m.set_shader_parameter("brightness", brightness)
	m.set_shader_parameter("light_tint", light_tint)
	m.set_shader_parameter("windows", 1.0 if windows else 0.0)
	m.set_shader_parameter("lit_fraction", dusk)
	materials.append(m)
	return m


func _part(parent: Node3D, mesh: Mesh, at: Vector3, mat: ShaderMaterial, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.rotation = turn
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: ShaderMaterial, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _part(parent, b, at, mat, turn)


## An upright post or cone: `sides` 4 makes a square tower or a pyramid. `at` is the middle of its base.
func _post(parent: Node3D, bottom: float, top: float, height: float, at: Vector3, mat: ShaderMaterial, sides: int = 16, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = bottom
	c.top_radius = top
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	var t := turn
	if sides == 4 and turn == Vector3.ZERO:
		t = Vector3(0.0, PI * 0.25, 0.0)        # flat sides face along the axes
	return _part(parent, c, at + Vector3(0.0, height * 0.5, 0.0), mat, t)


func _lamp(parent: Node3D, at: Vector3, color: Color, size: float = 0.35) -> void:
	var s := SphereMesh.new()
	s.radius = size
	s.height = size * 2.0
	s.radial_segments = 8
	s.rings = 4
	_part(parent, s, at, _mat(color * 0.5, color * 2.4))


## A great shallow tent of a dome with masts standing through it in a ring (the O2).
func _dome_arena(root: Node3D, radius: float) -> void:
	var skin := SphereMesh.new()
	skin.radius = radius
	skin.height = radius * 0.5
	skin.is_hemisphere = true
	skin.radial_segments = 48
	skin.rings = 10
	_part(root, skin, Vector3.ZERO, _mat(Color(0.86, 0.85, 0.8)))
	var mast := _mat(Color(0.85, 0.68, 0.12))
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		var out := Vector3(cos(a), 0.0, sin(a))
		var foot := out * radius * 0.62
		# Each mast leans outward.
		_post(root, 0.22, 0.12, 11.0, foot + Vector3(0.0, radius * 0.1, 0.0), mast, 6, Vector3(sin(a) * 0.3, 0.0, -cos(a) * 0.3))
		_lamp(root, foot + out * 3.2 + Vector3(0.0, radius * 0.1 + 10.6, 0.0), Color(1.0, 0.25, 0.15), 0.28)


## A square steel tower with a pyramid on top (One Canada Square).
func _tower_pyramid(root: Node3D, side: float) -> void:
	var steel := _mat(Color(0.55, 0.6, 0.66), Color.BLACK, true)
	_box(root, Vector3(side, 18.0, side), Vector3(0.0, 9.0, 0.0), steel)
	_post(root, side * 0.7, 0.0, 3.6, Vector3(0.0, 18.0, 0.0), _mat(Color(0.62, 0.66, 0.7)), 4)
	_lamp(root, Vector3(0.0, 21.8, 0.0), Color(1.0, 1.0, 1.0), 0.4)


## Two stone towers joined by high walkways, a road deck between and beyond them (Tower Bridge).
func _tower_bridge(root: Node3D, length: float) -> void:
	var stone := _mat(Color(0.62, 0.58, 0.5), Color(0.5, 0.4, 0.22) * (0.5 if dusk > 0.0 else 0.0))
	var blue := _mat(Color(0.35, 0.55, 0.75))
	var slate := _mat(Color(0.3, 0.32, 0.36))
	var road := _mat(Color(0.2, 0.2, 0.22))
	var apart := 5.2                           # each tower's distance from the middle
	_box(root, Vector3(length, 0.5, 2.8), Vector3(0.0, 1.9, 0.0), road)
	for side: float in [-1.0, 1.0]:
		var x := side * apart
		# A pier in the river, the tower on it, four corner turrets and a steep roof.
		_box(root, Vector3(4.6, 1.6, 6.4), Vector3(x, 0.8, 0.0), _mat(Color(0.5, 0.48, 0.44)))
		_box(root, Vector3(3.2, 9.0, 3.8), Vector3(x, 6.1, 0.0), stone)
		_post(root, 2.3, 0.0, 2.6, Vector3(x, 10.6, 0.0), slate, 4)
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				_post(root, 0.5, 0.5, 10.2, Vector3(x + cx * 1.6, 1.6, cz * 1.9), stone, 8)
				_post(root, 0.6, 0.0, 1.5, Vector3(x + cx * 1.6, 11.8, cz * 1.9), slate, 8)
		_lamp(root, Vector3(x, 13.4, 0.0), Color(1.0, 0.85, 0.5), 0.25)
		# The side span hangs from blue chains that sweep down to the bank.
		var reach := length * 0.5 - apart - 1.6
		for cz: float in [-1.2, 1.2]:
			_box(root, Vector3(reach, 0.3, 0.3), Vector3(x + side * (1.6 + reach * 0.5), 5.0, cz), blue, Vector3(0.0, 0.0, -side * atan2(5.6, reach)))
	# The two walkways high above the road.
	for cz: float in [-1.1, 1.1]:
		_box(root, Vector3(apart * 2.0 - 3.2, 0.7, 0.7), Vector3(0.0, 8.6, cz), blue)


## A tall splinter of glass tapering to a point (the Shard).
func _glass_spire(root: Node3D, side: float) -> void:
	var glass := _mat(Color(0.5, 0.66, 0.78), Color.BLACK, true)
	_post(root, side * 0.72, side * 0.12, 22.0, Vector3.ZERO, glass, 4)
	_post(root, side * 0.1, 0.0, 2.0, Vector3(0.0, 22.0, 0.0), _mat(Color(0.75, 0.86, 0.95), Color(0.5, 0.7, 1.0) * 0.6), 4)
	_lamp(root, Vector3(0.0, 24.1, 0.0), Color(1.0, 0.3, 0.2), 0.3)


## A great wheel standing over the water's edge on a leaning frame (the London Eye).
func _big_wheel(root: Node3D) -> void:
	var white := _mat(Color(0.88, 0.9, 0.93), Color(0.35, 0.45, 1.0) * (0.9 if dusk > 0.0 else 0.0))
	var radius := 7.0
	var hub := Vector3(0.0, radius + 0.9, 0.0)
	var wheel := Node3D.new()
	wheel.position = hub
	wheel.name = "Turning"
	root.add_child(wheel)
	var rim := TorusMesh.new()
	rim.inner_radius = radius - 0.16
	rim.outer_radius = radius + 0.16
	rim.rings = 48
	rim.ring_segments = 6
	_part(wheel, rim, Vector3.ZERO, white, Vector3(PI * 0.5, 0.0, 0.0))
	var spoke := _mat(Color(0.75, 0.77, 0.8))
	for k in 16:
		var a := TAU * k / 16.0
		_box(wheel, Vector3(radius, 0.07, 0.07), Vector3(cos(a), sin(a), 0.0) * radius * 0.5, spoke, Vector3(0.0, 0.0, a))
		var pod := SphereMesh.new()
		pod.radius = 0.42
		pod.height = 0.7
		pod.radial_segments = 8
		pod.rings = 4
		_part(wheel, pod, Vector3(cos(a), sin(a), 0.0) * (radius + 0.5), _mat(Color(0.8, 0.88, 0.95), Color(0.6, 0.75, 1.0) * 0.5))
	_post(root, 0.5, 0.5, 1.4, hub + Vector3(0.0, -0.7, 0.0), spoke, 12, Vector3(PI * 0.5, 0.0, 0.0))
	# The frame: two legs leaning in from one side.
	for lx: float in [-2.6, 2.6]:
		var foot := Vector3(lx, 0.0, 4.2)
		var leg := hub - foot
		_box(root, Vector3(0.4, leg.length(), 0.4), foot + leg * 0.5, white, Vector3(atan2(-leg.z, leg.y) * -1.0, 0.0, atan2(-leg.x, leg.y)))


## A slim stone clock tower with lit faces and a spire (the Elizabeth Tower).
func _clock_tower(root: Node3D) -> void:
	var stone := _mat(Color(0.66, 0.58, 0.42))
	_box(root, Vector3(2.4, 9.5, 2.4), Vector3(0.0, 4.75, 0.0), stone)
	_box(root, Vector3(2.9, 2.2, 2.9), Vector3(0.0, 10.4, 0.0), stone)
	var face := _mat(Color(0.95, 0.93, 0.85), Color(1.0, 0.9, 0.6) * 1.2)
	for k in 4:
		var a := TAU * k / 4.0
		var dial := CylinderMesh.new()
		dial.top_radius = 0.85
		dial.bottom_radius = 0.85
		dial.height = 0.08
		dial.radial_segments = 16
		_part(root, dial, Vector3(cos(a) * 1.47, 10.4, sin(a) * 1.47), face, Vector3(0.0, -a, PI * 0.5))
	_post(root, 1.9, 0.9, 1.4, Vector3(0.0, 11.5, 0.0), _mat(Color(0.3, 0.32, 0.34)), 4)
	_post(root, 0.9, 0.0, 2.2, Vector3(0.0, 12.9, 0.0), _mat(Color(0.34, 0.36, 0.38)), 4)
	_lamp(root, Vector3(0.0, 15.2, 0.0), Color(1.0, 0.95, 0.7), 0.2)


## A great brick hall with a tall white chimney at each corner (Battersea Power Station).
func _power_station(root: Node3D, length: float, width: float) -> void:
	var brick := _mat(Color(0.5, 0.33, 0.25), Color.BLACK, true)
	var dark := _mat(Color(0.32, 0.24, 0.2))
	var cream := _mat(Color(0.9, 0.88, 0.8))
	_box(root, Vector3(length, 7.0, width * 0.56), Vector3(0.0, 3.5, 0.0), brick)
	_box(root, Vector3(length * 0.8, 1.2, width * 0.36), Vector3(0.0, 7.6, 0.0), dark)
	for sz: float in [-1.0, 1.0]:
		_box(root, Vector3(length * 0.9, 5.0, width * 0.2), Vector3(0.0, 2.5, sz * width * 0.38), brick)
		for sx: float in [-1.0, 1.0]:
			var at := Vector3(sx * (length * 0.5 - 2.4), 0.0, sz * (width * 0.28 - 1.4))
			_box(root, Vector3(3.6, 8.4, 3.6), at + Vector3(0.0, 4.2, 0.0), brick)
			_post(root, 1.25, 0.95, 5.4, at + Vector3(0.0, 8.4, 0.0), cream, 16)
			_lamp(root, at + Vector3(0.0, 14.0, 0.0), Color(1.0, 0.25, 0.15), 0.25)


## A stone drum, a great lead dome and a lantern, to stand on a cathedral's crossing (St Paul's).
func _cathedral_dome(root: Node3D) -> void:
	var stone := _mat(Color(0.75, 0.73, 0.68))
	var lead := _mat(Color(0.5, 0.56, 0.6))
	_post(root, 3.3, 3.3, 8.0, Vector3.ZERO, stone, 24)
	var dome := SphereMesh.new()
	dome.radius = 3.1
	dome.height = 3.4
	dome.is_hemisphere = true
	dome.radial_segments = 24
	dome.rings = 8
	_part(root, dome, Vector3(0.0, 8.0, 0.0), lead)
	_post(root, 0.6, 0.5, 1.6, Vector3(0.0, 11.2, 0.0), stone, 8)
	_lamp(root, Vector3(0.0, 13.1, 0.0), Color(1.0, 0.85, 0.4), 0.3)


## A square stone keep with a turret at each corner (the White Tower).
func _castle_keep(root: Node3D, side: float) -> void:
	var stone := _mat(Color(0.78, 0.76, 0.7))
	_box(root, Vector3(side, 4.6, side * 0.9), Vector3(0.0, 2.3, 0.0), stone)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var at := Vector3(sx * side * 0.5, 0.0, sz * side * 0.45)
			_post(root, 0.75, 0.75, 5.8, at, stone, 10)
			_post(root, 0.85, 0.1, 1.0, at + Vector3(0.0, 5.8, 0.0), _mat(Color(0.35, 0.4, 0.42)), 10)


## A pitched roof: a long triangular block with its ridge along x. `at` is the middle of its base.
func _roof(parent: Node3D, size: Vector3, at: Vector3, mat: ShaderMaterial) -> void:
	var p := PrismMesh.new()
	p.size = Vector3(size.z, size.y, size.x)
	_part(parent, p, at + Vector3(0.0, size.y * 0.5, 0.0), mat, Vector3(0.0, PI * 0.5, 0.0))


## A white pilgrimage church with a tall separate bell tower (the church on Bled's island).
func _island_church(root: Node3D) -> void:
	var white := _mat(Color(0.92, 0.9, 0.84))
	var tile := _mat(Color(0.5, 0.24, 0.17))
	var dark := _mat(Color(0.2, 0.22, 0.24))
	_box(root, Vector3(4.6, 2.4, 2.4), Vector3(-0.4, 1.2, 0.0), white)
	_roof(root, Vector3(4.8, 1.4, 2.7), Vector3(-0.4, 2.4, 0.0), tile)
	_post(root, 1.2, 1.2, 2.2, Vector3(-3.0, 0.0, 0.0), white, 8)
	_post(root, 1.3, 0.0, 1.2, Vector3(-3.0, 2.2, 0.0), tile, 8)
	# The bell tower stands a little apart, much taller than the church.
	_box(root, Vector3(1.5, 6.6, 1.5), Vector3(3.6, 3.3, 1.9), white)
	_post(root, 0.95, 0.62, 0.9, Vector3(3.6, 6.6, 1.9), dark, 8)
	_post(root, 0.6, 0.0, 2.4, Vector3(3.6, 7.5, 1.9), dark, 8)
	_lamp(root, Vector3(3.6, 10.0, 1.9), Color(1.0, 0.9, 0.6), 0.14)
	# The long flight of steps down to the landing.
	_box(root, Vector3(1.4, 0.3, 4.2), Vector3(0.4, 0.5, 3.6), _mat(Color(0.7, 0.68, 0.62)), Vector3(0.22, 0.0, 0.0))


## A castle on top of a sheer rock: walls, white halls with red roofs, a round tower (Bled Castle).
func _hill_castle(root: Node3D) -> void:
	var rock := _mat(Color(0.5, 0.5, 0.48))
	var wall := _mat(Color(0.82, 0.8, 0.74))
	var tile := _mat(Color(0.56, 0.24, 0.16))
	# The rock: steep, wider at the foot.
	_post(root, 8.6, 6.4, 3.4, Vector3.ZERO, _mat(Color(0.4, 0.41, 0.4)), 9)
	_post(root, 6.4, 5.4, 3.0, Vector3(0.0, 3.4, 0.0), rock, 9)
	var top := 6.4
	# The curtain wall round the edge of the rock.
	for k in 9:
		var a := TAU * (k + 0.5) / 9.0
		_box(root, Vector3(3.6, 1.2, 0.5), Vector3(cos(a) * 4.9, top + 0.6, sin(a) * 4.9), wall, Vector3(0.0, -a + PI * 0.5, 0.0))
	# The upper hall and the lower hall, each with a red roof.
	_box(root, Vector3(5.2, 2.4, 2.2), Vector3(-0.6, top + 1.2, -1.6), wall)
	_roof(root, Vector3(5.4, 1.3, 2.5), Vector3(-0.6, top + 2.4, -1.6), tile)
	_box(root, Vector3(2.2, 1.8, 3.4), Vector3(2.4, top + 0.9, 1.4), wall)
	var lower := PrismMesh.new()
	lower.size = Vector3(2.5, 1.1, 3.6)
	_part(root, lower, Vector3(2.4, top + 2.35, 1.4), tile)
	# The round tower with its cone of a roof.
	_post(root, 1.2, 1.2, 3.6, Vector3(-3.0, top, 1.8), wall, 12)
	_post(root, 1.45, 0.0, 1.8, Vector3(-3.0, top + 3.6, 1.8), tile, 12)
	_lamp(root, Vector3(-3.0, top + 5.6, 1.8), Color(1.0, 0.85, 0.5), 0.14)


## A walled city on its hill: two rings of wall, the inner one high with a round tower every
## few paces under a pointed slate roof, the outer one low; a square castle built into one side
## (Carcassonne). The houses inside are the map's own. `length` and `width` are the size of the
## inner ring; the long side lies along x.
func _walled_city(root: Node3D, length: float, width: float) -> void:
	var stone := _mat(Color(0.7, 0.64, 0.52))
	var low_stone := _mat(Color(0.6, 0.55, 0.46))
	var slate := _mat(Color(0.24, 0.27, 0.33))
	var a_half := length * 0.5
	var b_half := width * 0.5
	var towers := int(clampf((a_half + b_half) * PI / 6.5, 14.0, 40.0))
	for ring in 2:
		var grow := 1.0 if ring == 0 else 1.13
		var high := 2.6 if ring == 0 else 1.3
		var mat := stone if ring == 0 else low_stone
		var count := towers if ring == 0 else towers
		for k in count:
			var t0 := TAU * k / count
			var t1 := TAU * (k + 1) / count
			var p0 := Vector3(cos(t0) * a_half * grow, 0.0, sin(t0) * b_half * grow)
			var p1 := Vector3(cos(t1) * a_half * grow, 0.0, sin(t1) * b_half * grow)
			var mid := (p0 + p1) * 0.5
			var span := p0.distance_to(p1)
			# A stretch of wall between two towers.
			_box(root, Vector3(span, high, 0.7 if ring == 0 else 0.5), mid + Vector3(0.0, high * 0.5, 0.0), mat, Vector3(0.0, -atan2(p1.z - p0.z, p1.x - p0.x), 0.0))
			if ring == 0:
				_post(root, 1.05, 1.05, high + 1.3, p0, stone, 10)
				_post(root, 1.3, 0.0, 1.9, p0 + Vector3(0.0, high + 1.3, 0.0), slate, 10)
			elif k % 2 == 0:
				_post(root, 0.8, 0.8, high + 0.5, p0, low_stone, 8)
	# The castle, against the wall on one long side: a square of walls with a tower at each corner
	# and a hall inside.
	var keep := Vector3(-a_half * 0.2, 0.0, -b_half * 0.72)
	_box(root, Vector3(9.0, 3.2, 6.0), keep + Vector3(0.0, 1.6, 0.0), stone)
	_roof(root, Vector3(9.2, 1.5, 6.3), keep + Vector3(0.0, 3.2, 0.0), slate)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var at := keep + Vector3(sx * 5.4, 0.0, sz * 3.8)
			_post(root, 1.15, 1.15, 4.4, at, stone, 10)
			_post(root, 1.4, 0.0, 2.1, at + Vector3(0.0, 4.4, 0.0), slate, 10)
	# The gate: two close towers on the far end, with the way in between them.
	for sz: float in [-1.6, 1.6]:
		var at := Vector3(a_half * 1.0, 0.0, sz)
		_post(root, 1.5, 1.5, 4.6, at, stone, 12)
		_post(root, 1.8, 0.0, 2.6, at + Vector3(0.0, 4.6, 0.0), slate, 12)
	_lamp(root, Vector3(a_half, 5.4, 0.0), Color(1.0, 0.5, 0.15), 0.3)
