extends Node
## walk166 (`--no-walk166` = off): beta pass 34's new fall spot (-90.5, -3.2, 58.7).
## It is not under the floor: it is the Wash Nook (terrace_layout.gd, the laundry pocket under the bazaar's south edge, deck y -3.2,
## spread west by (-30, 0, 0) so x -91..-81, z 55..60), a deliberate pocket with a "BOING HOME" bounce pad back up. Its west, east and
## south sides have rails with always-up guards; its NORTH side (z 55, 10 m wide) had neither a rail nor a guard, so a player walking
## about the pocket stepped off into the void (hammer: 14 of 16 restarts fell, most over the open north lip or by steering off a bounce).
## Fix: one always-up guard over that lip (rails31's zone layer, floor to 3 m up, the same top as the other three: the bounce pad's launch clears it, the
## traversal case terrace_nook_bounce is unchanged). Nothing is added to the picture. The lip sits under the bazaar slab's overhang.
## The bounce itself is left as it is: steering off it over the east rail is a fair miss (respawn on y < -25 is the existing handling).
## Dev: `--walk166-test` (walk166_test.gd).

const ZONE_LAYER := 1 << 10
static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-walk166")

## world rect of the nook's deck (original x -61..-51, z 55..60, then the west spread offset)
static func nook_rect() -> Rect2:
	var o: Vector3 = load("res://scripts/level/layout/spread.gd").offset("west")
	return Rect2(-61.0 + o.x, 55.0 + o.z, 10.0, 5.0)

func _ready() -> void:
	if not on(): return
	_apply.call_deferred()

func _apply() -> void:
	var L: Node = Game.level
	if L == null: return
	var r := nook_rect()
	var g := StaticBody3D.new(); g.name = "Walk166Guard"; g.collision_layer = ZONE_LAYER; g.collision_mask = 0
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(r.size.x, 3.0, 0.2); cs.shape = bx; g.add_child(cs)
	L.add_child(g)
	g.global_position = Vector3(r.position.x + r.size.x * 0.5, -1.7, r.position.y + 0.1)
	if a("--walk166-log"): print("[walk166] nook north guard at ", g.global_position)
