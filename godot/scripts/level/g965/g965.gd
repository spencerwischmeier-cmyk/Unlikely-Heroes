extends RefCounted
## g965 (`--no-g965` = as before; PC only): two things the panic left all over the level were put together wrong.
##   sawhorse  the road barriers' four legs leaned the wrong way: feet together, open at the top, a V standing on its point. Each leg is
##             turned about its own upright middle line, so they meet under the board and stand apart on the floor. The low rail ran
##             down the middle, touching nothing; it now lies across the two front legs.
##   sandbags  the stack hung 3 cm off its own foot, and sack607's slumped bags had left the upper row hanging over the lower one.
##             The lower row goes down to the foot, and the upper bags sink into the dips between the bags under them.
## Called by layout/chaos.gd mesh_of() on the model's parts, before they are joined into one mesh. Same parts, places and colliders.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g965") and preload("res://scripts/device.gd").tier() == "pc"

const RAIL := 0.225          # m: how far the low rail moves out, to lie against the front legs
const FOOT := -0.032         # m: the lower row of sacks, down to the floor
const ROW := -0.115          # m: the upper row

static func dress(root: Node3D, name_: String) -> void:
	if not ON or not name_ in ["sawhorse", "sandbags"]: return
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var k := String(mi.name)
		if name_ == "sandbags": mi.position.y += FOOT if mi.position.y < 0.2 else ROW
		elif preload("res://scripts/level/g1151/g1151.gd").barrier(mi, k): continue      # g1151: g873 has set them right already
		elif k.begins_with("leg"): mi.basis = Basis(Vector3.UP, PI) * mi.basis
		elif k == "rail_lo": mi.position.z += RAIL
