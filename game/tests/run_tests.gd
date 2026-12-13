extends SceneTree
## Headless rule tests. Run with:
##   godot --headless --path game -s res://tests/run_tests.gd
## Uses the real data files, but overrides the numbers a test depends on.

var _failed := 0
var _passed := 0
var _root_dir := ""


func _init() -> void:
	_root_dir = DataStore.find_root()
	test_power_split()
	test_shield_recharge()
	test_bulwark_damage()
	test_mirror_bleed_and_reflect()
	test_enemy_resistance()
	test_starved_weapon_fires_slowly()
	test_death_restarts_with_full_ship()
	test_patterns()
	test_level_timeline()
	test_validator()
	test_beam_and_phaser()
	test_railgun()
	test_splash_weapon()
	test_pyre_abilities()
	test_scroll_resets()
	test_climb_out()
	test_specials()
	test_stage_start_values()
	test_difficulty()
	test_shop_rules()
	test_repair_and_restock()
	test_economy()
	test_save_round_trip()
	test_terrain_rules()
	test_boss_parts_and_phases()
	test_aura_and_carrier()
	test_pickups()
	test_hit_shapes_and_heat()
	test_bloom_abilities()
	test_low_power_flag()
	test_shots_reach_rear_turrets()
	test_passage_walls()
	test_palette_covers_enemy_shots()
	test_endless_rules()
	print("\n%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func check(name: String, got: float, want: float, eps: float = 0.01) -> void:
	if absf(got - want) <= eps:
		_passed += 1
		print("  ok    ", name)
	else:
		_failed += 1
		print("  FAIL  ", name, "  got ", got, " want ", want)


func _json(rel: String) -> Dictionary:
	return DataStore.read_json(_root_dir.path_join("data").path_join(rel))


func _item(file: String, id: String) -> Dictionary:
	for it: Dictionary in _json(file)["items"]:
		if it["id"] == id:
			return it.duplicate(true)
	return {}


func _make_sim(shield_id: String = "shield.bulwark.t1", level: Dictionary = {"name": "test", "waves": []},
		extra: Dictionary = {}) -> GameSim:
	var sim := GameSim.new()
	var cfg := {
		"power": _json("tech/power_model.json"),
		"ship": _json("tech/ship.json"),
		"reactor": _item("tech/reactors.json", "reactor.core.t1"),
		"shield": _item("tech/shields.json", shield_id),
		"armor": _item("tech/armor.json", "armor.standard.t1"),
		"weapon1": _item("tech/weapons.json", "weapon.laser.t1"),
		"weapon2": _item("tech/weapons.json", "weapon.chaingun.t1"),
		"enemies": _json("enemies/frontier.json")["items"],
		"movement": _json("enemies/patterns.json")["movement"],
		"attack": _json("enemies/patterns.json")["attack"],
		"level": level,
	}
	cfg.merge(extra, true)
	sim.setup(cfg)
	sim.player.invulnerable = 0.0
	return sim


func _steps(sim: GameSim, seconds: float) -> void:
	for i in roundi(seconds * 240.0):
		sim.step(1.0 / 240.0)


## A sentry parked at (x, y) that does not move or shoot, with plenty of health.
func _dummy(sim: GameSim, x: float, y: float, hp: float = 100000.0) -> Enemy:
	var e := sim.spawn_enemy(sim._enemy_types["enemy.frontier.drone"], x, sim._move_patterns["move.straight"])
	e.x = x
	e.y = y
	e.max_hp = hp
	e.hp = hp
	return e


func _freeze(sim: GameSim) -> void:
	# Stops every enemy moving and shooting by giving them a zero-speed straight pattern and no attacks.
	for e in sim.enemies:
		if e.alive:
			var t := EnemyType.new()
			t.id = e.type.id
			t.hp = e.type.hp
			t.resist = e.type.resist
			t.radius = e.type.radius
			t.hit = e.type.hit
			t.hit_count = e.type.hit_count
			t.extent = e.type.extent
			t.speed = 0.0
			t.move = MovePattern.new()
			e.type = t
			e.move = t.move


func _items() -> Dictionary:
	var ds := DataStore.new()
	ds.root_dir = _root_dir
	ds.reload()
	var out := ds.items.duplicate()
	ds.free()
	return out


func test_power_split() -> void:
	print("power split")
	var sim := _make_sim()
	check("starts at 50/50", sim.player.shield_share, 0.5)
	sim.shift_power(1)
	check("wheel up gives weapons 10%", sim.player.shield_share, 0.4)
	for i in 20:
		sim.shift_power(1)
	check("clamps at 0% shields", sim.player.shield_share, 0.0)
	for i in 30:
		sim.shift_power(-1)
	check("clamps at 100% shields", sim.player.shield_share, 1.0)


func test_shield_recharge() -> void:
	print("shield recharge")
	var sim := _make_sim()
	check("table value at 50/50", sim.shield_recharge_rate(), sim.player.shield_recharge)
	sim.player.shield_share = 1.0
	check("doubles at 100% shields", sim.shield_recharge_rate(), sim.player.shield_recharge * 2.0)
	sim.player.shield_share = 0.0
	check("stops at 0% shields", sim.shield_recharge_rate(), 0.0)


func test_bulwark_damage() -> void:
	print("bulwark shield")
	var sim := _make_sim()
	var p := sim.player
	sim.damage_player(50.0, 0)
	check("shield absorbs all", p.shield, p.shield_max - 50.0)
	check("armor untouched", p.armor, p.armor_max)
	sim.damage_player(p.shield + 30.0, 0)
	check("shield empty", p.shield, 0.0)
	check("overflow hits armor", p.armor, p.armor_max - 30.0)


func test_mirror_bleed_and_reflect() -> void:
	print("mirror shield")
	var sim := _make_sim("shield.mirror.t1")
	var p := sim.player
	var e := sim.spawn_enemy(sim._enemy_types["enemy.frontier.gunship"], 0.0)
	var hp := e.hp
	sim.damage_player(50.0, 0, e.slot)
	check("20% bleeds to armor", p.armor, p.armor_max - 10.0)
	check("80% hits shield", p.shield, p.shield_max - 40.0)
	check("25% of absorbed is reflected", e.hp, hp - 10.0)


func test_enemy_resistance() -> void:
	print("enemy resistance")
	var sim := _make_sim()
	var e := sim.spawn_enemy(sim._enemy_types["enemy.frontier.gunship"], 0.0)
	var hp := e.hp
	sim._damage_enemy(e, 10.0, 0)
	check("energy full damage", e.hp, hp - 10.0)
	sim._damage_enemy(e, 10.0, 1)
	check("kinetic reduced by 20%", e.hp, hp - 18.0)


func test_starved_weapon_fires_slowly() -> void:
	print("weapon energy")
	var full := _make_sim()
	full.in_fire_1 = true
	for i in 240:
		full.step(1.0 / 240.0)
	var starved := _make_sim()
	starved.player.pool = 0.0
	starved.player.shield_share = 1.0   # nothing refills the pool
	starved.in_fire_1 = true
	for i in 240:
		starved.step(1.0 / 240.0)
	check("laser at 50/50 fires about 9.2 shots/s", full.shots_fired, 9.0 * 1.025, 1.5)
	check("starved laser still fires, slowly", starved.shots_fired, 9.0 * 0.8 * 0.35, 1.5)


func test_death_restarts_with_full_ship() -> void:
	print("death and restart")
	var sim := _make_sim()
	sim.credits = 500
	sim.damage_player(10000.0, 0)
	check("ship destroyed", float(sim.state), float(GameSim.STATE_DEAD))
	for i in 240 * 3:
		sim.step(1.0 / 240.0)
	check("stage restarted", float(sim.state), float(GameSim.STATE_PLAYING))
	check("armor restored", sim.player.armor, sim.player.armor_max)
	check("shield restored", sim.player.shield, sim.player.shield_max)
	check("credits from failed attempt dropped", float(sim.credits), 0.0)


func test_patterns() -> void:
	print("movement and attack patterns")
	var sim := _make_sim()
	var dart := sim.spawn_enemy(sim._enemy_types["enemy.frontier.dart"], -30.0)
	sim.player.x = 20.0
	sim.player.tx = 20.0
	for i in 240 * 3:
		sim.step(1.0 / 240.0)
	check("dive commits toward the player", 1.0 if (not dart.alive or dart.x > -20.0) else 0.0, 1.0)
	var sim2 := _make_sim()
	sim2.invincible = true
	sim2.spawn_enemy(sim2._enemy_types["enemy.frontier.sentry"], 0.0)
	for i in 240 * 6:
		sim2.step(1.0 / 240.0)
	check("ring and spiral attacks fire bullets", 1.0 if sim2.ebul.count > 20 else 0.0, 1.0)
	var sim3 := _make_sim()
	var zig := sim3.spawn_enemy(sim3._enemy_types["enemy.frontier.drone"], 0.0, sim3._move_patterns["move.zigzag"])
	var max_x := 0.0
	for i in 240 * 2:
		sim3.step(1.0 / 240.0)
		max_x = maxf(max_x, absf(zig.x))
	check("wave movement override is used (zigzag width 14)", max_x, 14.0, 0.5)


func test_level_timeline() -> void:
	print("level timeline")
	var level := {"name": "t", "scroll_speed": 10, "scroll_changes": [{"t": 1.0, "speed": 20}],
		"waves": [{"t": 0.5, "enemy": "enemy.frontier.drone", "count": 3, "x": -10, "dx": 10, "dt": 0.25}]}
	var sim := _make_sim("shield.bulwark.t1", level)
	sim.invincible = true
	for i in 125:
		sim.step(1.0 / 240.0)
	check("first of the wave spawned at 0.5s", float(sim.enemy_count), 1.0)
	for i in 240:
		sim.step(1.0 / 240.0)
	check("whole wave spawned", float(sim.enemy_count), 3.0)
	for i in 240 * 2:
		sim.step(1.0 / 240.0)
	check("scroll speed change applied", sim.scroll_speed, 20.0, 0.5)
	for e in sim.enemies:
		if e.alive:
			sim._damage_enemy(e, 9999.0, 0)
	sim.step(1.0 / 240.0)
	check("stage clear when the last wave is gone", float(sim.state), float(GameSim.STATE_CLEAR))


func test_validator() -> void:
	print("data validator")
	var ds := DataStore.new()
	ds.root_dir = _root_dir
	ds.reload()
	var v := DataValidator.new()
	v.run(ds)
	for e in v.errors:
		print("      ", e)
	check("shipped data has no errors", float(v.errors.size()), 0.0)
	check("finds the level sets", 1.0 if ds.sets.size() >= 2 else 0.0, 1.0)

	# Break things in memory and make sure each problem is reported.
	v._file = "test"
	v.errors.clear()
	v._check({"id": "x", "type": "sine", "amplitude": "wide"}, v._schema("patterns")["properties"]["movement"]["items"], "movement[x]")
	check("wrong type is reported", float(v.errors.size()), 1.0)
	v.errors.clear()
	v._check({"t": 1, "enemy": "enemy.does.not.exist"}, v._schema("level")["properties"]["waves"]["items"], "waves[0]")
	check("unknown enemy reference is reported", float(v.errors.size()), 1.0)
	v.errors.clear()
	v._check({"t": 1, "enemy": "enemy.frontier.drone", "bogus": 1}, v._schema("level")["properties"]["waves"]["items"], "waves[0]")
	check("unknown field is reported", float(v.errors.size()), 1.0)
	v.errors.clear()
	ds.items["tech.a"] = {"id": "tech.a", "requires": ["tech.b"]}
	ds.items["tech.b"] = {"id": "tech.b", "requires": ["tech.a"]}
	ds.item_source["tech.a"] = "tech/test.json"
	ds.item_source["tech.b"] = "tech/test.json"
	v._refs["tech"]["tech.a"] = true
	v._refs["tech"]["tech.b"] = true
	v._check_tech_tree()
	check("prerequisite cycle is reported", 1.0 if v.errors.size() >= 1 else 0.0, 1.0)
	ds.free()


func test_beam_and_phaser() -> void:
	print("beam and phaser")
	var sim := _make_sim("", {"name": "t", "waves": []}, {"weapon1": _item("tech/weapons.json", "weapon.laser.t4"), "weapon2": {}})
	sim.invincible = true
	sim.player.shield_share = 0.0
	var front := _dummy(sim, sim.player.x - 1.6, 0.0)
	var behind := _dummy(sim, sim.player.x - 1.6, -30.0)
	_freeze(sim)
	sim.in_fire_1 = true
	_steps(sim, 1.0)
	var dealt_front := front.max_hp - front.hp
	check("lance beam deals about its damage per second (x1.6 at full weapon power)", dealt_front, float(_item("tech/weapons.json", "weapon.laser.t4")["damage"]) * 1.6, 38.0)
	check("non-piercing beam stops at the first enemy", behind.max_hp - behind.hp, 0.0)
	var w := sim.player.weapons[0]
	check("beam length ends at the enemy", 1.0 if w.beam_len < 40.0 else 0.0, 1.0)

	var sim2 := _make_sim("", {"name": "t", "waves": []}, {"weapon1": _item("tech/weapons.json", "weapon.phaser.t1"), "weapon2": {}})
	sim2.invincible = true
	var a := _dummy(sim2, sim2.player.x - 1.6, 20.0)
	var b := _dummy(sim2, sim2.player.x - 1.6, 5.0)
	var c := _dummy(sim2, sim2.player.x - 1.6, -10.0)
	var d := _dummy(sim2, sim2.player.x - 1.6, -20.0)
	_freeze(sim2)
	sim2.in_fire_1 = true
	_steps(sim2, 2.0)
	var touched := 0
	for e: Enemy in [a, b, c]:
		if e.hp < e.max_hp:
			touched += 1
	check("phaser pierces through 2 enemies to hit a third", float(touched), 3.0)
	check("phaser stops after pierce + 1 enemies", d.max_hp - d.hp, 0.0)


func test_railgun() -> void:
	print("railgun")
	var sim := _make_sim("", {"name": "t", "waves": []}, {"weapon1": {}, "weapon2": _item("tech/weapons.json", "weapon.railgun.t1")})
	sim.invincible = true
	var targets: Array = []
	for k in 5:
		targets.append(_dummy(sim, sim.player.x + 1.6, 10.0 - k * 12.0))
	_freeze(sim)
	sim.in_fire_2 = true
	_steps(sim, 1.0)
	check("holding the button does not fire by itself", targets[0].max_hp - targets[0].hp, 0.0)
	sim.in_fire_2 = false
	_steps(sim, 0.05)
	var hit := 0
	for e: Enemy in targets:
		if e.hp < e.max_hp:
			hit += 1
	check("releasing a full charge hits pierce + 1 = 4 enemies in a line", float(hit), 4.0)
	check("full charge deals full damage", targets[0].max_hp - targets[0].hp, 110.0, 15.0)
	# Partial charge: 75% of the charge time gives 50% of the power.
	var before: float = targets[0].hp
	_steps(sim, 1.5)
	sim.in_fire_2 = true
	_steps(sim, 0.45 * 0.75)
	sim.in_fire_2 = false
	_steps(sim, 0.05)
	check("75% charge deals 50% damage", before - targets[0].hp, 55.0, 8.0)

func test_climb_out() -> void:
	print("climb out")
	var sim := _make_sim("", {"name": "t", "exit": "climb", "waves": [{"t": 0.1, "enemy": "enemy.frontier.drone", "count": 1, "x": 0}]})
	sim.invincible = true
	_steps(sim, 0.5)
	for e in sim.enemies:
		if e.alive:
			sim._damage_enemy(e, 100000.0, 0)
	_steps(sim, 0.5)
	check("no climb in the first moments after the stage is cleared", sim.climb, 0.0)
	var before := sim.scroll
	_steps(sim, 2.0)
	check("then the ship starts to climb", 1.0 if sim.climb > 0.3 and sim.climb < 1.0 else 0.0, 1.0)
	sim.in_fire_1 = true
	var shots := sim.shots_fired
	_steps(sim, 2.5)
	check("the climb completes", sim.climb, 1.0)
	check("the ground streams past faster during the climb", 1.0 if sim.scroll - before > sim.scroll_speed * 4.5 * 1.5 else 0.0, 1.0)
	check("weapons are safe during the climb", float(sim.shots_fired - shots), 0.0)
	sim.restart()
	check("restarting clears the climb", sim.climb, 0.0)


func test_scroll_resets() -> void:
	print("scroll resets")
	var sim := _make_sim()
	_steps(sim, 2.0)
	check("the ground moves while a stage runs", 1.0 if sim.scroll > 1.0 else 0.0, 1.0)
	sim.restart()
	check("restarting a stage puts the ground back at its start", sim.scroll, 0.0)
	sim.scroll = 500.0
	sim.setup(sim._loadout)
	check("starting a stage puts the ground at its start", sim.scroll, 0.0)


func test_pyre_abilities() -> void:
	print("pyre abilities")
	var sim := _make_sim("", {"name": "t", "waves": []}, {"weapon1": {}, "weapon2": _item("tech/weapons.json", "weapon.railgun.t1")})
	sim.invincible = true
	var target := _dummy(sim, sim.player.x, -10.0)
	_freeze(sim)
	target.type.resist = PackedFloat32Array([0.6, 0.6, 0.6])
	sim.in_fire_2 = true
	_steps(sim, 1.0)
	sim.in_fire_2 = false
	_steps(sim, 0.05)
	check("a rail ignores 75% of heavy armor (110 x (1 - 0.6 x 0.25))", target.max_hp - target.hp, 93.5, 13.0)

	# A homing shot fired past the ship turns round and hits it; a plain one flies on.
	for homing: bool in [false, true]:
		var s2 := _make_sim("")
		s2.player.invulnerable = 0.0
		var bi := s2.ebul.spawn(s2.player.x - 25.0, s2.player.y - 5.0, 0.0, 30.0, 1.2, 10.0, 0, 0, 6.0, -1)
		if homing:
			s2.ebul.has_extra[bi] = 2
			s2.ebul.turn[bi] = 3.0
		_steps(s2, 3.0)
		check("homing shot hits the ship" if homing else "plain shot misses the ship", s2.player.armor_max - s2.player.armor, 10.0 if homing else 0.0, 4.0 if homing else 0.01)

	# Every Pyre stage loads and its enemies exist.
	var ids: Dictionary = {}
	for e: Dictionary in _json("enemies/pyre.json")["items"]:
		ids[e["id"]] = true
	var missing := 0
	for n in 5:
		for w: Dictionary in _json("levels/pyre/level_0%d.json" % (n + 1))["waves"]:
			if not ids.has(w["enemy"]):
				missing += 1
	check("every Pyre wave names a Pyre enemy", float(missing), 0.0)


func test_splash_weapon() -> void:
	print("splash")
	var sim := _make_sim("", {"name": "t", "waves": []}, {"weapon1": _item("tech/weapons.json", "weapon.autocannon.t1"), "weapon2": {}})
	sim.invincible = true
	var x := sim.player.x - 1.6
	var a := _dummy(sim, x, 0.0)
	var b := _dummy(sim, x + 5.5, 0.0)
	var far := _dummy(sim, x + 20.0, 0.0)
	_freeze(sim)
	sim.in_fire_1 = true
	_steps(sim, 0.5)
	check("shell damages the enemy it hits", 1.0 if a.hp < a.max_hp else 0.0, 1.0)
	check("splash damages a neighbour", 1.0 if b.hp < b.max_hp else 0.0, 1.0)
	check("splash does not reach far enemies", far.max_hp - far.hp, 0.0)


func _special_sim(id: String) -> GameSim:
	var sim := _make_sim("", {"name": "t", "waves": []}, {"weapon1": {}, "weapon2": {}, "special": _item("tech/specials.json", id)})
	sim.invincible = true
	return sim


func test_specials() -> void:
	print("special weapons")
	var sim := _special_sim("special.seeker.t1")
	var left := _dummy(sim, -30.0, -20.0, 30.0)
	var right := _dummy(sim, 30.0, -20.0, 30.0)
	_freeze(sim)
	var ammo := sim.player.special.ammo
	sim.fire_special()
	check("firing uses one ammo", float(sim.player.special.ammo), float(ammo - 1))
	_steps(sim, 2.0)
	check("seekers home in on targets left and right", float(int(not left.alive) + int(not right.alive)), 2.0)

	var sim2 := _special_sim("special.shockwave.t1")
	var e := _dummy(sim2, 0.0, -30.0)
	_freeze(sim2)
	for k in 50:
		sim2.ebul.spawn(0.0, 0.0, 0.0, 10.0, 1.0, 10.0, 0, 0, 5.0, -1)
	sim2.fire_special()
	check("shockwave clears enemy bullets", float(sim2.ebul.count), 0.0)
	check("shockwave damages enemies", e.max_hp - e.hp, 120.0, 0.5)

	var sim3 := _special_sim("special.cluster.t1")
	var targets: Array = []
	for k in 5:
		targets.append(_dummy(sim3, -14.0 + k * 7.0, -10.0))
	_freeze(sim3)
	sim3.fire_special()
	_steps(sim3, 1.6)
	var hit := 0
	for t: Enemy in targets:
		if t.hp < t.max_hp:
			hit += 1
	# Only the middle target is in the bomb's path; the others can only be reached by bomblets.
	check("cluster bomb bursts and its bomblets reach other enemies", 1.0 if hit >= 3 else 0.0, 1.0)

	var sim4 := _special_sim("special.mines.t1")
	sim4.fire_special()
	check("mine layer drops two mines", float(sim4.pbul.count), 2.0)
	var m := _dummy(sim4, sim4.player.x, sim4.player.y + 14.0)
	_freeze(sim4)
	_steps(sim4, 1.0)
	check("a mine goes off when an enemy comes close", 1.0 if m.hp < m.max_hp else 0.0, 1.0)

	var sim5 := _special_sim("special.torpedo.t1")
	sim5.player.special.ammo = 0
	sim5.fire_special()
	check("no ammo, no torpedo", float(sim5.pbul.count), 0.0)


func test_stage_start_values() -> void:
	print("stage start values")
	var sim := _make_sim("shield.bulwark.t1", {"name": "t", "waves": []},
			{"special": _item("tech/specials.json", "special.torpedo.t1"), "start_armor": 40.0, "start_ammo": 2})
	check("stage starts with damaged armor", sim.player.armor, 40.0)
	check("stage starts with the ammo carried in", float(sim.player.special.ammo), 2.0)
	sim.fire_special()
	sim.damage_player(10000.0, 0)
	_steps(sim, 3.0)
	check("restart gives back the stage-start armor", sim.player.armor, 40.0)
	check("restart gives back the stage-start ammo", float(sim.player.special.ammo), 2.0)


func test_difficulty() -> void:
	print("difficulty")
	var hard := {"enemy_hp": 1.35, "enemy_damage": 1.3, "bullet_speed": 1.15, "fire_rate": 1.2}
	var sim := _make_sim("", {"name": "t", "waves": []}, {"difficulty": hard})
	var e := sim.spawn_enemy(sim._enemy_types["enemy.frontier.drone"], 0.0)
	check("hard: enemy health x1.35", e.max_hp, 30.0 * 1.35)
	sim._enemy_fire(e, sim._attack_patterns["atk.aimed.single"], 0)
	check("hard: bullet damage x1.3", sim.ebul.damage[0], 13.0)
	var spd := Vector2(sim.ebul.vx[0], sim.ebul.vy[0]).length()
	check("hard: bullet speed x1.15", spd, 52.0 * 1.15, 0.05)


func test_shop_rules() -> void:
	print("shop rules")
	var items := _items()
	var econ := _json("economy.json")
	var run := RunState.create("campaign", ["frontier"], "normal", econ, {})
	check("starting credits", float(run.credits), 3000.0)
	check("starting weapon is equipped", 1.0 if run.equipped["weapon1"] == "weapon.laser.t1" else 0.0, 1.0)
	check("tier 2 needs tier 1 of its branch", 1.0 if ShopRules.state(run, items, "weapon.railgun.t2") == ShopRules.LOCKED else 0.0, 1.0)
	check("buy a shield", 1.0 if ShopRules.buy(run, items, "shield.flicker.t1") else 0.0, 1.0)
	check("credits deducted", float(run.credits), 2400.0)
	check("bought shield fills the empty slot", 1.0 if run.equipped["shield"] == "shield.flicker.t1" else 0.0, 1.0)
	check("same-visit sale refunds in full", float(ShopRules.sell_value(run, items, econ, "shield.flicker.t1")), 600.0)
	run.shop_visit += 1
	check("later sale refunds 75%", float(ShopRules.sell_value(run, items, econ, "shield.flicker.t1")), 450.0)
	ShopRules.buy(run, items, "weapon.chaingun.t1")
	check("second weapon goes to the empty RMB slot", 1.0 if run.equipped["weapon2"] == "weapon.chaingun.t1" else 0.0, 1.0)
	ShopRules.equip(run, items, "weapon.chaingun.t1", "weapon1")
	check("one owned weapon can be fitted to both slots",
			1.0 if run.equipped["weapon1"] == "weapon.chaingun.t1" and run.equipped["weapon2"] == "weapon.chaingun.t1" else 0.0, 1.0)
	ShopRules.equip(run, items, "weapon.laser.t1", "weapon2")
	run.credits = 100000
	ShopRules.buy(run, items, "reactor.core.t2")
	ShopRules.buy(run, items, "reactor.steady.t3")
	check("upgrade in the same branch replaces the equipped tier", 1.0 if run.equipped["reactor"] == "reactor.steady.t3" else 0.0, 1.0)
	# Both branches of the reactor (and of the armor) can be owned; one of them is fitted.
	check("the other branch can be bought as well", 1.0 if ShopRules.buy(run, items, "reactor.surge.t3") else 0.0, 1.0)
	check("buying it does not change what is fitted", 1.0 if run.equipped["reactor"] == "reactor.steady.t3" else 0.0, 1.0)
	check("and it can be fitted instead", 1.0 if ShopRules.equip(run, items, "reactor.surge.t3") and run.equipped["reactor"] == "reactor.surge.t3" else 0.0, 1.0)
	ShopRules.equip(run, items, "reactor.steady.t3")
	ShopRules.buy(run, items, "armor.heavy.t2")
	check("heavy and reactive armor can both be owned", 1.0 if ShopRules.buy(run, items, "armor.reactive.t2") else 0.0, 1.0)
	# The rule itself is still there for mods: an item may name others it cannot be owned with.
	var either := {"a": {"category": "armor", "cost": 0, "excludes": ["b"]}, "b": {"category": "armor", "cost": 0}}
	var chooser := RunState.new()
	ShopRules.buy(chooser, either, "a")
	check("an item that excludes another still locks it out", 1.0 if ShopRules.state(chooser, either, "b") == ShopRules.EXCLUDED else 0.0, 1.0)
	check("cannot sell a prerequisite of something owned", 0.0 if ShopRules.can_sell(run, items, "reactor.core.t2")[0] else 1.0, 1.0)
	check("cannot sell the equipped reactor", 0.0 if ShopRules.can_sell(run, items, "reactor.steady.t3")[0] else 1.0, 1.0)
	check("cannot unequip the armor", 0.0 if ShopRules.unequip(run, "armor") else 1.0, 1.0)
	check("can unequip a weapon", 1.0 if ShopRules.unequip(run, "weapon2") else 0.0, 1.0)
	ShopRules.buy(run, items, "special.seeker.t1")
	check("buying a special fills its ammo", float(run.ammo["special.seeker.t1"]), 6.0)


func test_repair_and_restock() -> void:
	print("repair and restock")
	var items := _items()
	var econ := _json("economy.json")
	var run := RunState.create("campaign", ["frontier"], "normal", econ, {})
	run.hull_damage = 40.0
	check("repair cost is 3 per point", float(ShopRules.repair_cost(run, items, econ)), 120.0)
	run.credits = 60
	ShopRules.repair(run, items, econ)
	check("partial repair with the credits available", run.hull_damage, 20.0)
	check("credits spent on repair", float(run.credits), 0.0)
	run.credits = 1000
	ShopRules.buy(run, items, "special.torpedo.t1")
	run.ammo["special.torpedo.t1"] = 1
	check("restock cost", float(ShopRules.restock_cost(run, items, "special.torpedo.t1")), 240.0)
	ShopRules.restock(run, items, "special.torpedo.t1")
	check("restocked to capacity", float(run.ammo["special.torpedo.t1"]), 4.0)


func test_economy() -> void:
	print("stage credits")
	var econ := _json("economy.json")
	var stats := {"kills": 45, "spawned": 50, "kill_credits": 900, "shots_fired": 200, "shots_hit": 120,
		"hull_damage": 0.0, "armor_start": 100.0, "boss_spawned": true, "boss_killed": true,
		"boss_kill_time": 20.0, "boss_par_time": 40.0}
	var r := Economy.stage_results(stats, econ, {"name": "Normal", "credit_mult": 1.0})
	# 900 kills + 500 (90%) + accuracy 0.6 -> 500 * 0.5 = 250 + 500 no damage + 1500 boss + 20 s * 25 = 500
	check("normal total", float(r["total"]), 900.0 + 500.0 + 250.0 + 500.0 + 1500.0 + 500.0)
	var r2 := Economy.stage_results(stats, econ, {"name": "Hard", "credit_mult": 1.3})
	check("hard multiplies the total", float(r2["total"]), roundf(4150.0 * 1.3))
	stats["hull_damage"] = 50.0
	var r3 := Economy.stage_results(stats, econ, {"name": "Normal", "credit_mult": 1.0})
	check("half the hull lost gives half the hull bonus", float(r3["total"]), 4150.0 - 500.0 + 200.0)


func test_save_round_trip() -> void:
	print("save and load")
	SaveSystem.base_dir = "user://test_saves"
	var items := _items()
	var econ := _json("economy.json")
	var run := RunState.create("single", ["frontier"], "hard", econ, {"starting_credits_mult": 0.85})
	run.slot = 2
	ShopRules.buy(run, items, "special.mines.t1")
	run.hull_damage = 12.5
	run.level_index = 3
	run.stats["kills"] = 77
	check("save writes a file", 1.0 if SaveSystem.save(run) else 0.0, 1.0)
	var back := SaveSystem.load_slot(2)
	check("load returns a run", 0.0 if back == null else 1.0, 1.0)
	if back != null:
		check("credits survive", float(back.credits), float(run.credits))
		check("equipment survives", 1.0 if back.equipped == run.equipped else 0.0, 1.0)
		check("ammo survives", float(back.ammo.get("special.mines.t1", -1)), 10.0)
		check("hull damage survives", back.hull_damage, 12.5)
		check("progress survives", float(back.level_index), 3.0)
		check("stats survive", float(back.stats["kills"]), 77.0)
		check("a reload starts a new shop visit", float(back.shop_visit), float(run.shop_visit + 1))
	run.finished = true
	run.furthest = 9
	SaveSystem.save(run)
	var done := SaveSystem.load_slot(2)
	check("a finished run is still saved and loadable", 1.0 if done != null and done.finished else 0.0, 1.0)
	check("and remembers how far it got", float(done.furthest if done != null else -1), 9.0)
	check("a version 1 save without `furthest` loads with a marker to work it out", float(RunState.from_dict({"version": 1, "set_ids": ["frontier"]}).furthest), -1.0)
	check("unknown future version is refused", 1.0 if RunState.from_dict({"version": 999, "set_ids": []}) == null else 0.0, 1.0)
	SaveSystem.delete_slot(2)
	check("slot deleted", 1.0 if SaveSystem.load_slot(2) == null else 0.0, 1.0)
	SaveSystem.base_dir = SaveSystem.DIR


func test_terrain_rules() -> void:
	print("terrain")
	check("no building on the highway that runs along the flight path", 1.0 if TerrainBackground.on_highway(1.5, 100.0) else 0.0, 1.0)
	check("no building on a crossing highway", 1.0 if TerrainBackground.on_highway(60.0, 256.0) else 0.0, 1.0)
	check("buildings allowed away from highways", 0.0 if TerrainBackground.on_highway(60.0, 100.0) else 1.0, 1.0)
	check("no building on the roundabout where highways cross", 1.0 if TerrainBackground.on_highway(196.0, 262.0) else 0.0, 1.0)


func test_boss_parts_and_phases() -> void:
	print("boss parts and phases")
	var sim := _make_sim()
	sim.invincible = true
	var boss := sim.spawn_enemy(sim._enemy_types["enemy.frontier.bastion"], 0.0)
	check("the Bastion arrives with four turrets", float(boss.parts_alive), 4.0)
	check("turrets are enemies of their own", float(sim.enemy_count), 5.0)
	var hp := boss.hp
	sim._damage_enemy(boss, 100.0, 0)
	# energy resist 0.1, protected x0.25 while turrets live
	check("core is armored while turrets live", hp - boss.hp, 100.0 * 0.9 * 0.25, 0.1)
	for e in sim.enemies:
		if e.alive and e.parent_slot == boss.slot:
			sim._damage_enemy(e, 99999.0, 0)
	check("all turrets destroyed", float(boss.parts_alive), 0.0)
	hp = boss.hp
	sim._damage_enemy(boss, 100.0, 0)
	check("core takes full damage once exposed", hp - boss.hp, 90.0, 0.1)
	check("starts in phase 0", float(boss.phase_index), 0.0)
	boss.hp = boss.max_hp * 0.51
	sim._damage_enemy(boss, boss.max_hp * 0.05, 0)
	check("dropping below half health enters the second phase", float(boss.phase_index), 1.0)
	check("the second phase has its own attacks", 1.0 if boss.attacks[0].id == "atk.spiral.dense" else 0.0, 1.0)
	var boss2 := sim.spawn_enemy(sim._enemy_types["enemy.frontier.bastion"], 20.0)
	var before := sim.enemy_count
	sim._damage_enemy(boss2, 9999999.0, 0)
	_steps(sim, 0.05)
	check("parts go when the boss goes", float(before - sim.enemy_count), 5.0)


func test_aura_and_carrier() -> void:
	print("shield aura and carrier")
	var sim := _make_sim()
	sim.invincible = true
	var tender := sim.spawn_enemy(sim._enemy_types["enemy.frontier.tender"], 0.0)
	var aura_type := tender.type
	var near := _dummy(sim, 5.0, -20.0)
	var far := _dummy(sim, 40.0, 30.0)
	_freeze(sim)
	# _freeze swaps in a plain type; give the tender its projector back and park it.
	tender.type.aura_radius = aura_type.aura_radius
	tender.type.aura_mult = aura_type.aura_mult
	tender.y = -20.0
	_steps(sim, 0.02)
	sim._damage_enemy(near, 100.0, 0)
	sim._damage_enemy(far, 100.0, 0)
	check("enemy inside the aura takes 35% damage", near.max_hp - near.hp, 35.0, 0.5)
	check("enemy outside the aura takes full damage", far.max_hp - far.hp, 100.0, 0.5)

	var sim2 := _make_sim()
	sim2.invincible = true
	var carrier := sim2.spawn_enemy(sim2._enemy_types["enemy.frontier.carrier"], 0.0)
	carrier.y = -30.0
	var count := sim2.enemy_count
	sim2._enemy_fire(carrier, sim2._attack_patterns["atk.spawn.darts"], 0)
	check("carrier launches two darts", float(sim2.enemy_count - count), 2.0)


func test_pickups() -> void:
	print("pickups")
	var sim := _make_sim("shield.bulwark.t1", {"name": "t", "waves": []}, {"special": _item("tech/specials.json", "special.torpedo.t1"), "start_ammo": 1})
	var p := sim.player
	p.armor = 50.0
	p.shield = 10.0
	sim._spawn_pickup(p.x, p.y, EnemyType.DROP_CREDITS, 40.0)
	sim._spawn_pickup(p.x, p.y, EnemyType.DROP_REPAIR, 20.0)
	sim._spawn_pickup(p.x, p.y, EnemyType.DROP_SHIELD, 30.0)
	sim._spawn_pickup(p.x, p.y, EnemyType.DROP_AMMO, 1.0)
	_steps(sim, 0.1)
	check("pickups are collected on touch", float(sim.pickup_count), 0.0)
	check("credit pickup is counted", float(sim.pickup_credits), 40.0)
	check("repair pickup restores armor", p.armor, 70.0)
	check("shield pickup restores shield", 1.0 if p.shield >= 40.0 else 0.0, 1.0)
	check("ammo pickup adds a use", float(p.special.ammo), 2.0)
	sim._spawn_pickup(p.x + 10.0, p.y, EnemyType.DROP_CREDITS, 5.0)
	_steps(sim, 0.6)
	check("a nearby pickup is pulled in", float(sim.pickup_credits), 45.0)
	var r := Economy.stage_results({"kills": 0, "spawned": 0, "kill_credits": 0, "pickup_credits": 45}, _json("economy.json"), {"credit_mult": 1.0})
	var found := 0.0
	for l: Array in r["lines"]:
		if l[0] == "Pickups collected":
			found = float(l[2])
	check("pickup credits appear on the results screen", found, 45.0)


func test_hit_shapes_and_heat() -> void:
	print("hit shapes and chain gun heat")
	var sim := _make_sim()
	sim.invincible = true
	var boss := sim.spawn_enemy(sim._enemy_types["enemy.frontier.halberd"], 0.0)
	boss.y = -20.0
	check("a shot at the wing tip pylon hits", 1.0 if sim._touches(boss, 24.0, -18.0, 1.0) else 0.0, 1.0)
	check("a shot at the hull hits", 1.0 if sim._touches(boss, 0.0, -20.0, 1.0) else 0.0, 1.0)
	check("a shot between wing and tail misses", 0.0 if sim._touches(boss, 24.0, -32.0, 1.0) else 1.0, 1.0)
	check("a shot far off to the side misses", 0.0 if sim._touches(boss, 36.0, -18.0, 1.0) else 1.0, 1.0)
	var hits := sim._line_hits(24.0, 30.0, 0.0, -1.0, 100.0, 0.4)
	var found := 0.0
	for h: Array in hits:
		if h[1] == boss.slot or sim.enemies[h[1]].parent_slot == boss.slot:
			found = 1.0
	check("a rail shot under the wing tip hits the boss or the battery mounted there", found, 1.0)
	for tier in [1, 2, 3, 4, 5]:
		var s2 := _make_sim("", {"name": "t", "waves": []}, {"weapon1": {}, "weapon2": _item("tech/weapons.json", "weapon.chaingun.t%d" % tier)})
		s2.in_fire_2 = true
		var overheated := 0.0
		for i in 240 * 12:
			s2.step(1.0 / 240.0)
			if s2.player.weapons[1].overheated:
				overheated = s2.time
				break
		check("chain gun tier %d overheats within 4 to 10 s of holding the trigger" % tier, overheated, 7.0, 3.0)


func _make_bloom_sim() -> GameSim:
	var both: Array = _json("enemies/frontier.json")["items"] + _json("enemies/bloom.json")["items"]
	var sim := _make_sim("shield.bulwark.t1", {"name": "t", "waves": []}, {"enemies": both})
	return sim


func test_bloom_abilities() -> void:
	print("bloom abilities")
	var sim := _make_bloom_sim()
	sim.invincible = true
	var wall := sim.spawn_enemy(sim._enemy_types["enemy.bloom.wall"], 0.0)
	wall.y = -30.0
	wall.type.speed = 0.0
	sim._damage_enemy(wall, 300.0, 1)
	var hurt := wall.hp
	_steps(sim, 0.5)
	check("no regeneration right after a hit", wall.hp, hurt, 0.5)
	_steps(sim, 2.0)
	check("regenerates once left alone (55 per second)", wall.hp - hurt, 55.0 * 1.5, 12.0)
	check("a wide enemy can be hit at its end", 1.0 if sim._touches(wall, 16.0, wall.y, 1.0) else 0.0, 1.0)
	wall.type.speed = 13.0

	var sim2 := _make_bloom_sim()
	sim2.invincible = true
	var pod := sim2.spawn_enemy(sim2._enemy_types["enemy.bloom.pod"], 0.0)
	pod.y = -20.0
	sim2._damage_enemy(pod, 9999.0, 1)
	sim2.step(1.0 / 240.0)
	check("a burst pod releases six skitters", float(sim2.enemy_count), 6.0)

	var sim3 := _make_bloom_sim()
	sim3.invincible = true
	var node := sim3.spawn_enemy(sim3._enemy_types["enemy.bloom.node"], 0.0)
	var flit := sim3.spawn_enemy(sim3._enemy_types["enemy.bloom.flit"], 6.0)
	node.y = -20.0
	flit.y = -20.0
	sim3.step(1.0 / 240.0)
	check("a creature near a Chorus Node attacks 1.8 times as fast", flit.rate_mult, 1.8)
	check("and takes 70% damage", flit.shield_mult, 0.7)

	var sim4 := _make_bloom_sim()
	var p := sim4.player
	var thrower := sim4.spawn_enemy(sim4._enemy_types["enemy.bloom.thrower"], p.x)
	thrower.y = p.y - 6.0
	sim4._enemy_fire(thrower, sim4._attack_patterns["atk.bloom.pool"], 0)
	check("an acid pool is one lingering bullet", float(sim4.ebul.count), 1.0)
	# It is lobbed at the ship and lands: from then on it only moves with the ground.
	var pool_sim := _make_bloom_sim()
	pool_sim.invincible = true
	var lobber := pool_sim.spawn_enemy(pool_sim._enemy_types["enemy.bloom.thrower"], 20.0)
	lobber.y = -40.0
	pool_sim.player.x = -10.0
	pool_sim.player.y = 20.0
	pool_sim._enemy_fire(lobber, pool_sim._attack_patterns["atk.bloom.pool"], 0)
	check("a lobbed pool starts out flying towards the ship", 1.0 if pool_sim.ebul.vx[0] < -1.0 else 0.0, 1.0)
	pool_sim.ebul.life[0] = 60.0
	for k in 624:                                    # 2.6 s: it lands after about 2.2
		pool_sim.step(1.0 / 240.0)
	check("once landed it no longer moves sideways", pool_sim.ebul.vx[0], 0.0)
	check("and is carried down the screen with the ground", pool_sim.ebul.vy[0], pool_sim.scroll_speed * pool_sim._ground_rate, 0.01)
	# On a hill the ground is nearer the camera and passes faster; the pool keeps up with it.
	pool_sim.ground_rise = func(_x: float, _y: float) -> float: return 0.0
	pool_sim.step(1.0 / 240.0)
	check("level ground under a view is the same speed", pool_sim.ebul.vy[0], pool_sim.scroll_speed * pool_sim._ground_rate, 0.01)
	pool_sim.ground_rise = func(_x: float, _y: float) -> float: return 20.0
	pool_sim.step(1.0 / 240.0)
	check("a pool on a hill 20 high is carried faster", pool_sim.ebul.vy[0], pool_sim.scroll_speed * pool_sim.wall_rate * 216.0 / 230.0, 0.01)
	sim4._free_enemy(thrower)
	sim4.ebul.vx[0] = 0.0
	sim4.ebul.vy[0] = 0.0
	sim4.ebul.x[0] = p.x
	sim4.ebul.y[0] = p.y
	var shield := p.shield
	_steps(sim4, 1.0)
	check("the pool stays after touching the ship", float(sim4.ebul.count), 1.0)
	check("standing in a pool costs about 30 shield a second", shield - p.shield, 30.0, 8.0)


func test_low_power_flag() -> void:
	print("low power flag")
	var sim := _make_sim()
	sim.player.pool = 0.0
	sim.player.shield_share = 1.0
	sim.in_fire_1 = true
	_steps(sim, 0.5)
	check("starved while the pool is empty", 1.0 if sim.player.weapons[0].starved else 0.0, 1.0)
	sim.in_fire_1 = false
	sim.player.shield_share = 0.0
	_steps(sim, 1.0)
	check("the flag clears once the pool can pay for a shot, without firing", 0.0 if sim.player.weapons[0].starved else 1.0, 1.0)


func test_shots_reach_rear_turrets() -> void:
	print("shots reach turrets behind the hull")
	var sim := _make_sim("", {"name": "t", "waves": []}, {"weapon1": _item("tech/weapons.json", "weapon.laser.t1"), "weapon2": {}})
	sim.invincible = true
	var boss := sim.spawn_enemy(sim._enemy_types["enemy.frontier.halberd"], 0.0)
	boss.y = -20.0
	boss.type = boss.type   # keep its shape; stop it moving and shooting
	boss.move = MovePattern.new()
	boss.attacks = []
	var rear: Enemy = null
	for e in sim.enemies:
		if e.alive and e.parent_slot == boss.slot:
			e.attacks = []
			if e.off_x == 13.0 and e.off_y == -8.0:
				rear = e
	# Remove the front emitter on the same line, so only the hull and wings are in the way.
	for e in sim.enemies:
		if e.alive and e.parent_slot == boss.slot and e.off_x == 14.0:
			sim._damage_enemy(e, 99999.0, 0)
	var speed := boss.type.speed
	boss.type.speed = 0.0
	# Fly under the rear right turret (x 13), which has the front wing between it and the ship.
	sim.player.x = 13.0 + 1.6
	sim.player.tx = sim.player.x
	sim.in_fire_1 = true
	_steps(sim, 1.5)
	check("bolts pass over the wing and hit the rear turret", 1.0 if rear != null and rear.hp < rear.max_hp else 0.0, 1.0)
	var hits := sim._line_hits(13.0, 30.0, 0.0, -1.0, 100.0, 0.5)
	var first_is_part := 0.0
	if not hits.is_empty() and sim.enemies[hits[0][1]].parent_slot == boss.slot:
		first_is_part = 1.0
	check("a beam on that line hits a turret, not the hull under it", first_is_part, 1.0)
	boss.type.speed = speed


func test_passage_walls() -> void:
	# A level with "walls" narrows the playfield; one without is as wide as ever.
	var plain := _make_sim()
	plain.player.x = 0.0
	plain.in_target = Vector2(40.0, 30.0)
	plain.in_absolute = true
	for i in 600:
		plain.step(1.0 / 120.0)
	check("no walls: the ship reaches the edge of the playfield", 1.0 if (plain.player.x > 40.0 and not plain.walls_on) else 0.0, 1.0)

	var level := {"name": "test", "scroll_speed": 12, "walls": [{"t": 0, "half_width": 20}], "waves": []}
	var sim := _make_sim("shield.bulwark.t1", level)
	check("walls are read from the level", 1.0 if (sim.walls_on and absf(sim.wall_half(100.0) - 20.0) < 0.001) else 0.0, 1.0)
	sim.in_target = Vector2(40.0, 30.0)
	sim.in_absolute = true
	for i in 600:
		sim.step(1.0 / 120.0)
	var row := sim._wall_row(sim.player.y)
	check("the ship is held inside the wall", 1.0 if (sim.player.x <= sim.wall_right[row] - 1.9 and sim.player.x < 24.0) else 0.0, 1.0)
	check("the wall does not hurt the ship", 1.0 if (sim.player.shield >= sim.player.shield_max - 0.01 and sim.player.alive) else 0.0, 1.0)
	# A shot that flies into a wall ends there.
	var before := sim.pbul.count
	sim.pbul.spawn(0.0, 0.0, 60.0, 0.0, 1.0, 0.0, 0, 0, 5.0, 0)
	check("a shot was added", 1.0 if (sim.pbul.count == before + 1) else 0.0, 1.0)
	for i in 120:
		sim.step(1.0 / 120.0)
	check("a shot ends at the wall", 1.0 if (sim.pbul.count <= before) else 0.0, 1.0)
	# Waves written for the full width are drawn together to fit.
	var narrow := {"name": "test", "scroll_speed": 12, "walls": [{"t": 0, "half_width": 20}],
			"waves": [{"t": 0.1, "enemy": "enemy.frontier.drone", "count": 1, "x": 40, "dx": 0, "dt": 0}]}
	var sim2 := _make_sim("shield.bulwark.t1", narrow)
	for i in 60:
		sim2.step(1.0 / 120.0)
	var inside := false
	for e in sim2.enemies:
		if e.alive:
			inside = absf(e.x) < 24.0
	check("an enemy from a wide wave arrives inside the walls", 1.0 if (inside) else 0.0, 1.0)
	# The walls stay fixed to the passage: their marks are distances, found from the scroll speed.
	var timed := {"name": "test", "scroll_speed": 10, "walls": [{"t": 0, "half_width": 48}, {"t": 10, "half_width": 20}], "waves": []}
	var sim3 := _make_sim("shield.bulwark.t1", timed)
	for i in 1200:
		sim3.step(1.0 / 120.0)
	check("after ten seconds the narrow mark is at the middle of the screen", 1.0 if (absf(sim3.wall_travel - sim3.wall_keys[1].x) < 1.0) else 0.0, 1.0)


func test_palette_covers_enemy_shots() -> void:
	# Every enemy shot must have a colour in the colour-blind palette, or it keeps a colour that
	# may look like the player's own.
	var manifest: Dictionary = DataStore.read_json(_root_dir.path_join("data").path_join("assets.json"))
	var swap: Dictionary = manifest["palettes"]["colorblind"]["sprites"]
	var missing := 0
	for id: String in manifest["sprites"]:
		if (id.begins_with("proj.enemy") or id.begins_with("proj.bloom") or id.begins_with("proj.pyre")) and not swap.has(id):
			missing += 1
			print("  no colour-blind colour for ", id)
	check("every enemy shot has a colour in the colour-blind palette", float(missing), 0.0)


func test_endless_rules() -> void:
	print("endless mode")
	# The ship is not given back when it is lost.
	var sim := _make_sim()
	sim.restart_on_death = false
	sim.damage_player(10000.0, 0)
	for i in 240 * 4:
		sim.step(1.0 / 240.0)
	check("endless: a lost ship stays lost", float(sim.state), float(GameSim.STATE_DEAD))
	# Each time round, enemies are tougher and hit harder.
	var level := {"name": "t", "loop": true, "loop_length": 2.0, "hp_scale_per_loop": 1.5, "damage_scale_per_loop": 1.2,
			"waves": [{"t": 0.5, "enemy": "enemy.frontier.drone", "count": 1, "x": 30, "dx": 0, "dt": 0}]}
	var loop_sim := _make_sim("shield.bulwark.t1", level)
	loop_sim.invincible = true
	var first_hp := -1.0
	var later_hp := -1.0
	for i in 240 * 5:
		loop_sim.step(1.0 / 240.0)
		for e in loop_sim.enemies:
			if e.alive and e.t < 0.02:
				if loop_sim.loop_index == 0:
					first_hp = e.max_hp
				elif loop_sim.loop_index == 2:
					later_hp = e.max_hp
	check("endless: round 3 has begun after five seconds of two-second rounds", float(loop_sim.loop_index), 2.0)
	check("endless: an enemy of round 3 has 1.5 x 1.5 the health", later_hp / first_hp, 2.25, 0.01)
	check("endless: and its hits are 1.2 x 1.2 as hard", loop_sim._dmg_scale, 1.44, 0.001)
	check("endless: the clock counts over all rounds", loop_sim.run_time(), 5.0, 0.05)
	# Each round is faster: the enemy side's clock is wound up, the player's is not.
	var fast_level := level.duplicate()
	fast_level["speed_scale_per_loop"] = 1.5
	var fast := _make_sim("shield.bulwark.t1", fast_level)
	fast.invincible = true
	var rounds_at_3s := -1
	var shot_speed := 0.0
	for i in 240 * 4:
		fast.step(1.0 / 240.0)
		if i == 240 * 3:
			rounds_at_3s = fast.loop_index
	check("endless: with rounds 1.5 times faster each time, round 3 starts after 2 + 1.33 seconds, not 4", 1.0 if rounds_at_3s == 1 and fast.loop_index == 2 else 0.0, 1.0)
	check("endless: the pace is then 1.5 x 1.5", fast.pace, 2.25, 0.001)
	check("endless: the run clock still counts real seconds", fast.run_time(), 4.0, 0.05)
	for i in 40:
		fast._step_spawner(100.0)
	check("endless: the pace stops growing at its limit", fast.pace, GameSim.PACE_MAX, 0.001)
	# The high score list: best first, ten kept, and a run that is not among them is not kept.
	SaveSystem.base_dir = "user://test_saves"
	DirAccess.remove_absolute(SaveSystem.profile_path())
	check("high scores: empty to begin with", float(SaveSystem.endless_scores().size()), 0.0)
	check("high scores: the first run is the best", float(SaveSystem.record_endless({"score": 500, "round": 1})), 1.0)
	check("high scores: a better run goes above it", float(SaveSystem.record_endless({"score": 900, "round": 2})), 1.0)
	check("high scores: a worse run goes below", float(SaveSystem.record_endless({"score": 100, "round": 1})), 3.0)
	for i in 9:
		SaveSystem.record_endless({"score": 1000 + i, "round": 3})
	var kept := SaveSystem.endless_scores()
	check("high scores: ten are kept", float(kept.size()), 10.0)
	check("high scores: the best is first", float(int((kept[0] as Dictionary)["score"])), 1008.0)
	check("high scores: the weakest kept is the 900 run, the 500 and 100 runs fell off", float(int((kept[9] as Dictionary)["score"])), 900.0)
	check("high scores: a run below all ten is not kept", float(SaveSystem.record_endless({"score": 50, "round": 1})), 0.0)
	check("high scores: the best run is still reported", float(int(SaveSystem.endless_best().get("score", 0))), 1008.0)
	# A profile from the first version, which kept one run only, is read as a list of one.
	var f := FileAccess.open(SaveSystem.profile_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "completed_sets": ["frontier"], "endless_best": {"score": 777, "round": 2}}))
	f.close()
	check("high scores: an old single best run is carried over", float(int(SaveSystem.endless_best().get("score", 0))), 777.0)
	SaveSystem.record_endless({"score": 800, "round": 2})
	check("high scores: and stays on the list beside a new run", float(SaveSystem.endless_scores().size()), 2.0)
	check("high scores: the rest of the profile is untouched", float((SaveSystem.load_profile()["completed_sets"] as Array).size()), 1.0)
	DirAccess.remove_absolute(SaveSystem.profile_path())
	SaveSystem.base_dir = SaveSystem.DIR
	# Closing the game: every kept model template is freed (left alone, the release build crashed on exit).
	PlaceholderModels.get_mesh("player")
	PlaceholderModels.release_all()
	TerrainBackground.release_all()
	check("closing: kept meshes and materials are let go", float(PlaceholderModels._cache.size() + PlaceholderModels._mats.size()), 0.0)
	# The shipped endless level: looping, with all three factions.
	var shipped := _json("levels/sandbox/level_01.json")
	var factions := {}
	for w: Dictionary in shipped["waves"]:
		factions[String(w["enemy"]).get_slice(".", 1)] = true
		if float(w["t"]) >= float(shipped["loop_length"]):
			factions["late"] = true
	check("endless level: loops, has three factions and no wave after the loop ends", 1.0 if bool(shipped.get("loop", false)) and factions.size() == 3 and not factions.has("late") else 0.0, 1.0)
