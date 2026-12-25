extends RefCounted
## g1117 (PC only): shapes made in code whose triangles were wound against their own normals. With a one-sided material the near side
## was left out and one looked at the inside of the far wall (or, for a flat piece, at nothing); with a two-sided one the engine turned
## the normals of what faces the camera, so the sun lit the side away from it. Shape, colours and normals stay as they were, only the
## order of each triangle's corners changes. `--no-g1117` leaves all of them as they were, `--no-g1117-<key>` one:
##   leaves   the Roof Gardens' bushes, hedges and tree crowns, and the clipped hedges on the terrace (gardens_look, find526)
##   falls    the waterfalls off the small islands below: their placing mirrors them (rock95/islets)
##   small    the far flowers' yellow middles (g1028) and the ribbon on the pepper sack (find526)
## Found and left alone: Container Row's puddles (look52_kit; not a fault on PC: wet502 draws proper ones
## there on the RenderingServer, which a count of the nodes' own meshes can't see), Vesk's eyebrows (hero_face, the turned ones look thicker and their open outer ends show), and the blossom on the market's trees
## (blossom592, which turns from pink to a dull violet in the shade).
## To look for more: manager/g1117/tools/scan.sh counts them in the running level.
static func on(key: String) -> bool:
	var a := OS.get_cmdline_user_args()
	return not a.has("--no-g1117") and not a.has("--no-g1117-" + key) and preload("res://scripts/device.gd").tier() == "pc"

## `m` with every triangle that disagrees with its normals turned round. `all`: turn every one (a mesh that gets placed mirrored)
static func turn(m: ArrayMesh, key: String, all := false) -> ArrayMesh:
	if m == null or not on(key): return m
	var out := ArrayMesh.new(); out.resource_name = m.resource_name
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var plain: bool = a[Mesh.ARRAY_INDEX] == null
		var ix: PackedInt32Array = PackedInt32Array(range(v.size())) if plain else a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var p := ix[i]; var q := ix[i + 1]; var r := ix[i + 2]
			if all or (v[q] - v[p]).cross(v[r] - v[p]).dot(n[p] + n[q] + n[r]) > 0.0: ix[i + 1] = r; ix[i + 2] = q
		if plain: _reorder(a, ix)      # no index list before, none now: the same vertex layout, so no new shader look
		else: a[Mesh.ARRAY_INDEX] = ix
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		if m.surface_get_material(s): out.surface_set_material(s, m.surface_get_material(s))
	return out

static func _reorder(a: Array, ix: PackedInt32Array) -> void:
	for k in a.size():
		if a[k] == null: continue
		var old = a[k]; var now = old.duplicate(); var w: int = old.size() / ix.size()
		for i in ix.size():
			if ix[i] != i: for j in w: now[i * w + j] = old[ix[i] * w + j]
		a[k] = now
