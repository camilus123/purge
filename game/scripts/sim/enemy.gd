class_name Enemy
extends RefCounted
## One enemy slot. Slots are reused; `uid` changes every time a slot is respawned.

const MAX_ATTACKS := 4

var alive: bool = false
var slot: int = 0
var uid: int = 0
var type: EnemyType
var move: MovePattern        # the type's pattern, or a wave's override
var hp: float = 0.0
var max_hp: float = 0.0
var x: float = 0.0
var y: float = 0.0
var ox: float = 0.0   # position at the previous tick, for interpolation
var oy: float = 0.0
var vx: float = 0.0
var vy: float = 0.0
var radius: float = 1.0
var spawn_x: float = 0.0
var t: float = 0.0          # seconds alive
var phase: int = 0
var phase_t: float = 0.0
var path_i: int = 0
var hit_time: float = -10.0  # sim time of the last hit, drives the hit flash
var is_boss: bool = false
var spawn_time: float = 0.0  # level time it appeared
var attacks: Array[AttackPattern] = []   # current attacks: the type's, or those of the current boss phase
var phase_index: int = 0     # how many boss phases have been entered
var parent_slot: int = -1    # parts ride along with this enemy
var parent_uid: int = 0
var off_x: float = 0.0
var off_y: float = 0.0
var parts_alive: int = 0
var part_slots: PackedInt32Array   # slots of this enemy's parts (they may have died since)
var shield_mult: float = 1.0 # < 1 while inside a shield projector's aura
var rate_mult: float = 1.0   # > 1 while a nearby creature is driving it to attack faster
var dmg_acc: float = 0.0     # damage taken since the last damage number was shown
var dmg_timer: float = 0.0
# Per attack pattern state
var attack_cd: PackedFloat32Array
var attack_angle: PackedFloat32Array
var burst_left: PackedInt32Array


func _init() -> void:
	attack_cd.resize(MAX_ATTACKS)
	attack_angle.resize(MAX_ATTACKS)
	burst_left.resize(MAX_ATTACKS)
