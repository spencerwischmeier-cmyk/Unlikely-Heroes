extends RefCounted
## perf40 (2026-12-05): phone performance pass after the foes21..ux39 feature batches. Measured with
## `--perf-sweep --perf-sweep-wait=45` (steady-state draws per heading, gl_compatibility, --quality=phone) and
## `--perf-probe` / `--perf-bisect` (script time), web/memtest.js (wasm heap). `--no-perf40` turns every
## part off (the game as it was) for before/after numbers. PC and desktop browsers look exactly as before:
## the trims below only run on the phone tier (Device.phone()); the plain no-waste fixes run everywhere.
##   - gadget locks (level/gadget_locks.gd, any level): the hasp and the padlock were ~20 little meshes, each its
##     own draw (the lock body moves when it opens, so the static batcher leaves it alone). Phones merge each
##     moving part into one mesh per material (the parts still move, the pulsing lamp keeps its own material).
##   - the Skyharbor vault window (areas/w_locks36.gd): the page and nib tray shown inside merge the same way,
##     and the warm vault lamp lights only the vault's own pieces (render layer VAULT_LAYER) instead of every
##     plaza mesh and merged batch within 7 m of it through the bank wall (on the compat renderer each lit
##     object is drawn once more per light).
##   - progress39's boss-callout layer stopped redrawing every frame once the calls are gone (everywhere).

const Device := preload("res://scripts/device.gd")

static var on: bool = not OS.get_cmdline_user_args().has("--no-perf40")
static var log_on: bool = OS.get_cmdline_user_args().has("--perf40-log")

## a render layer only light-limited pieces sit on (besides layer 1); nothing else in the game uses layers
const VAULT_LAYER := 1 << 19

## the phone-tier trims
static func phone() -> bool:
	return on and Device.phone()

## Merges the plain MeshInstance3D pieces under `root` into one MeshInstance3D (one surface per material and
## shadow setting) placed at `root`, and frees them. Does not go into the nodes in `stop` (parts that move on
## their own). Leaves pieces with a script, children, metadata, a skin, an overlay or transparency alone.
## Returns how many pieces went in.
static func merge_meshes(root: Node3D, stop: Array = []) -> int:
	var groups := {}       # key -> [material, cast_shadow, [[mesh, surface, xform], ...]]
	var pieces: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if stop.has(c): continue
			if c.get_child_count() > 0:
				if c is Node3D and not (c is MeshInstance3D) and c.get_script() == null: stack.append(c)
				continue
			if not _plain(c): continue
			var mi := c as MeshInstance3D
			var xf := Transform3D()
			var p: Node = mi
			while p != root:
				xf = (p as Node3D).transform * xf
				p = p.get_parent()
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				var k := "%d|%d" % [m.get_instance_id() if m else 0, mi.cast_shadow]
				if not groups.has(k): groups[k] = [m, mi.cast_shadow, []]
				(groups[k][2] as Array).append([mi.mesh, s, xf])
			pieces.append(mi)
	if pieces.size() < 2: return 0
	# one mesh per shadow setting (a MeshInstance3D has one cast_shadow), a surface per material
	var by_shadow := {}
	for k in groups:
		var g: Array = groups[k]
		var st := SurfaceTool.new()
		for e in g[2]: st.append_from(e[0], e[1], e[2])
		st.set_material(g[0])
		var am: ArrayMesh = by_shadow.get(g[1], null)
		if am == null: am = ArrayMesh.new(); by_shadow[g[1]] = am
		st.commit(am)
	for sh in by_shadow:
		var out := MeshInstance3D.new(); out.name = "Perf40Merged"
		out.mesh = by_shadow[sh]; out.cast_shadow = sh
		root.add_child(out)
	for mi in pieces:
		mi.get_parent().remove_child(mi); mi.free()
	if log_on: print("[perf40] %s: %d pieces -> %d surfaces" % [root.name, pieces.size(), groups.size()])
	return pieces.size()

static func _plain(c: Node) -> bool:
	if not (c is MeshInstance3D) or c.get_script() != null or not c.get_meta_list().is_empty(): return false
	var mi := c as MeshInstance3D
	if mi.mesh == null or mi.skin != null or mi.material_overlay != null or not mi.visible: return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0: return false
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		if m == null: return false
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return false
		# per-piece shader values (instance uniforms) would be lost in a merge
		if m is ShaderMaterial and ((m as ShaderMaterial).shader == null or (m as ShaderMaterial).shader.code.contains("instance uniform")): return false
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: return false
	return true

## the pieces under `root` also sit on VAULT_LAYER (still drawn by every camera), and `light` lights only them
static func light_only(light: Light3D, root: Node3D) -> void:
	for n in [root] + root.find_children("*", "VisualInstance3D", true, false):
		if n is VisualInstance3D and n != light: (n as VisualInstance3D).layers |= VAULT_LAYER
	light.light_cull_mask = VAULT_LAYER
