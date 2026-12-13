class_name GameSim
extends RefCounted
## The whole gameplay simulation. Advances in fixed steps, knows nothing about
## nodes or rendering, and takes all of its numbers from data dictionaries.
## Coordinates: x right, y down the screen, playfield is [-HALF_W, HALF_W] x [-HALF_H, HALF_H].

const HALF_W := 45.0
const HALF_H := 60.0
const MAX_ENEMIES := 256
const PLAYER_BULLETS := 1024
const ENEMY_BULLETS := 3072

# Broadphase: the playfield is cut into vertical columns; each lists the enemies overlapping it.
const NCOL := 16
const COL_X0 := -52.0
const COL_W := 6.5
const MAX_PER_COL := 64

const STATE_PLAYING := 0
const STATE_DEAD := 1
const STATE_CLEAR := 2

# Events for the presentation layer: 4 floats each (type, x, y, value).
const EV_EXPLOSION := 1     # value = radius
const EV_HIT := 2           # value = damage type index
const EV_SHIELD_HIT := 3    # value = damage absorbed
const EV_HULL_HIT := 4      # value = damage taken
const EV_PLAYER_DEAD := 5
const EV_SHOT := 6          # value = weapon slot
const EV_POWER := 7         # value = shield share
const EV_RESTART := 8
const EV_SPECIAL := 9      # value = 1 fired, 0 out of ammo, -1 nothing fitted
const EV_STAGE_CLEAR := 10
const EV_SPLASH := 11       # value = radius of a weapon explosion
const EV_RAIL := 12         # x, y = muzzle, value = length of the shot
const EV_SHOCKWAVE := 13    # value = radius
const EV_PICKUP := 14       # value = drop type
const EV_DAMAGE := 15       # value = damage dealt to an enemy at x, y (for damage numbers)
const EV_PHASE := 16        # a boss entered a new phase; value = radius
const EV_BOSS_DEATH := 17   # a boss was destroyed; value = its enemy slot (the view keeps its wreck burning)
const MAX_PICKUPS := 64
const PICKUP_DRIFT := 16.0  # units/s down the screen
const MAX_EVENTS := 512

var player := PlayerShip.new()
var pbul := BulletPool.new(PLAYER_BULLETS)
var ebul := BulletPool.new(ENEMY_BULLETS)
var enemies: Array[Enemy] = []
var enemy_count: int = 0
var events: PackedFloat32Array
var event_count: int = 0

var state: int = STATE_PLAYING
var time: float = 0.0
var scroll: float = 0.0
var scroll_speed: float = 12.0
var ship_model: String = ""
var background: Dictionary = {}   # the level's background block, read by the view
var score: int = 0
var credits: int = 0
var kills: int = 0
var escaped: int = 0
var shots_fired: int = 0
var shots_hit: int = 0
var loop_index: int = 0
## False in endless mode: the run is over when the ship is lost, and the game shows the result.
var restart_on_death: bool = true
var level_name: String = ""
var music: String = ""           # asset id of the stage music
var level_time: float = 0.0
var level_length: float = 0.0   # time of the last spawn; 0 for looping levels
var clear_time: float = 0.0     # seconds since the stage was cleared
# Stage statistics for the results screen.
var spawned_total: int = 0
var hull_damage_taken: float = 0.0
var boss_spawned: bool = false
var boss_killed: bool = false
# A level may end with the ship leaving in a particular way. "climb": it pitches up and accelerates
# away (the next stage is in orbit). `climb` runs from 0 to 1 while that happens.
var exit_style: String = ""
var climb: float = 0.0
const CLIMB_START := 0.9      # seconds after the stage is cleared (time to pick up what is left)
const CLIMB_TIME := 3.2
var boss_kill_time: float = 0.0  # seconds from the boss appearing to its death
var boss_par_time: float = 0.0
var pickup_credits: int = 0
var boss: Enemy = null           # the boss on screen, if any (for the health bar)
# Pickups: parallel arrays, packed in [0, pickup_count).
var pickup_count: int = 0
var pickup_x: PackedFloat32Array
var pickup_y: PackedFloat32Array
var pickup_type: PackedInt32Array
var pickup_value: PackedFloat32Array

# Input, written by the game loop before each step.
var in_move: Vector2 = Vector2.ZERO     # relative aim movement in playfield units, consumed each step
var in_absolute: bool = false
var in_target: Vector2 = Vector2.ZERO   # aim point for absolute mode
var in_fire_1: bool = false
var in_fire_2: bool = false

# Debug switches
var invincible: bool = false
var stress: bool = false
var stress_target: int = 60

var damage_types: Array = ["energy", "kinetic", "explosive"]
var kind_names: Array[String] = []

var _kind_index: Dictionary = {}
var _power: Dictionary = {}
var _ship_def: Dictionary = {}
var _loadout: Dictionary = {}
var _enemy_types: Dictionary = {}       # id -> EnemyType
var _enemy_type_list: Array[EnemyType] = []
var _spawns: Array = []                 # [time, EnemyType, x, MovePattern or null, is boss] sorted by time
var _move_patterns: Dictionary = {}     # id -> MovePattern
var _attack_patterns: Dictionary = {}   # id -> AttackPattern
var _loop: bool = false
var _base_scroll_speed: float = 12.0
var _scroll_target: float = 12.0
var _scroll_changes: Array = []         # [time, speed] sorted by time
var _scroll_ptr: int = 0
var _spawn_ptr: int = 0
var _loop_length: float = 30.0
var _hp_scale: float = 1.0
var _hp_scale_per_loop: float = 1.0
var _dmg_scale: float = 1.0              # endless levels: enemy damage grows each time round too
var _dmg_scale_per_loop: float = 1.0
var pace: float = 1.0                    # endless levels: how fast the enemy side of the game runs (waves, enemies, their shots)
var _pace_per_loop: float = 1.0
const PACE_MAX := 2.5
var _clock: float = 0.0                  # seconds flown since the stage began, whatever the pace
var _free: PackedInt32Array
var _free_count: int = 0
var _uid: int = 0
var _dead_timer: float = 0.0
var _col_count: PackedInt32Array
var _col_items: PackedInt32Array
var _rng := RandomNumberGenerator.new()
var _recharge_scale: float = 2.0
var _ref_output: float = 100.0
var _starved_mult: float = 0.35
var _power_step: float = 0.1
var _respawn_invuln: float = 2.0
var _bursts: Array = []                 # cluster burst definitions, see register_burst()
var _pending_bursts: PackedFloat32Array # x, y, burst index, struck enemy slot: spawned after the bullet loop
var _beam_hits: Array = []              # scratch: [along, slot] pairs for beam and rail hits
# Difficulty multipliers
var _d_hp: float = 1.0
var _d_damage: float = 1.0
var _d_bullet_speed: float = 1.0
var _d_fire_rate: float = 1.0
var _auras: PackedFloat32Array          # x, y, radius squared, damage multiplier, slot, attack rate multiplier per aura
var _pending_spawns: Array = []         # [EnemyType, x, y, count]: released after the step (burst pods)
const POOL_TICK := 0.25                 # seconds between damage ticks of a lingering hazard
# A pool that has landed lies on the ground and is carried down the screen with it. The ground is
# further from the camera than the ships, so it crosses the screen at this share of its own speed
# (the camera's height over the ships divided by its height over the ground; see world_view.gd).
const GROUND_PARALLAX := 0.864
# The same in units: the camera's height over the ships, and how far below them level ground is.
const CAMERA_HEIGHT := 216.0
const GROUND_DEPTH := 34.0
## Set by the view where the ground has hills: how far the ground stands above level at the place
## seen under a playfield point. Higher ground is nearer the camera and passes faster, so a pool
## lying on a hill must too. Without it (no view, hills switched off) the ground is level.
var ground_rise: Callable = Callable()
# Walls that narrow the playfield (level "walls": [{"t": seconds, "half_width": units}, ...]).
# They are fixed to the passage and come down the screen with the ground, so the width differs
# from the top of the screen to the bottom. The view draws them from the same numbers.
const WALL_OPEN := 48.0                  # a half width at or beyond this is no wall at all
const WALL_ROWS := 48
const WALL_Y0 := HALF_H + 8.0            # the rows cover y from -WALL_Y0 to WALL_Y0
const WALL_ROW_H := WALL_Y0 * 2.0 / WALL_ROWS
var walls_on: bool = false
var wall_keys := PackedVector2Array()    # (distance along the passage, half width), in order
var wall_travel: float = 0.0             # how far along the passage the middle of the screen is
var wall_left := PackedFloat32Array()    # the left wall's edge in each row of the screen
var wall_right := PackedFloat32Array()
# The walls stand on the floor, so they move as fast as the floor really does. That is faster
# than the floor seems to cross the playfield (it lies deeper, so it looks slower): a wall's top
# edge passes quicker than its foot, and the foot does not slide on the floor.
var wall_rate: float = 2.5
var _ground_rate: float = 2.16           # how fast the ground crosses the playfield, as a multiple of the scroll speed
var _pickup_radius: float = 3.5
var _magnet_radius: float = 13.0


func _init() -> void:
	events.resize(MAX_EVENTS * 4)
	pickup_x.resize(MAX_PICKUPS)
	pickup_y.resize(MAX_PICKUPS)
	pickup_type.resize(MAX_PICKUPS)
	pickup_value.resize(MAX_PICKUPS)
	_col_count.resize(NCOL)
	_col_items.resize(NCOL * MAX_PER_COL)
	_free.resize(MAX_ENEMIES)
	enemies.resize(MAX_ENEMIES)
	for i in MAX_ENEMIES:
		var e := Enemy.new()
		e.slot = i
		enemies[i] = e
	_rng.seed = 12345


## Cluster bursts are kept in a table so bullets can refer to them by index.
func register_burst(d: Dictionary) -> int:
	_bursts.append({
		"count": int(d.get("count", 8)), "speed": float(d.get("speed", 35.0)), "damage": float(d.get("damage", 20.0)),
		"splash": float(d.get("splash", 3.0)), "lifetime": float(d.get("lifetime", 0.5)),
		"kind": kind_of(d.get("visual", "proj.bomblet")),
	})
	return _bursts.size() - 1


## Visual ids ("proj.laser.t1") are turned into small integers once; the view maps them to looks.
func kind_of(visual_id: String) -> int:
	if _kind_index.has(visual_id):
		return _kind_index[visual_id]
	var k := kind_names.size()
	kind_names.append(visual_id)
	_kind_index[visual_id] = k
	return k


## config keys: power, ship, reactor, shield, armor, weapon1, weapon2, special (Dictionaries from data,
## empty when the slot is empty), enemies, movement, attack (Arrays of definitions), level (Dictionary),
## difficulty (Dictionary of multipliers, optional), start_armor (float, optional: armor at the start
## of the stage), start_ammo (int, optional: special ammo at the start of the stage).
func setup(config: Dictionary) -> void:
	_power = config["power"]
	_ship_def = config["ship"]
	_loadout = config
	damage_types = _power.get("damage_types", damage_types)
	_recharge_scale = _power.get("shield_recharge_share_scale", 2.0)
	_ref_output = _power.get("reference_reactor_output", 100.0)
	_starved_mult = _power.get("starved_fire_rate_mult", 0.35)
	_power_step = _power.get("step", 0.1)
	var diff: Dictionary = config.get("difficulty", {})
	_d_hp = diff.get("enemy_hp", 1.0)
	_d_damage = diff.get("enemy_damage", 1.0)
	_d_bullet_speed = diff.get("bullet_speed", 1.0)
	_d_fire_rate = diff.get("fire_rate", 1.0)
	_bursts.clear()

	_move_patterns.clear()
	_attack_patterns.clear()
	for d: Dictionary in config.get("movement", []):
		_move_patterns[d["id"]] = MovePattern.from_def(d)
	for d: Dictionary in config.get("attack", []):
		_attack_patterns[d["id"]] = AttackPattern.from_def(d, damage_types, self)
	_enemy_types.clear()
	_enemy_type_list.clear()
	for d: Dictionary in config.get("enemies", []):
		var t := EnemyType.from_def(d, damage_types, _move_patterns, _attack_patterns)
		_enemy_types[t.id] = t
		_enemy_type_list.append(t)

	_load_level(config.get("level", {}))
	setup_player()
	restart()


func set_power_step(step: float) -> void:
	if step > 0.0:
		_power_step = step


func _load_level(level: Dictionary) -> void:
	level_name = level.get("name", "")
	exit_style = level.get("exit", "")
	wall_rate = float((level.get("background", {}) as Dictionary).get("ground_speed_scale", 2.5))
	_ground_rate = wall_rate * GROUND_PARALLAX
	music = level.get("music", "")
	boss_par_time = level.get("boss_par_time", 0.0)
	_base_scroll_speed = level.get("scroll_speed", 12.0)
	background = level.get("background", {})
	_loop = level.get("loop", false)
	_load_walls(level)
	_loop_length = level.get("loop_length", 30.0)
	_hp_scale_per_loop = level.get("hp_scale_per_loop", 1.0)
	_dmg_scale_per_loop = level.get("damage_scale_per_loop", 1.0)
	_pace_per_loop = level.get("speed_scale_per_loop", 1.0)
	_scroll_changes.clear()
	for c: Dictionary in level.get("scroll_changes", []):
		_scroll_changes.append([float(c["t"]), float(c["speed"])])
	_scroll_changes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_spawns.clear()
	for w: Dictionary in level.get("waves", []):
		var type_id: String = w["enemy"]
		if not _enemy_types.has(type_id):
			push_warning("Level refers to unknown enemy %s" % type_id)
			continue
		var override: MovePattern = null
		if w.has("movement"):
			if _move_patterns.has(w["movement"]):
				override = _move_patterns[w["movement"]]
			else:
				push_warning("Level refers to unknown movement pattern %s" % w["movement"])
		var boss: bool = w.get("boss", false)
		for k in int(w.get("count", 1)):
			_spawns.append([float(w["t"]) + k * float(w.get("dt", 0.0)), _enemy_types[type_id],
					float(w.get("x", 0.0)) + k * float(w.get("dx", 0.0)), override, boss])
	_spawns.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	level_length = 0.0
	if not _loop and not _spawns.is_empty():
		level_length = _spawns[_spawns.size() - 1][0]


## Reads the level's walls. Their times are turned into distances along the passage by running
## the level's scroll speed through the same easing the game uses.
func _load_walls(level: Dictionary) -> void:
	wall_keys = PackedVector2Array()
	wall_left.resize(WALL_ROWS)
	wall_right.resize(WALL_ROWS)
	wall_left.fill(-1000.0)
	wall_right.fill(1000.0)
	var list: Array = level.get("walls", [])
	walls_on = not list.is_empty()
	if not walls_on:
		return
	var changes: Array = level.get("scroll_changes", [])
	var speed := float(level.get("scroll_speed", 12.0))
	var target := speed
	var ptr := 0
	var t := 0.0
	var travelled := 0.0
	var dt := 1.0 / 120.0
	for item: Dictionary in list:
		var at := float(item.get("t", 0.0))
		while t < at:
			while ptr < changes.size() and float(changes[ptr].get("t", 0.0)) <= t:
				target = float(changes[ptr].get("speed", target))
				ptr += 1
			if speed != target:
				speed = move_toward(speed, target, maxf(absf(target - speed), 2.0) * dt)
			travelled += speed * dt * wall_rate
			t += dt
		wall_keys.append(Vector2(travelled, float(item.get("half_width", WALL_OPEN))))


## Half the width of the passage at a distance along it, before its edges' own waviness.
func wall_half(dist: float) -> float:
	var n := wall_keys.size()
	if n == 0 or dist <= wall_keys[0].x:
		return WALL_OPEN if n == 0 else wall_keys[0].y
	for i in range(1, n):
		if dist < wall_keys[i].x:
			var a := wall_keys[i - 1]
			var b := wall_keys[i]
			return lerpf(a.y, b.y, smoothstep(a.x, b.x, dist))
	return wall_keys[n - 1].y


## Where a wall's edge is at a distance along the passage: side -1 the left wall, 1 the right.
## The edge wavers a little, more the further the wall has closed in. hive_wall.gdshader
## draws the walls with the same formula.
func wall_edge(dist: float, side: float) -> float:
	var half := wall_half(dist)
	var closed := clampf((WALL_OPEN - half) / 8.0, 0.0, 1.0)
	var wave := 1.6 * sin(dist * 0.083 + side * 1.1) + 0.9 * sin(dist * 0.21 + side * 2.3 + 1.7)
	return side * (half + wave * closed)


## Seconds flown since the stage began; on a looping level, over all its rounds.
func run_time() -> float:
	return _clock


func _update_walls() -> void:
	wall_travel = scroll * wall_rate
	for row in WALL_ROWS:
		var dist := wall_travel + WALL_Y0 - (row + 0.5) * WALL_ROW_H
		wall_left[row] = wall_edge(dist, -1.0)
		wall_right[row] = wall_edge(dist, 1.0)


func _wall_row(y: float) -> int:
	return clampi(int((y + WALL_Y0) / WALL_ROW_H), 0, WALL_ROWS - 1)


func setup_player() -> void:
	var p := player
	var ship := _ship_def
	var armor: Dictionary = _loadout["armor"]
	var shield: Dictionary = _loadout["shield"]
	var reactor: Dictionary = _loadout["reactor"]
	p.max_speed = float(ship.get("max_speed", 240.0)) * float(armor.get("speed_mult", 1.0))
	p.accel = ship.get("acceleration", 12000.0)
	p.follow_gain = ship.get("follow_gain", 40.0)
	p.radius = ship.get("hitbox_radius", 1.5)
	p.ram_damage = ship.get("ram_damage", 60.0)
	ship_model = ship.get("model", "")
	_pickup_radius = ship.get("pickup_radius", 3.5)
	_magnet_radius = ship.get("magnet_radius", 13.0)
	_respawn_invuln = ship.get("respawn_invulnerable_time", 2.0)

	p.armor_max = armor.get("hp", 100.0)
	p.armor_start = clampf(float(_loadout.get("start_armor", p.armor_max)), 1.0, p.armor_max)
	p.resist.resize(damage_types.size())
	var res: Dictionary = armor.get("resist", {})
	for i in damage_types.size():
		p.resist[i] = res.get(damage_types[i], 0.0)

	p.shield_name = shield.get("name", "")
	p.shield_visual = shield.get("visual", "")
	p.shield_max = shield.get("capacity", 0.0)
	p.shield_recharge = shield.get("recharge", 0.0)
	p.shield_delay = shield.get("delay", 1.0)
	p.shield_reflect = shield.get("reflect", 0.0)
	p.shield_bleed = shield.get("bleed", 0.0)

	p.reactor_output = reactor.get("output", 100.0)
	p.pool_max = reactor.get("capacitor", 100.0)
	p.shield_share = _power.get("default_shield_share", 0.5)

	var muzzles: Array = ship.get("muzzles", [[-1.5, -3.0], [1.5, -3.0]])
	var keys := ["weapon1", "weapon2"]
	for slot in 2:
		p.weapons[slot] = null
		var def: Dictionary = _loadout.get(keys[slot], {})
		if not def.is_empty():
			var w := WeaponState.from_def(def, damage_types, self)
			w.muzzle_x = muzzles[slot][0]
			w.muzzle_y = muzzles[slot][1]
			p.weapons[slot] = w
	p.special = null
	var sdef: Dictionary = _loadout.get("special", {})
	if not sdef.is_empty():
		p.special = SpecialState.from_def(sdef, damage_types, self)
		p.special_ammo_start = clampi(int(_loadout.get("start_ammo", p.special.ammo_max)), 0, p.special.ammo_max)


## Restart the stage: the player gets back the armor and shields they entered with.
func restart() -> void:
	var p := player
	p.alive = true
	p.x = 0.0
	p.y = HALF_H * 0.6
	p.ox = p.x
	p.oy = p.y
	p.tx = p.x
	p.ty = p.y
	p.vx = 0.0
	p.vy = 0.0
	p.armor = p.armor_start
	p.shield = p.shield_max
	p.shield_timer = 0.0
	p.pool = p.pool_max
	p.invulnerable = _respawn_invuln
	for w in p.weapons:
		if w != null:
			w.reset()
	if p.special != null:
		p.special.ammo = p.special_ammo_start
		p.special.cooldown = 0.0
	pbul.clear()
	ebul.clear()
	_free_count = 0
	for i in range(MAX_ENEMIES - 1, -1, -1):
		enemies[i].alive = false
		_free[_free_count] = i
		_free_count += 1
	enemy_count = 0
	state = STATE_PLAYING
	score = 0
	credits = 0
	kills = 0
	escaped = 0
	shots_fired = 0
	shots_hit = 0
	loop_index = 0
	level_time = 0.0
	climb = 0.0
	# The ground starts from the same place every time: a stage with a map must begin at its start,
	# however long the scenery has been drifting behind the menus or the stage before ran.
	scroll = 0.0
	clear_time = 0.0
	scroll_speed = _base_scroll_speed
	_scroll_target = _base_scroll_speed
	_scroll_ptr = 0
	_spawn_ptr = 0
	_hp_scale = 1.0
	_dmg_scale = 1.0
	pace = 1.0
	_clock = 0.0
	spawned_total = 0
	hull_damage_taken = 0.0
	boss_spawned = false
	boss_killed = false
	boss_kill_time = 0.0
	pickup_credits = 0
	pickup_count = 0
	boss = null
	_pending_spawns.clear()
	_pending_bursts.clear()
	in_move = Vector2.ZERO
	_emit(EV_RESTART, p.x, p.y, 0.0)


func _emit(type: int, ex: float, ey: float, value: float) -> void:
	if event_count >= MAX_EVENTS:
		return
	var o := event_count * 4
	events[o] = type
	events[o + 1] = ex
	events[o + 2] = ey
	events[o + 3] = value
	event_count += 1


## Wheel input: dir = +1 shifts one step toward weapons, -1 toward shields.
func shift_power(dir: int) -> void:
	var p := player
	var s := clampf(p.shield_share - dir * _power_step, 0.0, 1.0)
	s = snappedf(s, 0.001)
	if not is_equal_approx(s, p.shield_share):
		p.shield_share = s
	_emit(EV_POWER, p.x, p.y, p.shield_share)


## Middle mouse: fires the special weapon if it has ammo and is not cooling down.
func fire_special() -> void:
	var p := player
	var s := p.special
	if s == null or not p.alive or state != STATE_PLAYING:
		_emit(EV_SPECIAL, p.x, p.y, -1.0)
		return
	if s.cooldown > 0.0:
		return
	if s.ammo <= 0:
		_emit(EV_SPECIAL, p.x, p.y, 0.0)
		return
	s.ammo -= 1
	s.cooldown = s.cooldown_time
	_emit(EV_SPECIAL, p.x, p.y, 1.0)
	if s.shockwave:
		# Wipe every enemy bullet and hit every enemy on screen.
		ebul.clear()
		for e in enemies:
			if e.alive and e.y > -HALF_H - e.radius:
				_damage_enemy(e, s.shockwave_damage, s.dtype)
		_emit(EV_SHOCKWAVE, p.x, p.y, 70.0)
		return
	# Homing volleys spread over the nearest enemies, one target each where possible.
	var targets: Array = []
	if s.homing > 0.0:
		for e in enemies:
			if e.alive and e.y > -HALF_H:
				targets.append([(e.x - p.x) * (e.x - p.x) + (e.y - p.y) * (e.y - p.y), e.slot])
		targets.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var n := s.volley
	for k in n:
		var sx := p.x
		var sy := p.y
		var vx := 0.0
		var vy := 0.0
		if s.behind:
			sx += (k - (n - 1) * 0.5) * s.spacing
			sy += 3.0
			vy = s.drift
		else:
			var ang := 0.0
			if n > 1:
				ang = s.spread * (float(k) / float(n - 1) - 0.5)
			sy -= 3.0
			vx = sin(ang) * s.speed
			vy = -cos(ang) * s.speed
		var i := pbul.spawn(sx, sy, vx, vy, s.radius, s.damage, s.dtype, s.kind, s.lifetime, 0)
		if i < 0:
			break
		var tslot := -1
		var tuid := 0
		if not targets.is_empty():
			tslot = targets[k % targets.size()][1]
			tuid = enemies[tslot].uid
		pbul.set_extra(i, s.splash, s.homing, s.wander, s.fuse if s.fuse > 0.0 else -1.0, s.proximity, s.burst, tslot, tuid)
		pbul.has_extra[i] = 2   # special: not counted for accuracy


func step(dt: float) -> void:
	time += dt
	# The enemy side runs on its own clock, which an endless level winds up each round. The
	# ground goes with it, so things lying on it (fire patches) still move with the ground.
	var edt := dt * pace
	scroll += scroll_speed * edt * (1.0 + climb * climb * 5.0)     # the ground streams past as the ship accelerates
	if state == STATE_DEAD:
		_dead_timer -= dt
		if _dead_timer <= 0.0 and restart_on_death:
			restart()
			return
	if walls_on:
		_update_walls()
	if state == STATE_PLAYING:
		_clock += dt
	_step_player(dt)
	_step_spawner(edt)
	_step_enemies(edt)
	_step_pickups(dt)
	_step_player_bullets(dt)
	_step_enemy_bullets(edt)
	if not _pending_spawns.is_empty():
		_release_pending_spawns()


# ---------------------------------------------------------------- player

func _step_player(dt: float) -> void:
	var p := player
	p.ox = p.x
	p.oy = p.y
	if not p.alive:
		return
	if p.invulnerable > 0.0:
		p.invulnerable -= dt

	# The aim point moves with the mouse; the ship chases it within its speed and acceleration.
	if climb > 0.0:
		# Leaving: the controls are out of the pilot's hands; the ship lines up and pulls ahead.
		p.tx = lerpf(p.tx, 0.0, minf(1.0, dt * 1.6))
		p.ty = lerpf(p.ty, 14.0 - climb * 34.0, minf(1.0, dt * 1.6))
		in_fire_1 = false
		in_fire_2 = false
		p.invulnerable = maxf(p.invulnerable, 0.5)
	elif in_absolute:
		p.tx = in_target.x
		p.ty = in_target.y
	else:
		p.tx += in_move.x
		p.ty += in_move.y
	in_move = Vector2.ZERO
	var margin := 2.0
	var x_lo := -HALF_W + margin
	var x_hi := HALF_W - margin
	if walls_on:
		# The walls push the ship in; they do not hurt it.
		var row := _wall_row(p.y)
		x_lo = maxf(x_lo, wall_left[row] + margin)
		x_hi = minf(x_hi, wall_right[row] - margin)
	p.tx = clampf(p.tx, x_lo, x_hi)
	p.ty = clampf(p.ty, -HALF_H + margin, HALF_H - margin)

	var to_x := p.tx - p.x
	var to_y := p.ty - p.y
	var want_x := to_x * p.follow_gain
	var want_y := to_y * p.follow_gain
	var want_len := sqrt(want_x * want_x + want_y * want_y)
	if want_len > p.max_speed:
		var k := p.max_speed / want_len
		want_x *= k
		want_y *= k
	var dvx := want_x - p.vx
	var dvy := want_y - p.vy
	var dv := sqrt(dvx * dvx + dvy * dvy)
	var max_dv := p.accel * dt
	if dv > max_dv:
		var k2 := max_dv / dv
		dvx *= k2
		dvy *= k2
	p.vx += dvx
	p.vy += dvy
	p.x = clampf(p.x + p.vx * dt, x_lo, x_hi)
	p.y = clampf(p.y + p.vy * dt, -HALF_H + margin, HALF_H - margin)

	# Reactor: the shield share recharges shields, the weapon share fills the weapon pool.
	var weapon_share := 1.0 - p.shield_share
	if p.shield_timer > 0.0:
		p.shield_timer -= dt
	elif p.shield < p.shield_max:
		p.shield = minf(p.shield_max, p.shield + shield_recharge_rate() * dt)
	p.pool = minf(p.pool_max, p.pool + p.reactor_output * weapon_share * dt)

	if p.weapons[0] != null:
		_step_weapon(p.weapons[0], in_fire_1 or stress, 0, weapon_share, dt)
	if p.weapons[1] != null:
		_step_weapon(p.weapons[1], in_fire_2 or stress, 1, weapon_share, dt)
	if p.special != null and p.special.cooldown > 0.0:
		p.special.cooldown -= dt


## Shield points per second at the current split.
func shield_recharge_rate() -> float:
	var p := player
	return p.shield_recharge * p.shield_share * _recharge_scale * (p.reactor_output / _ref_output)


func _step_weapon(w: WeaponState, firing: bool, slot: int, weapon_share: float, dt: float) -> void:
	var p := player
	if w.spin_up > 0.0:
		w.spin = move_toward(w.spin, 1.0 if (firing and not w.overheated) else 0.0, dt / w.spin_up)
	if w.heat > 0.0:
		w.heat = maxf(0.0, w.heat - w.heat_dissipation * dt)
	if w.overheated and w.heat <= w.heat_capacity * w.overheat_recover:
		w.overheated = false
	if w.cooldown > 0.0:
		w.cooldown -= dt
	# "Low power" is only true while the pool cannot pay for the next shot.
	if w.starved and p.pool >= w.energy_per_shot * (dt if w.behaviour == WeaponState.BEAM else 1.0):
		w.starved = false
	if w.behaviour == WeaponState.BEAM:
		_step_beam(w, firing and not w.overheated, slot, weapon_share, dt)
		return
	if w.behaviour == WeaponState.RAIL:
		_step_rail(w, firing and not w.overheated, slot, weapon_share, dt, stress)
		return
	if not firing or w.overheated:
		if w.cooldown < 0.0:
			w.cooldown = 0.0
		return

	while w.cooldown <= 0.0:
		var rate := w.current_rate(weapon_share)
		if p.pool >= w.energy_per_shot:
			p.pool -= w.energy_per_shot
			w.starved = false
		else:
			# Out of energy: keep firing, but slowly.
			rate *= _starved_mult
			w.starved = true
		w.cooldown += 1.0 / maxf(rate, 0.01)

		var dmg := w.current_damage(weapon_share)
		var count := w.projectiles
		for k in count:
			var angle := 0.0
			var offset := 0.0
			if count > 1:
				var f := float(k) / float(count - 1) - 0.5
				angle = w.spread * f
				offset = w.spacing * f * float(count - 1)
			if w.random_spread > 0.0:
				angle += _rng.randf_range(-0.5, 0.5) * w.random_spread
			var i := pbul.spawn(p.x + w.muzzle_x + offset, p.y + w.muzzle_y, sin(angle) * w.speed, -cos(angle) * w.speed,
					w.radius, dmg, w.dtype, w.kind, w.lifetime, w.pierce)
			if i >= 0 and w.splash > 0.0:
				pbul.set_extra(i, w.splash, 0.0, 0.0, -1.0, 0.0, -1, -1, 0)
			shots_fired += 1
		_emit(EV_SHOT, p.x + w.muzzle_x, p.y + w.muzzle_y, slot)

		if w.heat_capacity > 0.0:
			w.heat += w.heat_per_shot
			if w.heat >= w.heat_capacity:
				w.heat = w.heat_capacity
				w.overheated = true
				break


## Applies damage to the player: shield first (with bleed-through and reflection), then armor.
## Continuous beam. Damage and energy are per second. A sweeping beam (phaser) swings
## from side to side; `pierce` is how many enemies it passes through before stopping.
func _step_beam(w: WeaponState, firing: bool, slot: int, weapon_share: float, dt: float) -> void:
	var p := player
	if not firing:
		w.beam_on = false
		return
	var mult := 1.0
	var need := w.energy_per_shot * dt
	if p.pool >= need:
		p.pool -= need
		w.starved = false
	else:
		p.pool = 0.0
		w.starved = true
		mult = _starved_mult
	w.sweep_t += dt * w.sweep_speed
	var ang := w.sweep * sin(w.sweep_t)
	var ox := p.x + w.muzzle_x
	var oy := p.y + w.muzzle_y
	var dx := sin(ang)
	var dy := -cos(ang)
	# The beam ends at the top of the playfield or at its range.
	var reach := minf(w.beam_range, (oy + HALF_H + 4.0) / maxf(-dy, 0.05))
	var hits := _line_hits(ox, oy, dx, dy, reach, w.beam_width * 0.5)
	var dmg := w.current_damage(weapon_share) * mult * dt
	var limit := mini(hits.size(), w.pierce + 1)
	for k in limit:
		_damage_enemy(enemies[hits[k][1]], dmg, w.dtype, w.armor_pierce)
	w.beam_len = reach
	if hits.size() > w.pierce:
		w.beam_len = hits[w.pierce][0]
	w.beam_on = true
	w.beam_angle = ang
	w.hit_timer -= dt
	if limit > 0 and w.hit_timer <= 0.0:
		w.hit_timer = 0.05
		_emit(EV_HIT, ox + dx * w.beam_len, oy + dy * w.beam_len, w.dtype)
	w.sound_timer -= dt
	if w.sound_timer <= 0.0:
		w.sound_timer = 0.13
		_emit(EV_SHOT, ox, oy, slot)
	# Accuracy: every 0.1 s of beam counts as one shot, a hit if it touched anything.
	w.accuracy_hit = w.accuracy_hit or limit > 0
	w.accuracy_timer += dt
	if w.accuracy_timer >= 0.1:
		w.accuracy_timer -= 0.1
		shots_fired += 1
		if w.accuracy_hit:
			shots_hit += 1
		w.accuracy_hit = false


## Railgun: hold to charge, release to fire an instant straight shot. A full charge gives full
## power; letting go early still fires, but weaker (power = charge fraction ^ charge_exponent,
## so with the default exponent 75% charge gives 50% power). Power scales damage, the number
## of enemies pierced and the energy used. `auto` fires as soon as it is charged (stress test).
func _step_rail(w: WeaponState, firing: bool, slot: int, weapon_share: float, dt: float, auto: bool = false) -> void:
	var p := player
	if firing:
		# Charging only starts once the weapon has cycled from the previous shot.
		if w.cooldown <= 0.0:
			w.charge = minf(w.charge + dt, w.charge_time)
		if not (auto and w.charge >= w.charge_time):
			return
	if w.charge <= 0.0:
		return
	var frac := clampf(w.charge / maxf(w.charge_time, 0.001), 0.0, 1.0)
	w.charge = 0.0
	if frac < 0.05:
		return
	var power := pow(frac, w.charge_exponent)
	var rate := w.current_rate(weapon_share)
	var cost := w.energy_per_shot * power
	if p.pool >= cost:
		p.pool -= cost
		w.starved = false
	else:
		rate *= _starved_mult
		w.starved = true
	w.cooldown = 1.0 / maxf(rate, 0.01)
	var ox := p.x + w.muzzle_x
	var oy := p.y + w.muzzle_y
	var reach := oy + HALF_H + 4.0
	var hits := _line_hits(ox, oy, 0.0, -1.0, reach, w.beam_width * 0.5)
	var pierce := roundi(w.pierce * power)
	var limit := mini(hits.size(), pierce + 1)
	var dmg := w.current_damage(weapon_share) * power
	for k in limit:
		var e := enemies[hits[k][1]]
		_emit(EV_HIT, e.x, e.y + e.radius * 0.5, w.dtype)
		_damage_enemy(e, dmg, w.dtype, w.armor_pierce)
	var length := reach
	if hits.size() > pierce:
		length = hits[pierce][0]
	shots_fired += 1
	if limit > 0:
		shots_hit += 1
	_emit(EV_RAIL, ox, oy, length)
	_emit(EV_SHOT, ox, oy, slot)


## Parts (turrets) sit on top of their parent's hull. A shot that is over the hull but on its way
## to one of the parts keeps going, so every turret can be hit by every weapon, front or rear.
func _heading_for_part(e: Enemy, x: float, y: float, vx: float, vy: float, r: float) -> bool:
	var sp := sqrt(vx * vx + vy * vy)
	if sp < 0.001:
		return false
	var dx := vx / sp
	var dy := vy / sp
	for slot in e.part_slots:
		var c := enemies[slot]
		if not c.alive or c.parent_slot != e.slot or c.parent_uid != e.uid:
			continue
		var rx := c.x - x
		var ry := c.y - y
		if rx * dx + ry * dy >= -c.radius and absf(rx * dy - ry * dx) <= c.radius + r:
			return true
	return false


## True if a circle of radius r at (x, y) touches any of the enemy's hit circles.
func _touches(e: Enemy, x: float, y: float, r: float) -> bool:
	var t := e.type
	if t.hit_count == 1:
		var dx := e.x + t.hit[0] - x
		var dy := e.y + t.hit[1] - y
		var rr := t.hit[2] + r
		return dx * dx + dy * dy <= rr * rr
	var h := t.hit
	for k in t.hit_count:
		var dx2 := e.x + h[k * 3] - x
		var dy2 := e.y + h[k * 3 + 1] - y
		var rr2 := h[k * 3 + 2] + r
		if dx2 * dx2 + dy2 * dy2 <= rr2 * rr2:
			return true
	return false


## Enemies touched by a line from (ox, oy) along the unit direction (dx, dy), nearest first,
## as [distance along the line, slot] pairs. half_width widens the line.
func _line_hits(ox: float, oy: float, dx: float, dy: float, reach: float, half_width: float) -> Array:
	_beam_hits.clear()
	for e in enemies:
		if not e.alive:
			continue
		var h := e.type.hit
		var nearest := INF
		for k in e.type.hit_count:
			var rad := h[k * 3 + 2]
			var rx := e.x + h[k * 3] - ox
			var ry := e.y + h[k * 3 + 1] - oy
			var along := rx * dx + ry * dy
			if along < -rad or along > reach + rad:
				continue
			if absf(rx * dy - ry * dx) <= rad + half_width:
				nearest = minf(nearest, maxf(along - rad * 0.5, 0.0))
		if nearest < INF:
			_beam_hits.append([nearest, e.slot])
	if _beam_hits.size() > 1:
		# A hull does not shield its own parts: if the line also crosses one of an enemy's parts,
		# the part takes the hit and the hull underneath is left out.
		var k := 0
		while k < _beam_hits.size():
			var owner := enemies[_beam_hits[k][1]]
			var covered := false
			if owner.parts_alive > 0:
				for other: Array in _beam_hits:
					var c := enemies[other[1]]
					if c.parent_slot == owner.slot and c.parent_uid == owner.uid:
						covered = true
						break
			if covered:
				_beam_hits.remove_at(k)
			else:
				k += 1
		_beam_hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return _beam_hits


func damage_player(amount: float, dtype: int, from_slot: int = -1) -> void:
	var p := player
	if not p.alive or invincible or stress or p.invulnerable > 0.0:
		return
	var to_hull := amount
	if p.shield > 0.0:
		var bleed := amount * p.shield_bleed
		var to_shield := amount - bleed
		var absorbed := minf(p.shield, to_shield)
		p.shield -= absorbed
		to_hull = bleed + (to_shield - absorbed)
		_emit(EV_SHIELD_HIT, p.x, p.y, absorbed)
		if p.shield_reflect > 0.0 and absorbed > 0.0:
			_reflect(absorbed * p.shield_reflect, dtype, from_slot)
	p.shield_timer = p.shield_delay
	if to_hull > 0.0:
		var dealt := minf(to_hull * (1.0 - p.resist[dtype]), p.armor)
		p.armor -= dealt
		hull_damage_taken += dealt
		_emit(EV_HULL_HIT, p.x, p.y, dealt)
		if p.armor <= 0.0:
			p.armor = 0.0
			p.alive = false
			state = STATE_DEAD
			_dead_timer = 2.5
			_emit(EV_PLAYER_DEAD, p.x, p.y, 0.0)
			_emit(EV_EXPLOSION, p.x, p.y, 7.0)


func _reflect(amount: float, dtype: int, from_slot: int) -> void:
	var target: Enemy = null
	if from_slot >= 0 and enemies[from_slot].alive:
		target = enemies[from_slot]
	else:
		var best := INF
		for e in enemies:
			if e.alive:
				var d := (e.x - player.x) * (e.x - player.x) + (e.y - player.y) * (e.y - player.y)
				if d < best:
					best = d
					target = e
	if target != null:
		_damage_enemy(target, amount, dtype)


# ---------------------------------------------------------------- enemies

func spawn_enemy(type: EnemyType, sx: float, move_override: MovePattern = null) -> Enemy:
	if _free_count <= 0:
		return null
	_free_count -= 1
	var e := enemies[_free[_free_count]]
	_uid += 1
	e.uid = _uid
	e.alive = true
	e.type = type
	e.move = move_override if move_override != null else type.move
	e.max_hp = type.hp * _hp_scale * _d_hp
	e.hp = e.max_hp
	e.radius = type.radius
	e.spawn_x = sx
	e.x = sx
	e.y = -HALF_H - type.radius - 2.0
	e.ox = e.x
	e.oy = e.y
	e.vx = 0.0
	e.vy = 0.0
	e.t = 0.0
	e.phase = 0
	e.phase_t = 0.0
	e.path_i = 0
	e.hit_time = -10.0
	e.is_boss = false
	e.spawn_time = level_time
	e.phase_index = 0
	e.parent_slot = -1
	e.parts_alive = 0
	e.part_slots.clear()
	e.shield_mult = 1.0
	e.dmg_acc = 0.0
	e.dmg_timer = 0.0
	_set_attacks(e, type.attacks)
	enemy_count += 1
	# Destructible parts (turrets, weak points) are enemies of their own that ride along.
	for part: Array in type.parts:
		if not _enemy_types.has(part[0]):
			push_warning("Enemy %s: unknown part '%s'" % [type.id, part[0]])
			continue
		var c := spawn_enemy(_enemy_types[part[0]], sx + float(part[1]))
		if c == null:
			break
		c.parent_slot = e.slot
		c.parent_uid = e.uid
		e.part_slots.append(c.slot)
		c.off_x = part[1]
		c.off_y = part[2]
		c.y = e.y + c.off_y
		c.oy = c.y
		e.parts_alive += 1
		spawned_total += 1
	return e


func _set_attacks(e: Enemy, list: Array[AttackPattern]) -> void:
	e.attacks = list
	for k in list.size():
		e.attack_cd[k] = list[k].first_delay
		e.attack_angle[k] = PI * 0.5
		e.burst_left[k] = 0


func _free_enemy(e: Enemy) -> void:
	e.alive = false
	_free[_free_count] = e.slot
	_free_count += 1
	enemy_count -= 1


func _step_spawner(dt: float) -> void:
	if stress:
		while enemy_count < stress_target and not _enemy_type_list.is_empty():
			var t := _enemy_type_list[_rng.randi() % _enemy_type_list.size()]
			var e := spawn_enemy(t, _rng.randf_range(-HALF_W + 5.0, HALF_W - 5.0))
			if e == null:
				break
			for k in e.attacks.size():
				e.attack_cd[k] = _rng.randf_range(0.2, 1.4)
		return
	level_time += dt
	# Scroll speed changes ease in over about a second.
	while _scroll_ptr < _scroll_changes.size() and _scroll_changes[_scroll_ptr][0] <= level_time:
		_scroll_target = _scroll_changes[_scroll_ptr][1]
		_scroll_ptr += 1
	if scroll_speed != _scroll_target:
		scroll_speed = move_toward(scroll_speed, _scroll_target, maxf(absf(_scroll_target - scroll_speed), 2.0) * dt)
	while _spawn_ptr < _spawns.size() and _spawns[_spawn_ptr][0] <= level_time:
		var s: Array = _spawns[_spawn_ptr]
		# Waves are written for the full width; between walls they are drawn together to fit.
		var sx: float = s[2]
		if walls_on:
			sx *= clampf((wall_right[0] - 3.0) / (HALF_W - 5.0), 0.3, 1.0)
		var e := spawn_enemy(s[1], sx, s[3])
		if e != null:
			spawned_total += 1
			if s[4]:
				e.is_boss = true
				boss_spawned = true
				boss = e
		_spawn_ptr += 1
	if _loop:
		if level_time >= _loop_length:
			level_time -= _loop_length
			_spawn_ptr = 0
			_scroll_ptr = 0
			loop_index += 1
			_hp_scale *= _hp_scale_per_loop
			_dmg_scale *= _dmg_scale_per_loop
			pace = minf(pace * _pace_per_loop, PACE_MAX)
	elif state == STATE_PLAYING and _spawn_ptr >= _spawns.size() and enemy_count == 0 and not _spawns.is_empty():
		# Every wave has been destroyed or has left: the stage is over.
		state = STATE_CLEAR
		clear_time = 0.0
		_emit(EV_STAGE_CLEAR, player.x, player.y, 0.0)
	elif state == STATE_CLEAR:
		clear_time += dt
		if exit_style == "climb" and player.alive:
			climb = clampf((clear_time - CLIMB_START) / CLIMB_TIME, 0.0, 1.0)


func _step_enemies(dt: float) -> void:
	var p := player
	for c in NCOL:
		_col_count[c] = 0
	# Shield projectors: collect them first, then every enemy checks whether it is covered.
	_auras.clear()
	for e in enemies:
		if e.alive and e.type.aura_radius > 0.0:
			_auras.append(e.x)
			_auras.append(e.y)
			_auras.append(e.type.aura_radius * e.type.aura_radius)
			_auras.append(e.type.aura_mult)
			_auras.append(e.slot)
			_auras.append(e.type.aura_rate)
	var aura_n := _auras.size() / 6
	for e in enemies:
		if not e.alive:
			continue
		var t := e.type
		var m := e.move
		e.ox = e.x
		e.oy = e.y
		e.t += dt
		e.shield_mult = 1.0
		e.rate_mult = 1.0
		for k in aura_n:
			if int(_auras[k * 6 + 4]) != e.slot:
				var ax := _auras[k * 6] - e.x
				var ay := _auras[k * 6 + 1] - e.y
				if ax * ax + ay * ay <= _auras[k * 6 + 2]:
					e.shield_mult = minf(e.shield_mult, _auras[k * 6 + 3])
					e.rate_mult = maxf(e.rate_mult, _auras[k * 6 + 5])
		# Regeneration starts a moment after the last hit.
		if t.regen > 0.0 and e.hp < e.max_hp and time - e.hit_time > t.regen_delay:
			e.hp = minf(e.max_hp, e.hp + t.regen * dt)
		if e.dmg_acc > 0.0:
			e.dmg_timer -= dt
			if e.dmg_timer <= 0.0:
				_emit(EV_DAMAGE, e.x, e.y - e.radius, e.dmg_acc)
				e.dmg_acc = 0.0
				e.dmg_timer = 0.25

		if e.parent_slot >= 0:
			# A part: glued to its parent, and it goes when the parent goes.
			var parent := enemies[e.parent_slot]
			if not parent.alive or parent.uid != e.parent_uid:
				_emit(EV_EXPLOSION, e.x, e.y, e.radius)
				_free_enemy(e)
				continue
			e.x = parent.x + e.off_x
			e.y = parent.y + e.off_y
		else:
			_move_enemy(e, t, m, p, dt)
			if walls_on:
				var row := _wall_row(e.y)
				var held := clampf(e.x, wall_left[row] + e.radius * 0.8, wall_right[row] - e.radius * 0.8)
				if held != e.x:
					e.x = held
					# A path point inside the wall cannot be reached: go on to the next one.
					if m.type == MovePattern.PATH and e.path_i < m.points.size() and absf(m.points[e.path_i].y - e.y) < 0.5:
						e.path_i += 1

		if not t.stays and e.parent_slot < 0 and (e.y > HALF_H + e.radius + 4.0 or absf(e.x) > HALF_W + 30.0):
			escaped += 1
			_free_enemy(e)
			continue

		# Attacks
		if p.alive and e.y > -HALF_H:
			for k in e.attacks.size():
				var cd := e.attack_cd[k] - dt
				if cd <= 0.0:
					var a := e.attacks[k]
					_enemy_fire(e, a, k)
					if a.burst > 1:
						if e.burst_left[k] <= 0:
							e.burst_left[k] = a.burst
						e.burst_left[k] -= 1
						cd += a.burst_interval if e.burst_left[k] > 0 else a.interval / (_d_fire_rate * e.rate_mult)
					else:
						cd += a.interval / (_d_fire_rate * e.rate_mult)
				e.attack_cd[k] = cd

		# Body collision with the player
		if p.alive:
			if _touches(e, p.x, p.y, p.radius):
				damage_player(t.collision_damage * _d_damage * _dmg_scale, 1, e.slot)
				_damage_enemy(e, p.ram_damage, 1)
				if not e.alive:
					continue

		# Broadphase registration
		var c0 := int((e.x - t.extent - 2.0 - COL_X0) / COL_W)
		var c1 := int((e.x + t.extent + 2.0 - COL_X0) / COL_W)
		if c0 < 0:
			c0 = 0
		if c1 >= NCOL:
			c1 = NCOL - 1
		for c in range(c0, c1 + 1):
			var cn := _col_count[c]
			if cn < MAX_PER_COL:
				_col_items[c * MAX_PER_COL + cn] = e.slot
				_col_count[c] = cn + 1


func _move_enemy(e: Enemy, t: EnemyType, m: MovePattern, p: PlayerShip, dt: float) -> void:
	match m.type:
		MovePattern.SINE:
			e.y += t.speed * dt
			e.x = e.spawn_x + m.amplitude * sin(e.t * m.frequency * TAU)
		MovePattern.ZIGZAG:
			e.y += t.speed * dt
			# Triangle wave between -width and +width.
			var ph := fposmod(e.t / m.period, 1.0)
			e.x = e.spawn_x + m.width * (4.0 * absf(ph - 0.5) - 1.0)
		MovePattern.SWOOP_HOLD:
			if e.phase == 0:
				# Arrive fast, ease into the hold line.
				var remaining := m.hold_y - e.y
				e.y += t.speed * clampf(remaining * 0.12, 0.15, 1.6) * dt
				if remaining <= 0.3:
					e.phase = 1
					e.phase_t = 0.0
			elif e.phase == 1:
				e.phase_t += dt
				e.x = e.spawn_x + m.drift * sin(e.phase_t * 0.7)
				if e.phase_t >= m.hold_time and not stress and not t.stays:
					e.phase = 2
			else:
				e.y += t.speed * 1.5 * dt
		MovePattern.DIVE:
			if e.phase == 0:
				e.y += t.speed * dt
				if e.t >= m.delay:
					# Commit to a straight run at where the player is right now.
					var ddx := p.x - e.x
					var ddy := maxf(p.y - e.y, 10.0)
					var dl := sqrt(ddx * ddx + ddy * ddy)
					e.vx = ddx / dl * m.dive_speed
					e.vy = ddy / dl * m.dive_speed
					e.phase = 1
			else:
				e.x += e.vx * dt
				e.y += e.vy * dt
		MovePattern.CIRCLE:
			if e.phase == 0:
				e.y += t.speed * dt
				if e.y >= m.center_y:
					e.phase = 1
					e.phase_t = 0.0
			elif e.phase == 1:
				e.phase_t += dt
				var ang := e.phase_t * m.angular_speed
				e.x = e.spawn_x + m.radius * sin(ang)
				e.y = m.center_y + m.radius * (1.0 - cos(ang))
				if e.phase_t >= m.time and not stress and not t.stays:
					e.phase = 2
			else:
				e.y += t.speed * 1.5 * dt
		MovePattern.PATH:
			if e.path_i < m.points.size():
				var target := m.points[e.path_i]
				var tx := e.spawn_x + target.x - e.x
				var ty := target.y - e.y
				var dist := sqrt(tx * tx + ty * ty)
				var step_len := t.speed * dt
				if dist <= step_len:
					e.x += tx
					e.y += ty
					e.path_i += 1
				else:
					e.x += tx / dist * step_len
					e.y += ty / dist * step_len
			else:
				e.y += t.speed * dt
		_:
			e.y += t.speed * dt


func _enemy_fire(e: Enemy, a: AttackPattern, k: int) -> void:
	if a.type == AttackPattern.SPAWN:
		# Carriers: launch other enemies from where the carrier is.
		if not _enemy_types.has(a.spawn_id):
			return
		for i in a.count:
			var c := spawn_enemy(_enemy_types[a.spawn_id], e.x + (i - (a.count - 1) * 0.5) * 7.0,
					_move_patterns.get(a.spawn_move, null))
			if c == null:
				return
			c.y = e.y + e.radius
			c.oy = c.y
			spawned_total += 1
		return
	var count := a.count
	var base := 0.0
	var step := 0.0
	match a.type:
		AttackPattern.RING:
			base = e.attack_angle[k]
			e.attack_angle[k] = base + a.rotate
			step = TAU / float(count)
		AttackPattern.FAN_DOWN:
			base = PI * 0.5
		_:
			base = atan2(player.y - e.y, player.x - e.x)
	if a.type != AttackPattern.RING and count > 1:
		step = a.spread / float(count - 1)
		base -= a.spread * 0.5
	if stress:
		# Stress test: every shot becomes a full ring.
		count = 10
		step = TAU / 10.0
	var spd := a.bullet_speed * _d_bullet_speed
	var dmg := a.damage * _d_damage * _dmg_scale
	for i in count:
		var ang := base + step * i
		var bi := ebul.spawn(e.x, e.y, cos(ang) * spd, sin(ang) * spd, a.bullet_radius, dmg, a.dtype, a.bullet_kind, a.bullet_lifetime, e.slot)
		if bi >= 0 and a.homing > 0.0:
			# Homing shot: `turn` is its steering rate.
			ebul.has_extra[bi] = 2
			ebul.turn[bi] = a.homing
		if bi >= 0 and a.persist:
			# A lingering hazard: `fuse` counts down to its next damage tick. It is lobbed at where the
			# ship is now and lands there; `turn` is the time it has left in the air.
			ebul.has_extra[bi] = 1
			ebul.fuse[bi] = 0.0
			ebul.turn[bi] = clampf(Vector2(player.x - e.x, player.y - e.y).length() / maxf(spd, 1.0), 0.45, 2.6)


## Pods that burst: their brood appears where the pod died, scattering outwards.
func _release_pending_spawns() -> void:
	for ps: Array in _pending_spawns:
		var count: int = ps[3]
		for k in count:
			var a := TAU * k / float(count)
			var c := spawn_enemy(ps[0], clampf(float(ps[1]) + cos(a) * 4.0, -HALF_W + 3.0, HALF_W - 3.0))
			if c == null:
				break
			c.y = float(ps[2]) + sin(a) * 3.0
			c.oy = c.y
			c.t = _rng.randf() * 2.0   # desynchronise their weaving
			spawned_total += 1
	_pending_spawns.clear()


## A weapon explosion: damages every enemy within radius of (x, y).
func _explode(x: float, y: float, radius: float, dmg: float, dtype: int) -> void:
	for e in enemies:
		if not e.alive:
			continue
		if _touches(e, x, y, radius):
			_damage_enemy(e, dmg, dtype)
	_emit(EV_SPLASH, x, y, radius)


## A bullet with extras goes off: a cluster burst (spawned after the bullet loop) or an explosion.
## `struck` is the enemy it hit, if any; bomblets do not hit that one again straight away.
func _detonate(i: int, struck: int = -1) -> void:
	var b := pbul
	if b.burst[i] >= 0:
		_pending_bursts.append(b.x[i])
		_pending_bursts.append(b.y[i])
		_pending_bursts.append(b.burst[i])
		_pending_bursts.append(struck)
	# The shell itself explodes too (a cluster bomb's casing as well as its bomblets).
	if b.splash[i] > 0.0:
		_explode(b.x[i], b.y[i], b.splash[i], b.damage[i], b.dtype[i])


func _spawn_pending_bursts() -> void:
	var n := _pending_bursts.size() / 4
	for k in n:
		var bx := _pending_bursts[k * 4]
		var by := _pending_bursts[k * 4 + 1]
		var d: Dictionary = _bursts[int(_pending_bursts[k * 4 + 2])]
		var struck := int(_pending_bursts[k * 4 + 3])
		var count: int = d["count"]
		for j in count:
			var ang := TAU * (float(j) + _rng.randf()) / float(count)
			var sp: float = d["speed"] * _rng.randf_range(0.6, 1.0)
			var i := pbul.spawn(bx, by, cos(ang) * sp, sin(ang) * sp, 1.0, d["damage"], 2, d["kind"], d["lifetime"] + 0.5, 0)
			if i < 0:
				break
			pbul.set_extra(i, d["splash"], 0.0, 0.0, d["lifetime"] * _rng.randf_range(0.8, 1.0), 0.0, -1, -1, 0)
			pbul.has_extra[i] = 2
			pbul.last_hit[i] = struck
	_pending_bursts.clear()


## Steering, fuses and proximity triggers for bullets with extras. Returns true if it went off.
func _step_extra(i: int, dt: float) -> bool:
	var b := pbul
	if b.turn[i] > 0.0:
		var slot := b.target[i]
		if slot < 0 or not enemies[slot].alive or enemies[slot].uid != b.target_uid[i]:
			slot = -1
			var best := INF
			for e in enemies:
				if e.alive and e.y > -HALF_H:
					var d := (e.x - b.x[i]) * (e.x - b.x[i]) + (e.y - b.y[i]) * (e.y - b.y[i])
					if d < best:
						best = d
						slot = e.slot
			b.target[i] = slot
			if slot >= 0:
				b.target_uid[i] = enemies[slot].uid
		if slot >= 0:
			var e := enemies[slot]
			var cur := atan2(b.vy[i], b.vx[i])
			var want := atan2(e.y - b.y[i], e.x - b.x[i])
			var diff := wrapf(want - cur, -PI, PI)
			var turn := clampf(diff, -b.turn[i] * dt, b.turn[i] * dt)
			var sp := sqrt(b.vx[i] * b.vx[i] + b.vy[i] * b.vy[i])
			b.vx[i] = cos(cur + turn) * sp
			b.vy[i] = sin(cur + turn) * sp
	if b.wander[i] > 0.0:
		var a := atan2(b.vy[i], b.vx[i]) + _rng.randf_range(-1.0, 1.0) * b.wander[i] * dt
		var sp2 := sqrt(b.vx[i] * b.vx[i] + b.vy[i] * b.vy[i])
		b.vx[i] = cos(a) * sp2
		b.vy[i] = sin(a) * sp2
	if b.fuse[i] >= 0.0:
		b.fuse[i] -= dt
		if b.fuse[i] <= 0.0:
			_detonate(i)
			return true
	if b.prox[i] > 0.0:
		var r := b.prox[i]
		for e in enemies:
			if e.alive and _touches(e, b.x[i], b.y[i], r):
				_detonate(i)
				return true
	return false


## armor_pierce (0..1) is the share of a positive resistance the hit ignores.
func _damage_enemy(e: Enemy, amount: float, dtype: int, armor_pierce: float = 0.0) -> void:
	if not e.alive:
		return
	var t := e.type
	var resist := t.resist[dtype]
	if resist > 0.0:
		resist *= 1.0 - armor_pierce
	var dealt := amount * (1.0 - resist) * e.shield_mult
	if e.parts_alive > 0:
		dealt *= t.protected_mult
	e.hp -= dealt
	e.dmg_acc += dealt
	e.hit_time = time
	if e.hp <= 0.0:
		if e.dmg_acc > 0.0:
			_emit(EV_DAMAGE, e.x, e.y - e.radius, e.dmg_acc)
		if e.is_boss:
			boss_killed = true
			boss_kill_time = level_time - e.spawn_time
			# Its guns fall silent: every shot in the air is gone.
			ebul.clear()
			_emit(EV_BOSS_DEATH, e.x, e.y, e.slot)
		if e == boss:
			boss = null
		if e.parent_slot >= 0 and enemies[e.parent_slot].alive and enemies[e.parent_slot].uid == e.parent_uid:
			enemies[e.parent_slot].parts_alive -= 1
		kills += 1
		score += t.credits * 10
		credits += t.credits
		for d: Array in t.drops:
			if _rng.randf() < float(d[2]):
				_spawn_pickup(e.x, e.y, d[0], d[1])
		if t.death_spawn_count > 0 and _enemy_types.has(t.death_spawn):
			_pending_spawns.append([_enemy_types[t.death_spawn], e.x, e.y, t.death_spawn_count])
		_emit(EV_EXPLOSION, e.x, e.y, e.radius)
		_free_enemy(e)
		return
	# Boss phases: crossing a health threshold swaps the attack set (and optionally the movement).
	while e.phase_index < t.phases.size() and e.hp <= e.max_hp * float(t.phases[e.phase_index][0]):
		var ph: Array = t.phases[e.phase_index]
		e.phase_index += 1
		_set_attacks(e, ph[1])
		if ph[2] != null:
			e.move = ph[2]
			e.phase = 0
			e.phase_t = 0.0
			e.spawn_x = e.x
		_emit(EV_PHASE, e.x, e.y, e.radius)


# ---------------------------------------------------------------- pickups

func _spawn_pickup(x: float, y: float, type: int, value: float) -> void:
	if pickup_count >= MAX_PICKUPS:
		return
	var i := pickup_count
	pickup_x[i] = clampf(x + _rng.randf_range(-2.0, 2.0), -HALF_W + 3.0, HALF_W - 3.0)
	if walls_on:
		var row := _wall_row(y)
		pickup_x[i] = clampf(pickup_x[i], wall_left[row] + 3.0, wall_right[row] - 3.0)
	pickup_y[i] = y
	pickup_type[i] = type
	pickup_value[i] = value
	pickup_count += 1


## Pickups drift down the screen, slide towards a nearby ship and are collected on touch.
func _step_pickups(dt: float) -> void:
	var p := player
	var i := 0
	while i < pickup_count:
		pickup_y[i] += PICKUP_DRIFT * dt
		var gone := pickup_y[i] > HALF_H + 6.0
		if not gone and p.alive:
			var dx := p.x - pickup_x[i]
			var dy := p.y - pickup_y[i]
			var d := sqrt(dx * dx + dy * dy)
			if d <= _pickup_radius + p.radius:
				_collect(pickup_type[i], pickup_value[i])
				_emit(EV_PICKUP, pickup_x[i], pickup_y[i], pickup_type[i])
				gone = true
			elif d < _magnet_radius:
				var pull := 70.0 * dt / maxf(d, 0.01)
				pickup_x[i] += dx * pull
				pickup_y[i] += dy * pull
		if gone:
			var last := pickup_count - 1
			pickup_x[i] = pickup_x[last]
			pickup_y[i] = pickup_y[last]
			pickup_type[i] = pickup_type[last]
			pickup_value[i] = pickup_value[last]
			pickup_count = last
		else:
			i += 1


func _collect(type: int, value: float) -> void:
	var p := player
	match type:
		EnemyType.DROP_CREDITS:
			pickup_credits += int(value)
		EnemyType.DROP_REPAIR:
			p.armor = minf(p.armor_max, p.armor + value)
		EnemyType.DROP_SHIELD:
			p.shield = minf(p.shield_max, p.shield + value)
		EnemyType.DROP_AMMO:
			if p.special != null:
				p.special.ammo = mini(p.special.ammo_max, p.special.ammo + int(value))


# ---------------------------------------------------------------- bullets

func _step_player_bullets(dt: float) -> void:
	var b := pbul
	var bx := b.x
	var by := b.y
	var bvx := b.vx
	var bvy := b.vy
	var blife := b.life
	var brad := b.radius
	var bdmg := b.damage
	var bdtype := b.dtype
	var bpierce := b.pierce
	var blast := b.last_hit
	var bextra := b.has_extra
	var cols := _col_count
	var items := _col_items
	var inv_col := 1.0 / COL_W
	var y_min := -HALF_H - 4.0
	var y_max := HALF_H + 4.0
	var x_max := HALF_W + 8.0
	var walled := walls_on
	var wall_l := wall_left
	var wall_r := wall_right
	var i := 0
	var n := b.count
	while i < n:
		var nx := bx[i] + bvx[i] * dt
		var ny := by[i] + bvy[i] * dt
		bx[i] = nx
		by[i] = ny
		var l := blife[i] - dt
		blife[i] = l
		var dead := l <= 0.0 or ny < y_min or ny > y_max or nx < -x_max or nx > x_max
		if walled and not dead:
			var row := clampi(int((ny + WALL_Y0) / WALL_ROW_H), 0, WALL_ROWS - 1)
			dead = nx < wall_l[row] or nx > wall_r[row]
		if not dead and bextra[i] != 0:
			dead = _step_extra(i, dt)
		if not dead:
			var c := int((nx - COL_X0) * inv_col)
			if c >= 0 and c < NCOL:
				var cn := cols[c]
				if cn > 0:
					var base := c * MAX_PER_COL
					var r := brad[i]
					for j in cn:
						var slot := items[base + j]
						if slot == blast[i]:
							continue
						var e := enemies[slot]
						if not e.alive:
							continue
						if _touches(e, nx, ny, r):
							if e.parts_alive > 0 and _heading_for_part(e, nx, ny, bvx[i], bvy[i], r):
								continue
							if bextra[i] != 2 and blast[i] == -1:
								shots_hit += 1
							_emit(EV_HIT, nx, ny, bdtype[i])
							if bextra[i] != 0 and (b.splash[i] > 0.0 or b.burst[i] >= 0):
								_detonate(i, slot)
								dead = true
								break
							_damage_enemy(e, bdmg[i], bdtype[i])
							if bpierce[i] > 0:
								bpierce[i] -= 1
								blast[i] = slot
							else:
								dead = true
								break
		if dead:
			b.remove(i)
			n -= 1
		else:
			i += 1
	if not _pending_bursts.is_empty():
		_spawn_pending_bursts()


func _step_enemy_bullets(dt: float) -> void:
	var b := ebul
	var bx := b.x
	var by := b.y
	var bvx := b.vx
	var bvy := b.vy
	var blife := b.life
	var brad := b.radius
	var p := player
	var px := p.x
	var py := p.y
	var pr := p.radius
	var can_hit := p.alive
	var y_max := HALF_H + 4.0
	var x_max := HALF_W + 8.0
	var walled := walls_on
	var wall_l := wall_left
	var wall_r := wall_right
	var i := 0
	var n := b.count
	while i < n:
		var nx := bx[i] + bvx[i] * dt
		var ny := by[i] + bvy[i] * dt
		bx[i] = nx
		by[i] = ny
		var l := blife[i] - dt
		blife[i] = l
		var dead := l <= 0.0 or ny < -y_max or ny > y_max or nx < -x_max or nx > x_max
		if walled and not dead:
			var row := clampi(int((ny + WALL_Y0) / WALL_ROW_H), 0, WALL_ROWS - 1)
			dead = nx < wall_l[row] or nx > wall_r[row]
		if not dead and can_hit:
			var ddx := nx - px
			var ddy := ny - py
			var rr := brad[i] + pr
			if b.has_extra[i] == 2:
				# Homing shot: turn towards the ship, then hit like any bullet.
				var cur := atan2(bvy[i], bvx[i])
				var diff := wrapf(atan2(py - ny, px - nx) - cur, -PI, PI)
				var steer := clampf(diff, -b.turn[i] * dt, b.turn[i] * dt)
				var sp := sqrt(bvx[i] * bvx[i] + bvy[i] * bvy[i])
				bvx[i] = cos(cur + steer) * sp
				bvy[i] = sin(cur + steer) * sp
				if ddx * ddx + ddy * ddy <= rr * rr:
					damage_player(b.damage[i], b.dtype[i], b.pierce[i])
					can_hit = p.alive
					dead = true
			elif b.has_extra[i] != 0:
				# Lingering hazard (acid pool): hurts every POOL_TICK while the ship is inside, and stays.
				if b.turn[i] > 0.0:
					b.turn[i] -= dt
					if b.turn[i] <= 0.0:
						b.turn[i] = -1.0            # landed
				if b.turn[i] < 0.0:
					# On the ground: it goes where the ground goes.
					bvx[i] = 0.0
					bvy[i] = scroll_speed * _ground_rate
					if ground_rise.is_valid():
						var rise := minf(float(ground_rise.call(nx, ny)), GROUND_DEPTH - 4.0)
						bvy[i] = scroll_speed * wall_rate * CAMERA_HEIGHT / (CAMERA_HEIGHT + GROUND_DEPTH - rise)
				b.fuse[i] -= dt
				if b.fuse[i] <= 0.0 and ddx * ddx + ddy * ddy <= rr * rr:
					b.fuse[i] = POOL_TICK
					damage_player(b.damage[i] * POOL_TICK, b.dtype[i], b.pierce[i])
					can_hit = p.alive
			elif ddx * ddx + ddy * ddy <= rr * rr:
				# For enemy bullets the pierce field carries the slot of the enemy that fired.
				damage_player(b.damage[i], b.dtype[i], b.pierce[i])
				can_hit = p.alive
				dead = true
		if dead:
			b.remove(i)
			n -= 1
		else:
			i += 1
