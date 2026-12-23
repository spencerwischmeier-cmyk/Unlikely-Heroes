extends RefCounted
## first506: freezes in the first 3 s after every load. `--no-first506` = the old way.
##   water351   asked the whole level for its water pieces six times (four searches each) while it waited for the late
##              builders, 85-185 ms in one frame each on the cloud box. Now one search a few ms a frame (spike504's), same list.
##   wind225    looked through every drawn piece for swaying shaders in one frame, twice, and rewrote the 14 it found in the
##              same one (83 ms). Now both are spread out.
##   cam495     compared every thin sheet with every group of props in one frame (2.6 s in, 116-141 ms): now shares hitch241's budget.
##   audio_director   its second look for sound players outside the mix (3 s in, 44-57 ms): spread out.
##   rest274    its three looks for the Chaos_* groups (18-26 ms): boot299's kept list.
##   sharp182   its first look for container skins (1 s in, 55-67 ms): found over a few frames, swapped in one, as its second.
##   birds377   its 18 gulls (3 s in, 10-15 ms, in the same frame as the two above): a few a frame.
## `--first506-check` does the old search too, in the frame the new one ends, and prints any difference.
const S504 := preload("res://scripts/level/spike504/spike504.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-first506")
static var CHECK := OS.get_cmdline_user_args().has("--first506-check")

## water351.collect(L) over several physics frames (null: `owner` left the tree)
static func water(owner: Node, L: Node3D) -> Variant:
	var W := preload("res://scripts/level/water351/water351.gd")
	if not ON: return W.collect(L)
	var got = await S504.search(owner, L, ["MeshInstance3D", "MultiMeshInstance3D"], true)
	if got == null: return null
	var t0 := Time.get_ticks_usec()
	var found := { disc = [], l64 = [], l68 = [], l52 = [] }
	for k in 2:
		for n in got[k]:
			if S504.due(t0):
				if not await preload("res://scripts/level/o870/o870.gd").frame(owner, true): return null
				t0 = Time.get_ticks_usec()
			if not is_instance_valid(n) or not n.is_inside_tree(): continue
			if k == 0:
				if (n as MeshInstance3D).mesh is CylinderMesh: found.disc.append(n)
				continue
			var nm := String(n.name)
			if nm.begins_with("L64_"): found.l64.append(n)
			elif nm.begins_with("L68_"): found.l68.append(n)
			elif nm.begins_with("L52_puddle"): found.l52.append(n)
	for k in found: found[k] = (found[k] as Array).filter(func(n): return is_instance_valid(n) and n.is_inside_tree())
	var out: Array = W.collect(L, found)
	if CHECK:
		var old: Array = W.collect(L)
		var key := func(s): return [s.src, s.kind, s.c, s.yaw, s.hx, s.hz, s.idx, s.mi]
		print("[first506] water spots %s: %d / %d" % ["same" if out.map(key) == old.map(key) else "DIFFER", out.size(), old.size()])
	return out

## the shader materials wind225 looks at (one per shader, in the order it meets them); null: `owner` left the tree
static func sway_mats(owner: Node, L: Node) -> Variant:
	var got = await S504.search(owner, L, ["GeometryInstance3D"])
	if got == null: return null
	var out: Array = []; var seen := {}
	var t0 := Time.get_ticks_usec()
	for g in got[0]:
		if S504.due(t0):
			if not await S504.O838.frame(owner): return null
			t0 = Time.get_ticks_usec()
		if is_instance_valid(g): _sway(g, out, seen)
	if CHECK:
		var old: Array = []; var os := {}
		for g in L.find_children("*", "GeometryInstance3D", true, false): _sway(g, old, os)
		var miss := old.filter(func(m): return not seen.has(m.shader.get_instance_id()))
		print("[first506] sway shaders %d / %d, not seen yet: %s" % [out.size(), old.size(), miss])
	return out

static func _sway(g: GeometryInstance3D, out: Array, seen: Dictionary) -> void:
	_add(g.material_override, out, seen)
	if g is MeshInstance3D and (g as MeshInstance3D).mesh:
		var mi := g as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			_add(mi.get_surface_override_material(s), out, seen); _add(mi.mesh.surface_get_material(s), out, seen)
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
		var mm := (g as MultiMeshInstance3D).multimesh
		for s in mm.mesh.get_surface_count(): _add(mm.mesh.surface_get_material(s), out, seen)

static func _add(m: Material, out: Array, seen: Dictionary) -> void:
	if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: return
	var id := (m as ShaderMaterial).shader.get_instance_id()
	if seen.has(id): return
	seen[id] = true; out.append(m)
