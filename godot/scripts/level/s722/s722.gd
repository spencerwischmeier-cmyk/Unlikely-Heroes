extends RefCounted
## s722 (2026-12-23, `--no-s722` turns it off): s663 doesn't help Vesk up (Spencer: level 1 must not get easier).
## s663 keeps him on his line when an invisible gap filler pushes him aside in a jump. It did more than undo what stuck497's new
## fillers added, and at the yard stack, (-33.2, 2.6, -113.1), he got up 7 of 20 times instead of 1-2:
##   real()     it also took away the push of the real corner behind the filler, which had always thrown him off. That push stays.
##   M          it also worked off snag320's fillers, which were there long before (the junk pile at (-8.6, 1.4, 131.4): 10
##              instead of 4). s663 now looks only at stuck497's.
## Fillers also close holes behind crates that he used to drop into after clearing the crate. That stays: he had made the climb.
const S := preload("res://scripts/level/snag320/snag320.gd")
const M := "stuck497"          # meta on stuck497's bodies
static var ON: bool = not OS.get_cmdline_user_args().has("--no-s722")

## s663: his level speed across the stick (along `side`) had he met only the real solids, which stand up to a gap's width behind
## the filler's face
static func real(p: CharacterBody3D, hv: Vector3, side: Vector3) -> float:
	var was := p.collision_mask
	p.collision_mask = was & ~S.SLOT_LAYER
	var c := KinematicCollision3D.new(); var v := hv
	if p.test_move(p.global_transform.translated(-p.get_position_delta()), hv.normalized() * 0.4, c):
		var n := Vector3(c.get_normal().x, 0, c.get_normal().z)
		if n.length() > 0.3: v = hv.slide(n.normalized())
	p.collision_mask = was
	return v.dot(side)
