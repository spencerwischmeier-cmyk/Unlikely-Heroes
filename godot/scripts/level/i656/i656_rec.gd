extends RefCounted
## i656 hooks (see i656.gd). Kept apart so the kits and the weapon code load nothing else.
const Device := preload("res://scripts/device.gd")
const I825 := preload("res://scripts/level/i825/i825.gd")
const I798 := preload("res://scripts/level/i798/i798.gd")
static var OFF: bool = OS.get_cmdline_user_args().has("--no-i656")
static var inst = null

static func on() -> bool: return not OFF and not Device.phone()

## a rope or cable from a to b (in the mesh's own space), hanging `sag` below its chord, drawn by `mi` alone. The meta also keeps it out of the static batcher
static func line(mi: MeshInstance3D, a: Vector3, b: Vector3, sag: float, kind: String) -> void:
	if on(): mi.set_meta(&"i656", [a, b, kind, sag])

## react495: one step of a shot's flight
static func flight(a: Vector3, b: Vector3, dir: Vector3, over := false) -> void:
	if inst != null and is_instance_valid(inst): inst.flight(a, b, dir, over)

## i798: what the thing hit here is made of ("" = none of i656's)
static func made_of(p: Vector3, n: Vector3) -> String:
	return inst.made_of(p, n) if inst != null and I798.on() and is_instance_valid(inst) else ""

## i798: combat.gd, an enemy's shot ended on the world here
static func enemy_shot(p: Vector3, dir: Vector3) -> void:
	if inst != null and I798.on() and is_instance_valid(inst): inst.enemy_shot(p, dir)

## i825: combat.gd, an enemy's shot `s` flew on for `dt`
static func enemy_flight(s: Dictionary, dt: float) -> void:
	if inst != null and I825.on() and is_instance_valid(inst): I825.fly(inst, s, dt)

## weapon_feel.impact(): a shot hit the world here
static func shot_at(p: Vector3, n: Vector3) -> void:
	if inst != null and is_instance_valid(inst): inst.shot(p, n)
