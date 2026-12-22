extends RefCounted
## flush521 (`--no-flush521`, PC only): the flicker zfight240 left behind. The work is done in zfight240.gd (_pieces, _ranks, _grow):
##   - pieces that lie on each other are grown in layers instead of all by the same 4 mm;
##   - boxes that carry their own collision (warehouse doorposts, crane footing lids) are no longer passed over. clean106 caught
##     those 3 s after a load, too late for the ones the batcher had already merged.
## Plus the story30 notice boards, whose posts stood level with the board (y_story30.gd). Phones keep everything as it was.
const STEP := 0.0015     # m more for each layer
const MAX := 8
static var ON: bool = not OS.get_cmdline_user_args().has("--no-flush521") and preload("res://scripts/device.gd").tier() == "pc"

## a box whose children are nothing but still collision
static func solid_box(g: GeometryInstance3D) -> bool:
	if not (g is MeshInstance3D) or not ((g as MeshInstance3D).mesh is BoxMesh): return false
	for c in g.get_children():
		if not (c is StaticBody3D) or c is AnimatableBody3D or c.get_script() != null: return false
		for d in c.get_children():
			if not (d is CollisionShape3D): return false
	return true

## grows only what is drawn: a box of its own, `by` m bigger on each side; the node and its collision stay
static func grow_box(g: MeshInstance3D, by: float, ab: AABB, face: Array) -> void:
	var m := g.mesh.duplicate() as BoxMesh; var b := g.global_transform.basis
	for i in 3:
		var ax := b[i].abs().max_axis_index()
		if ab.size[ax] < 0.02 and ax != int(face[0]): continue
		m.size[i] += 2.0 * by / maxf(b[i].length(), 1e-4)
	g.mesh = m
