extends Node
## drop437 (H237, beta pass 60; `--no-drop437` = off): a repair cell or ammo canister that reach418's drop guard found out of
## reach but could not move ("no spot": no open floor at Vesk's level within 6 m of where it rests, e.g. up on the dish deck's
## wide top over the mast gallery) is set down on the nearest open floor Vesk fits on at his level, within 16 m of where it
## rests; failing that (and only with Vesk within 24 m of it), within 6 m of Vesk himself. Same drops, same values: only where a stranded one comes to rest.
## Runs after reach418 (physics priority 150) and before the drop logger judges (200).
const P461 := preload("res://scripts/level/pick461/pick461.gd")
const NEAR_VESK := 24.0   # m: the fallback by Vesk only for a drop this close to him (never carried across the level)
var moved := 0
var stuck := 0

func _ready() -> void:
	process_physics_priority = 160

func _physics_process(_dt: float) -> void:
	var cb = Game.combat
	if cb == null or Game.player == null or cb.pickups.is_empty(): return
	var R: Node = Game.level.get_node_or_null("Reach418") if Game.level else null
	if R == null: return
	var ss := (Game.player as Node3D).get_world_3d().direct_space_state
	for p in cb.pickups:
		if p.kind == "nut" or p.has("d437") or not p.has("r418"): continue
		var g := String(p.r418)
		if not g.begins_with("no spot"): continue
		var n: Node3D = p.node
		if not is_instance_valid(n): continue
		var at := n.global_position
		var vp: Vector3 = R._vesk_at(p)
		var vy: float = R._floor_y(ss, vp + Vector3(0, 1.0, 0), 4.0)
		var why := g.substr(9).trim_suffix(")")
		var y := vy if (vy > -1e8 and (why == "HIGH" or why == "EDGE")) else at.y
		var to = R._spot(ss, at, y, 16.0, P461.top(why))
		if to == null and vy > -1e8 and Vector2(vp.x - at.x, vp.z - at.z).length() < NEAR_VESK: to = R._spot(ss, vp, vy, 6.0)
		if to == null: p.d437 = "none"; stuck += 1; continue
		n.global_position = (to as Vector3) + Vector3(0, 0.12, 0); p.vel = Vector3.ZERO
		p.d437 = "moved %.1fm" % at.distance_to(to)
		moved += 1
