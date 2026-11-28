extends SceneTree
## Balance report: reads the game data and prints tables of numbers a designer can tune from.
## Nothing is simulated; everything is worked out from the data files, so it runs in a second.
## Run with tools\balance.ps1, or:
##   godot --headless --path game -s res://tools/balance.gd
## The report is printed and also written to build/balance.md.
##
## What the numbers mean:
##   Weapons   damage per second at 50%, and at 100% power to weapons, both with unlimited
##             energy; "sustained" is what the listed reactor can actually feed at 50%.
##   Stages    total enemy health and what a perfect run pays. "Seconds of fire" is the time a
##             reference weapon would need to destroy everything if every shot hit.

const TYPES := ["energy", "kinetic", "explosive"]

var ds: DataStore
var out: PackedStringArray = []


func _init() -> void:
	ds = DataStore.new()
	ds.root_dir = DataStore.find_root()
	ds.reload()
	_weapons()
	_specials()
	_stages()
	var text := "\n".join(out) + "\n"
	print(text)
	var dir := ds.root_dir.path_join("build")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("balance.md"), FileAccess.WRITE)
	if f:
		f.store_string(text)
		print("Written to ", dir.path_join("balance.md"))
	ds.free()
	quit(0)


func _line(s: String = "") -> void:
	out.append(s)


func _table(header: Array, rows: Array) -> void:
	var widths: Array = []
	for h: String in header:
		widths.append(h.length())
	for r: Array in rows:
		for i in r.size():
			widths[i] = maxi(widths[i], String(r[i]).length())
	var fmt := func(r: Array) -> String:
		var cells: PackedStringArray = []
		for i in r.size():
			cells.append(String(r[i]).rpad(widths[i]) if i == 0 else String(r[i]).lpad(widths[i]))
		return "| " + " | ".join(cells) + " |"
	_line(fmt.call(header))
	var rule: Array = []
	for w: int in widths:
		rule.append("-".repeat(w))
	_line(fmt.call(rule))
	for r: Array in rows:
		_line(fmt.call(r))
	_line()


func _sorted(category: String) -> Array:
	var list: Array = []
	for id: String in ds.items:
		var it: Dictionary = ds.items[id]
		if String(it.get("category", "")) == category:
			list.append(it)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.get("branch", "") != b.get("branch", ""):
			return String(a.get("branch", "")) < String(b.get("branch", ""))
		return int(a.get("tier", 0)) < int(b.get("tier", 0)))
	return list


func _scale(item: Dictionary, key: String, share: float) -> float:
	var ps: Dictionary = item.get("power_scaling", {})
	if ps.has(key):
		return lerpf(float(ps[key][0]), float(ps[key][1]), share)
	return 1.0


## [damage per second, energy per second] with unlimited energy at this weapon power share.
func _dps(w: Dictionary, share: float) -> Array:
	var dmg := float(w.get("damage", 0)) * _scale(w, "damage", share)
	var rate := float(w.get("fire_rate", 1)) * _scale(w, "fire_rate", share)
	var energy := float(w.get("energy_per_shot", 0))
	match String(w.get("behaviour", "projectile")):
		"beam":
			return [dmg, energy]
		"rail":
			return [dmg * rate, energy * rate]
	var n := int(w.get("projectiles", 1))
	var dps := dmg * rate * n
	# A weapon that overheats only fires part of the time.
	var heat_in := float(w.get("heat_per_shot", 0)) * rate
	var cool := float(w.get("heat_dissipation", 0))
	if float(w.get("heat_capacity", 0)) > 0.0 and heat_in > cool and cool > 0.0:
		dps *= cool / heat_in
	return [dps, energy * rate]


## The best reactor a player is likely to own at this weapon tier.
func _reactor_for(tier: int) -> Dictionary:
	var best: Dictionary = {}
	for r: Dictionary in _sorted("reactor"):
		if int(r.get("tier", 0)) <= tier and float(r.get("output", 0)) >= float(best.get("output", 0)):
			best = r
	return best


func _weapons() -> void:
	_line("# Balance report")
	_line()
	_line("## Weapons")
	_line()
	var rows: Array = []
	for w: Dictionary in _sorted("weapon"):
		var half := _dps(w, 0.5)
		var full := _dps(w, 1.0)
		var reactor := _reactor_for(int(w.get("tier", 1)))
		var feed := float(reactor.get("output", 100)) * 0.5
		var sustained: float = half[0] if half[1] <= feed or half[1] <= 0.0 else half[0] * feed / half[1]
		var cost := int(w.get("cost", 0))
		rows.append([w["id"], w.get("damage_type", ""), "%d" % roundi(half[0]), "%d" % roundi(full[0]), "%d" % roundi(half[1]),
				"%d" % roundi(sustained), "%d" % roundi(float(reactor.get("output", 0))), "%d" % cost,
				"%.1f" % (sustained * 1000.0 / cost) if cost > 0 else "-",
				"%d%%" % roundi(float(w.get("armor_pierce", 0)) * 100.0) if float(w.get("armor_pierce", 0)) > 0.0 else ""])
	_table(["weapon", "type", "dps 50%", "dps 100%", "energy/s", "sustained", "reactor MW", "cost", "dps per 1000 cr", "armor pierce"], rows)


func _specials() -> void:
	_line("## Special weapons")
	_line()
	var rows: Array = []
	for s: Dictionary in _sorted("special"):
		var p: Dictionary = s.get("projectile", {})
		var per_use := float(s.get("shockwave_damage", 0))
		if p.has("burst"):
			per_use = float(p["burst"].get("count", 0)) * float(p["burst"].get("damage", 0))
		elif not p.is_empty():
			per_use = float(p.get("damage", 0)) * int(s.get("volley", 1))
		rows.append([s["id"], "%d" % int(s.get("ammo", 0)), "%d" % roundi(per_use), "%d" % roundi(per_use * int(s.get("ammo", 0))),
				"%d" % int(s.get("cost", 0)), "%d" % int(s.get("restock_cost", 0))])
	_table(["special", "ammo", "damage per use", "damage per stage", "cost", "restock per use"], rows)


## Health and credits of one enemy including its parts and what it leaves behind when it dies.
## Returns {"hp": [vs energy, vs kinetic, vs explosive], "raw": float, "credits": float, "count": int}.
func _enemy_totals(id: String, depth: int = 0) -> Dictionary:
	var e: Dictionary = ds.items.get(id, {})
	var res: Dictionary = e.get("resist", {})
	var hp := float(e.get("hp", 0))
	var eff: Array = []
	for t: String in TYPES:
		eff.append(hp / maxf(1.0 - float(res.get(t, 0.0)), 0.05))
	var credits := float(e.get("credits", 0))
	for d: Dictionary in e.get("drops", []):
		if String(d.get("type", "")) == "credits":
			credits += float(d.get("value", 0)) * float(d.get("chance", 1.0))
	var count := 1
	if depth < 3:
		var children: Array = []
		for part: Dictionary in e.get("parts", []):
			children.append([String(part.get("enemy", "")), 1])
		var ds_def: Variant = e.get("death_spawn", {})
		if ds_def is Dictionary and (ds_def as Dictionary).has("enemy"):
			children.append([String(ds_def["enemy"]), int(ds_def.get("count", 1))])
		for c: Array in children:
			var sub := _enemy_totals(c[0], depth + 1)
			for i in 3:
				eff[i] += float(sub["hp"][i]) * int(c[1])
			hp += float(sub["raw"]) * int(c[1])
			credits += float(sub["credits"]) * int(c[1])
			count += int(sub["count"]) * int(c[1])
	return {"hp": eff, "raw": hp, "credits": credits, "count": count}


func _stages() -> void:
	var economy: Dictionary = ds.load_dict("economy.json")
	var results: Dictionary = economy.get("results", {})
	var top_kill_bonus := 0
	for tier: Array in results.get("kill_percent_bonus", []):
		top_kill_bonus = maxi(top_kill_bonus, int(tier[1]))
	# Reference weapons for "seconds of fire": the starting laser and the best laser.
	var ref_lo := float(_dps(ds.items.get("weapon.laser.t1", {}), 0.5)[0])
	var ref_hi := 0.0
	for w: Dictionary in _sorted("weapon"):
		ref_hi = maxf(ref_hi, float(_dps(w, 0.5)[0]))

	_line("## Stages (Normal difficulty, perfect run)")
	_line()
	_line("Health columns are effective health against each damage type (resistance counted in).")
	_line("Seconds of fire: every shot hitting, with the starting laser and with the highest-dps weapon.")
	_line()
	var rows: Array = []
	var running := float(economy.get("starting_credits", 0))
	var stage_no := 0
	for set_def: Dictionary in ds.sets:
		if set_def.get("hidden", false):
			continue
		var files: Array = set_def.get("levels", [])
		for i in files.size():
			stage_no += 1
			var level: Dictionary = ds.load_level(set_def, i)
			var eff := [0.0, 0.0, 0.0]
			var kill_credits := 0.0
			var enemies := 0
			var last_t := 0.0
			var boss := ""
			for wave: Dictionary in level.get("waves", []):
				var n := int(wave.get("count", 1))
				var tot := _enemy_totals(String(wave.get("enemy", "")))
				for k in 3:
					eff[k] += float(tot["hp"][k]) * n
				kill_credits += float(tot["credits"]) * n
				enemies += int(tot["count"]) * n
				last_t = maxf(last_t, float(wave.get("t", 0)) + float(wave.get("dt", 0)) * (n - 1))
				if wave.get("boss", false):
					boss = String(ds.items.get(String(wave.get("enemy", "")), {}).get("name", "boss"))
			var pay := kill_credits + top_kill_bonus + float(results.get("accuracy_bonus_max", 0)) * 0.5 \
					+ float(results.get("no_hull_damage_bonus", 0))
			if boss != "":
				pay += float(results.get("boss_kill_bonus", 0))
			running += pay
			rows.append(["%d  %s %d: %s" % [stage_no, set_def.get("name", ""), i + 1, level.get("name", "")], "%d" % enemies,
					"%d" % roundi(eff[0]), "%d" % roundi(eff[1]), "%d" % roundi(eff[2]),
					"%d / %d" % [roundi(eff[0] / maxf(ref_lo, 1.0)), roundi(eff[0] / maxf(ref_hi, 1.0))],
					"%d" % roundi(last_t), boss, "%d" % roundi(kill_credits), "%d" % roundi(pay), "%d" % roundi(running)])
	_table(["stage", "enemies", "hp vs energy", "hp vs kinetic", "hp vs explosive", "seconds of fire", "last wave at (s)", "boss",
			"kill credits", "perfect pay", "credits so far"], rows)

	_line("## What the credits buy")
	_line()
	var prices: Array = []
	for cat: String in ["weapon", "shield", "reactor", "armor", "special"]:
		var by_tier: Dictionary = {}
		for it: Dictionary in _sorted(cat):
			var tier := int(it.get("tier", 1))
			var c := int(it.get("cost", 0))
			var cur: Array = by_tier.get(tier, [c, c])
			by_tier[tier] = [mini(cur[0], c), maxi(cur[1], c)]
		var row: Array = [cat]
		for tier in range(1, 6):
			row.append("%d - %d" % [by_tier[tier][0], by_tier[tier][1]] if by_tier.has(tier) else "")
		prices.append(row)
	_table(["category", "tier 1", "tier 2", "tier 3", "tier 4", "tier 5"], prices)
	_line("Enemy bullets and their damage are not in this report yet: difficulty in play depends on")
	_line("patterns and movement, which numbers alone do not show. Use it for health, pay and prices.")
