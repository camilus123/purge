class_name EnemyType
extends RefCounted
## An enemy definition from data, unpacked into typed fields once so the
## simulation loop does no dictionary lookups.

const DROP_CREDITS := 0
const DROP_REPAIR := 1
const DROP_SHIELD := 2
const DROP_AMMO := 3
const DROP_TYPES := {"credits": DROP_CREDITS, "repair": DROP_REPAIR, "shield": DROP_SHIELD, "ammo": DROP_AMMO}

var id: String
var name: String
var model: String
var hp: float
var resist: PackedFloat32Array   # per damage type index
var collision_damage: float
var speed: float
var radius: float
var credits: int
var move: MovePattern
var attacks: Array[AttackPattern] = []
var stays: bool = false          # never leaves the screen by itself (bosses)
var parts: Array = []            # [enemy id, x offset, y offset]: destructible parts that ride along
var protected_mult: float = 1.0  # damage multiplier while any part is still alive
var phases: Array = []           # [hp fraction, Array[AttackPattern], MovePattern or null], in order
var aura_radius: float = 0.0     # shield projector: enemies within this radius take reduced damage
var aura_mult: float = 1.0
var aura_rate: float = 1.0       # nearby enemies attack this many times faster (a creature that drives the swarm)
var regen: float = 0.0           # hit points regained per second
var regen_delay: float = 1.5     # seconds without damage before regeneration starts
var death_spawn: String = ""     # enemy id released when this one dies (pods)
var death_spawn_count: int = 0
var drops: Array = []            # [drop type, value, chance]
var hit: PackedFloat32Array      # hit circles as x offset, y offset, radius triples (one circle = the radius)
var hit_count: int = 1
var extent: float = 3.0          # farthest any hit circle reaches from the centre


## movement and attack are dictionaries of pattern id -> MovePattern / AttackPattern.
static func from_def(d: Dictionary, damage_types: Array, movement: Dictionary, attack: Dictionary) -> EnemyType:
	var t := EnemyType.new()
	t.id = d["id"]
	t.name = d.get("name", t.id)
	t.model = d.get("model", "")
	t.hp = d["hp"]
	t.collision_damage = d.get("collision_damage", 20.0)
	t.speed = d.get("speed", 30.0)
	t.radius = d.get("radius", 3.0)
	t.credits = int(d.get("credits", 0))
	t.stays = d.get("stays", false)
	t.resist.resize(damage_types.size())
	var res: Dictionary = d.get("resist", {})
	for i in damage_types.size():
		t.resist[i] = res.get(damage_types[i], 0.0)

	var move_id: String = d.get("movement", "")
	if movement.has(move_id):
		t.move = movement[move_id]
	else:
		push_warning("Enemy %s: unknown movement pattern '%s', flying straight" % [t.id, move_id])
		t.move = MovePattern.new()
	t.attacks = _attack_list(t.id, d.get("attacks", []), attack)

	for p: Dictionary in d.get("parts", []):
		t.parts.append([String(p["enemy"]), float(p.get("x", 0.0)), float(p.get("y", 0.0))])
	t.protected_mult = d.get("protected_mult", 1.0)
	for ph: Dictionary in d.get("phases", []):
		var mv: MovePattern = null
		if ph.has("movement") and movement.has(ph["movement"]):
			mv = movement[ph["movement"]]
		t.phases.append([float(ph.get("hp_below", 0.5)), _attack_list(t.id, ph.get("attacks", []), attack), mv])
	t.phases.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	# Large or oddly shaped enemies list several circles so wings and arms can be hit.
	var boxes: Array = d.get("hitboxes", [])
	if boxes.is_empty():
		boxes = [[0.0, 0.0, t.radius]]
	t.extent = 0.0
	for hb: Array in boxes:
		t.hit.append(float(hb[0]))
		t.hit.append(float(hb[1]))
		t.hit.append(float(hb[2]))
		t.extent = maxf(t.extent, maxf(absf(float(hb[0])), absf(float(hb[1]))) + float(hb[2]))
	t.hit_count = boxes.size()
	var aura: Dictionary = d.get("aura", {})
	t.aura_radius = aura.get("radius", 0.0)
	t.aura_mult = aura.get("damage_mult", 1.0)
	t.aura_rate = aura.get("attack_rate_mult", 1.0)
	t.regen = d.get("regen", 0.0)
	t.regen_delay = d.get("regen_delay", 1.5)
	var ds: Dictionary = d.get("death_spawn", {})
	t.death_spawn = ds.get("enemy", "")
	t.death_spawn_count = int(ds.get("count", 0))
	for dr: Dictionary in d.get("drops", []):
		t.drops.append([DROP_TYPES.get(String(dr.get("type", "credits")), DROP_CREDITS), float(dr.get("value", 10)), float(dr.get("chance", 1.0))])
	return t


static func _attack_list(owner: String, ids: Array, attack: Dictionary) -> Array[AttackPattern]:
	var out: Array[AttackPattern] = []
	for attack_id: String in ids:
		if attack.has(attack_id) and out.size() < Enemy.MAX_ATTACKS:
			out.append(attack[attack_id])
		else:
			push_warning("Enemy %s: attack pattern '%s' unknown or over the limit of %d" % [owner, attack_id, Enemy.MAX_ATTACKS])
	return out
