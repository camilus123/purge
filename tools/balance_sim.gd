extends SceneTree
## Plays the campaign with a simple automatic pilot and reports how each stage went, to compare
## stages and equipment with numbers from play and not only from arithmetic (tools\balance.ps1).
## Run through tools\balance_sim.ps1. Nothing is drawn, so a whole campaign takes a minute or two.
##
## The pilot aims under the nearest enemy, steps out of the way of shots it can see coming and
## picks up what drops. It is a steady yardstick, not a good player: read its numbers against each
## other (stage against stage, weapon against weapon), not as what a person would score.
## The ship cannot die here: its armor is refilled all the time and the damage is added up, so a
## stage that would have killed it shows as "hull lost" above 100%.
##
## Options (after --):
##   --plan=laser,autocannon,bulwark,heavy,steady,cluster   what to buy: weapon 1, weapon 2,
##         shield, armor, reactor and special branches ("none" leaves a slot empty)
##   --tier=N        no shopping: every stage is flown with tier N of the plan (N = 0: scaled
##                   with the stage, tier 1 on stages 1-3 up to tier 5 on stages 13-15)
##   --difficulty=normal   --stages=1,2,3 (default all)   --share=0.5 (reactor share to shields)
##   --quiet         one line per stage only

const DT := 1.0 / 240.0
const BOT_EVERY := 4
const SLOT_ORDER := ["shield", "weapon2", "weapon1", "reactor", "armor", "special"]

var ds: DataStore
var econ: Dictionary
var plan := {"weapon1": "laser", "weapon2": "autocannon", "shield": "bulwark", "armor": "heavy", "reactor": "steady", "special": "cluster"}
var fixed_tier := -1
var difficulty := "normal"
var only: Array = []
var share := 0.5


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--plan="):
			var parts := arg.substr(7).split(",")
			var keys := ["weapon1", "weapon2", "shield", "armor", "reactor", "special"]
			for i in mini(parts.size(), keys.size()):
				plan[keys[i]] = parts[i]
		elif arg.begins_with("--tier="):
			fixed_tier = int(arg.substr(7))
		elif arg.begins_with("--difficulty="):
			difficulty = arg.substr(13)
		elif arg.begins_with("--stages="):
			for s in arg.substr(9).split(","):
				only.append(int(s))
		elif arg.begins_with("--share="):
			share = float(arg.substr(8))
	ds = DataStore.new()
	ds.root_dir = DataStore.find_root()
	ds.reload()
	econ = ds.load_dict("economy.json")
	_campaign()
	ds.free()
	quit(0)


## The item of `branch` at `tier` for a slot, or "" (reactors and armor change branch name after
## their first tiers, so the lower tiers are found by walking down the "requires" chain).
func _item_for(slot: String, branch: String, tier: int) -> String:
	if branch == "none" or branch == "":
		return ""
	var category := "weapon" if slot.begins_with("weapon") else slot
	var top := ""
	var top_tier := 0
	for id: String in ds.items:
		var it: Dictionary = ds.items[id]
		if it.get("category", "") == category and it.get("branch", "") == branch and int(it.get("tier", 0)) > top_tier:
			top = id
			top_tier = int(it["tier"])
	if top == "":
		return ""
	var chain: Array = [top]
	while true:
		var req: Array = (ds.items[chain[0]] as Dictionary).get("requires", [])
		if req.is_empty():
			break
		chain.push_front(req[0])
	return chain[clampi(tier, 1, chain.size()) - 1]


func _chain(slot: String, branch: String) -> Array:
	var out: Array = []
	for t in range(1, 6):
		var id := _item_for(slot, branch, t)
		if id != "" and not id in out:
			out.append(id)
	return out


func _campaign() -> void:
	var diff := StageConfig.difficulty_def(ds, difficulty)
	var set_ids: Array = []
	for s: Dictionary in ds.sets:
		if not String(s.get("id", "")).begins_with("endless") and not s.get("hidden", false):
			set_ids.append(s["id"])
	var run := RunState.create("campaign", set_ids, difficulty, econ, diff)
	print("PLAN ", plan, "  tier ", fixed_tier, "  difficulty ", difficulty, "  shield share ", share)
	print("stage | loadout (w1 w2 sh ar re sp) | clear s | kills | dmg in | by ramming | hull lost %% | worst 10 s | boss s | earned | bank after shop")
	var n := 0
	for set_id: String in set_ids:
		var set_def := ds.find_set(set_id)
		var levels: Array = set_def.get("levels", [])
		for li in levels.size():
			n += 1
			var level := ds.load_level(set_def, li)
			if bool(level.get("loop", false)):
				continue
			if fixed_tier >= 0:
				_fit_tier(run, fixed_tier if fixed_tier > 0 else clampi((n + 2) / 3, 1, 5))
			else:
				_shop(run)
			if not only.is_empty() and not n in only:
				continue
			var r := _fly(run, level)
			var stats: Dictionary = r["stats"]
			stats["hull_damage"] = minf(float(stats["hull_damage"]), float(stats["armor_start"]))
			var res := Economy.stage_results(stats, econ, diff)
			run.credits += int(res["total"])
			run.hull_damage = minf(float(r["hull"]), ShopRules.armor_max(run, ds.items) - 1.0)
			if run.equipped["special"] != "":
				run.ammo[run.equipped["special"]] = int(r["ammo"])
			run.shop_visit += 1
			print("%2d %-22s | %s | %5.1f%s | %3d/%3d | %6.0f | %6.0f | %5.0f%% | %5.0f | %5s | %6d | %6d" % [
				n, String(level.get("name", "")).left(22), _tiers(run), r["time"], "" if r["clear"] else "!", stats["kills"], stats["spawned"],
				r["shield"] + r["hull"], r["rammed"], 100.0 * r["hull"] / maxf(float(stats["armor_start"]), 1.0), r["worst"],
				("%.0f" % stats["boss_kill_time"]) if stats["boss_killed"] else ("-" if not stats["boss_spawned"] else "no"),
				res["total"], run.credits])


func _tiers(run: RunState) -> String:
	var out := ""
	for s: String in ["weapon1", "weapon2", "shield", "armor", "reactor", "special"]:
		var id: String = run.equipped[s]
		out += str(int((ds.items[id] as Dictionary).get("tier", 0))) if id != "" else "-"
		out += " "
	return out.strip_edges()


func _fit_tier(run: RunState, tier: int) -> void:
	for s: String in plan:
		var id := _item_for(s, plan[s], mini(tier, 3) if s == "special" else tier)
		run.equipped[s] = id
		if id != "":
			run.owned[id] = 0
			if s == "special":
				run.ammo[id] = int((ds.items[id] as Dictionary).get("ammo", 0))
	run.hull_damage = 0.0


## Repairs, restocks, then keeps buying the lowest next tier it can afford, so the ship is
## levelled evenly; ties go to the shield, then the second weapon, and so on.
func _shop(run: RunState) -> void:
	ShopRules.repair(run, ds.items, econ)
	if run.equipped["special"] != "":
		ShopRules.restock(run, ds.items, run.equipped["special"])
	while true:
		var best := ""
		var best_tier := 99
		for s: String in SLOT_ORDER:
			for id: String in _chain(s, plan[s]):
				if run.owned.has(id):
					continue
				var it: Dictionary = ds.items[id]
				if int(it.get("tier", 0)) < best_tier and ShopRules.can_buy(run, ds.items, id)[0]:
					best = id
					best_tier = int(it["tier"])
				break
		if best == "":
			break
		ShopRules.buy(run, ds.items, best)
		var it2: Dictionary = ds.items[best]
		# Both weapon slots may want the same branch: fit the new one where the plan says.
		for s: String in plan:
			if _chain(s, plan[s]).has(best):
				ShopRules.equip(run, ds.items, best, s)
		if it2.get("category", "") == "special":
			run.ammo[best] = int(it2.get("ammo", 0))


func _fly(run: RunState, level: Dictionary) -> Dictionary:
	var sim := GameSim.new()
	sim.setup(StageConfig.build(run, ds, level))
	var p := sim.player
	p.shield_share = share
	var shield_took := 0.0
	var hull_took := 0.0
	var rammed := 0.0
	var window: Array = []      # damage in each whole second
	var this_second := 0.0
	var worst := 0.0
	var step_i := 0
	var special_cd := 0.0
	var limit := sim.level_length + 240.0
	var after_clear := 0.0
	while sim.level_time < limit:
		if step_i % BOT_EVERY == 0:
			_pilot(sim)
		special_cd -= DT
		if special_cd <= 0.0 and p.special != null and p.special.ammo > 0 and (sim.boss != null or sim.enemy_count >= 8):
			sim.fire_special()
			special_cd = 4.0
		var before := shield_took + hull_took
		sim.step(DT)
		step_i += 1
		var ev := sim.events
		for i in sim.event_count:
			var type := int(ev[i * 4])
			if type == GameSim.EV_SHIELD_HIT:
				shield_took += ev[i * 4 + 3]
				this_second += ev[i * 4 + 3]
			elif type == GameSim.EV_HULL_HIT:
				hull_took += ev[i * 4 + 3]
				this_second += ev[i * 4 + 3]
		sim.event_count = 0
		var got := shield_took + hull_took - before
		if got > 0.0:
			for e in sim.enemies:
				if e.alive and Vector2(e.x - p.x, e.y - p.y).length() < e.radius + 3.0:
					rammed += got
					break
		p.armor = p.armor_max
		if step_i % 240 == 0:
			window.append(this_second)
			this_second = 0.0
			if window.size() > 10:
				window.pop_front()
			var total := 0.0
			for v: float in window:
				total += v
			worst = maxf(worst, total)
		if sim.state == GameSim.STATE_CLEAR:
			after_clear += DT
			if after_clear > 2.0:
				break
	var stats := StageConfig.stage_stats(sim)
	stats["hull_damage"] = hull_took
	stats["armor_start"] = p.armor_start
	return {"stats": stats, "time": sim.level_time, "clear": sim.state == GameSim.STATE_CLEAR, "shield": shield_took, "hull": hull_took, "rammed": rammed,
			"worst": worst, "ammo": p.special.ammo if p.special != null else 0}


func _charged(w: WeaponState) -> bool:
	return w != null and w.charge_time > 0.0 and w.charge >= w.charge_time


## Picks where to fly: scores a ring of nearby spots by the shots and hulls that will pass
## through them in the next half second, and by how well each lines the guns up on a target.
func _pilot(sim: GameSim) -> void:
	var p := sim.player
	sim.in_absolute = true
	# A railgun charges while held and fires on release: let go once it is full.
	sim.in_fire_1 = not _charged(p.weapons[0])
	sim.in_fire_2 = not _charged(p.weapons[1])
	# Target: the enemy closest ahead; a boss's parts before the boss.
	var tx := 0.0
	var best_y := -INF
	var have := false
	for e in sim.enemies:
		if not e.alive or e.y > p.y - 2.0 or e.y < -GameSim.HALF_H:
			continue
		var score := e.y + (30.0 if e.parent_slot >= 0 else 0.0) - (40.0 if e.parts_alive > 0 else 0.0)
		if score > best_y:
			best_y = score
			tx = e.x
			have = true
	# Nearby shots only.
	var eb := sim.ebul
	var near: PackedInt32Array = []
	for i in eb.count:
		var dx := eb.x[i] - p.x
		var dy := eb.y[i] - p.y
		if dx * dx + dy * dy < 1600.0:
			near.append(i)
	var px := 0.0
	var py := 0.0
	var pick := false
	var pd := 900.0
	for i in sim.pickup_count:
		var d := (sim.pickup_x[i] - p.x) * (sim.pickup_x[i] - p.x) + (sim.pickup_y[i] - p.y) * (sim.pickup_y[i] - p.y)
		if d < pd:
			pd = d
			px = sim.pickup_x[i]
			py = sim.pickup_y[i]
			pick = true
	var best_cost := INF
	var bx := p.x
	var by := p.y
	for ring in 4:
		var rr: float = [0.0, 3.0, 7.0, 13.0][ring]
		for k in (1 if ring == 0 else 12):
			var a := TAU * k / 12.0
			var cx := clampf(p.x + cos(a) * rr, -GameSim.HALF_W + 2.0, GameSim.HALF_W - 2.0)
			var cy := clampf(p.y + sin(a) * rr, -5.0, GameSim.HALF_H - 3.0)
			var cost := rr * 0.004 + absf(cy - 38.0) * 0.012
			if have:
				cost += absf(cx - tx) * 0.03
			if pick:
				cost += sqrt((cx - px) * (cx - px) + (cy - py) * (cy - py)) * 0.02
			for i in near:
				var dx := eb.x[i] - cx
				var dy := eb.y[i] - cy
				var vx := eb.vx[i]
				var vy := eb.vy[i]
				var vv := vx * vx + vy * vy
				var t := 0.0
				if vv > 0.01:
					t = clampf(-(dx * vx + dy * vy) / vv, 0.0, 0.55)
				var ddx := dx + vx * t
				var ddy := dy + vy * t
				var reach := eb.radius[i] + p.radius + 0.6
				var d2 := ddx * ddx + ddy * ddy
				if d2 < reach * reach:
					cost += 60.0
				elif d2 < reach * reach * 9.0:
					cost += 6.0 * (1.0 - (sqrt(d2) - reach) / (reach * 2.0))
			for e in sim.enemies:
				if not e.alive:
					continue
				var ex := e.x + e.vx * 0.25 - cx
				var ey := e.y + e.vy * 0.25 - cy
				var er := e.radius + p.radius + 2.5
				if ex * ex + ey * ey < er * er:
					cost += 80.0
			if cost < best_cost:
				best_cost = cost
				bx = cx
				by = cy
	sim.in_target = Vector2(bx, by)
