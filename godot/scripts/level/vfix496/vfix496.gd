extends "res://scripts/level/pop493/pop493.gd"
## vfix496: the hard pops pop222 and pop493 leave (PC tier, Forward+, like them). `--no-vfix496` turns it off,
## `--no-vfix496-pops` only this part.
##
## Same fade as pop493 (the engine's own FADE_SELF, no material change, shadows kept whole by a shadows-only twin; never
## a material distance fade on a shadow caster) for the areas that still popped on the pop222 route: the mast, terrace
## and docks dressing, the route scenes, the polish passes, the reactive props and the glowing batches. pop222 left those
## alone because their materials glow, are see-through, use a shader it does not know or belong to a script.
## Signs stay as they are (pop493 skips Label3D and Sign*), and so do people: no crowd or life-of-citizens root is listed,
## and skinned meshes are skipped.
const AREAS := ["Spread_mast", "Spread_west", "Spread_docks", "Spread_junk", "RoutesLook", "TerracePolish", "YardPolish", "YardLook",
	"SkyPolish", "React44", "React71", "StaticBatches"]

func _process(dt: float) -> void:
	_t += dt
	if _stack.is_empty():
		if _t < 5.0: return
		for nm in ["Pop222", "Pop493"]:      # after both: they keep the pieces they already fade
			var p: Node = L.get_node_or_null(nm)
			if p and p.is_processing() and _t < 260.0: return
		for c in L.get_children():
			if String(c.name) in AREAS or String(c.name).begins_with("RailBar") or (String(c.name).begins_with("@") and c.get_script() == null): _stack.append(c.get_instance_id())
		if _stack.is_empty(): set_process(false); return
	var budget := 400
	while budget > 0 and not _stack.is_empty():
		var n := instance_from_id(_stack.pop_back()) as Node
		if n == null or n is Label3D or String(n.name).begins_with("Sign") or n is Skeleton3D or n is CharacterBody3D: continue
		budget -= 1
		for c in n.get_children(): _stack.append(c.get_instance_id())
		if n is MeshInstance3D and (n as MeshInstance3D).skin != null: _skip("skinned"); continue
		if n is GeometryInstance3D: _fade(n as GeometryInstance3D)
	if _stack.is_empty():
		if OS.get_cmdline_user_args().has("--pop222-log"):
			print("[vfix496] engine fade on %d more pieces (%d shadow twins); skipped %s" % [n_fade, n_twin, n_skip])
		set_process(false)
