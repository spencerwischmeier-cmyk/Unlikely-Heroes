extends Node
## i879 dev: bakes i879.gd's table (`--i879-bake`, needs a renderer: manager/i762/xv.sh bake --i879-bake). About a minute from nothing.
## Run it again when a model with several materials changes: it adds the meshes the table doesn't know and keeps the others (i918: so
## one table fits builds with and without a change; delete the file first to start afresh). `--i879-check` only counts them.
const I657 := preload("res://scripts/level/i657/i657.gd")
const I831 := preload("res://scripts/level/i831/i831.gd")
const I879 := preload("res://scripts/level/i879/i879.gd")
const F265 := preload("res://scripts/level/flake265/flake265.gd")

func _ready() -> void:
	if DisplayServer.get_name() != "headless": RenderingServer.viewport_set_disable_3d(get_viewport().get_viewport_rid(), true)
	_run.call_deferred()

func _run() -> void:
	while I657.inst == null or not I657.inst.ready_: if not await F265.frame(self): return
	for i in 300: if not await F265.frame(self): return
	var d: RefCounted = I657.inst.drawn; var seen := {}; var out := I879._table.duplicate(); var ints := 0; var had := out.size(); var missing := 0; var known := 0
	var t0 := Time.get_ticks_msec(); var bake := OS.get_cmdline_user_args().has("--i879-bake")
	for k in d.ids.size():
		var gi := instance_from_id(d.ids[k]) as GeometryInstance3D
		if gi == null: continue
		var m := (gi.mesh if gi is MeshInstance3D else gi.multimesh.mesh) as ArrayMesh
		if m == null or m.get_surface_count() < 2 or m.get_surface_count() > 32 or gi.material_override or seen.has(m.get_instance_id()): continue
		seen[m.get_instance_id()] = true
		var words := {}
		for s in m.get_surface_count(): words[I831.word(gi, m, s, d.boxes[k])] = true
		if words.size() < 2: continue
		var id := I879.print_of(m)
		if I879._table.has(id): known += 1
		else: missing += 1; print("[i879] not in the table: ", L_path(gi))
		if bake and not out.has(id): out[id] = _cells(m); ints += (out[id][1] as PackedInt32Array).size()
	print("[i879] the table knows %d meshes of %d" % [known, known + missing])
	if bake:
		var r := Resource.new(); r.set_meta(&"t", out)
		print("[i879] baked %d meshes, %d cells, on top of %d, %d ms, save %s" % [out.size() - had, ints, had, Time.get_ticks_msec() - t0, error_string(ResourceSaver.save(r, I879.SURFACES, ResourceSaver.FLAG_COMPRESS))])
	get_tree().quit()

func L_path(n: Node) -> String: return String(Game.main.get_path_to(n)).right(90)

func _cells(m: ArrayMesh) -> Array:
	var b := m.get_aabb(); var cs := clampf(b.get_longest_axis_size() / 24.0, 0.08, 0.35); cs = maxf(cs, b.get_longest_axis_size() / 31.5)
	var sub := cs / 3.0; var top := {}      # [side, cell, spot in it] -> [how far out, surface]
	for s in m.get_surface_count():
		if m.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
		var a := m.surface_get_arrays(s); var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix = a[Mesh.ARRAY_INDEX]
		var n: int = ix.size() if ix != null and ix.size() > 0 else vs.size()
		for i in range(0, n - 2, 3):
			var p0 := vs[ix[i] if n != vs.size() or ix != null and ix.size() > 0 else i] - b.position
			var p1 := vs[ix[i + 1] if ix != null and ix.size() > 0 else i + 1] - b.position
			var p2 := vs[ix[i + 2] if ix != null and ix.size() > 0 else i + 2] - b.position
			var nm := (p2 - p0).cross(p1 - p0)
			if nm.length_squared() < 1e-14: continue
			nm = nm.normalized()
			var st := clampi(ceili(maxf(p0.distance_to(p1), maxf(p1.distance_to(p2), p2.distance_to(p0))) / sub), 1, 96)
			for u in st:
				for v in st - u:
					var p := p0 + (p1 - p0) * ((u + 0.33) / st) + (p2 - p0) * ((v + 0.33) / st)
					var c := Vector3i((p / cs).floor()).clampi(0, 31); var f := Vector3i(((p / cs - Vector3(c)) * 3.0).floor()).clampi(0, 2)
					for ax in 3:
						if absf(nm[ax]) < 0.35: continue
						var side := ax * 2 + int(nm[ax] < 0.0); var out := p[ax] if nm[ax] > 0.0 else -p[ax]
						var k := (I879.key(side, c) << 4) | (f[(ax + 1) % 3] * 3 + f[(ax + 2) % 3])
						if not top.has(k) or top[k][0] < out - 0.0005: top[k] = [out, s]
	var votes := {}
	for k: int in top:
		var w: PackedInt32Array = votes.get_or_add(k >> 4, PackedInt32Array()); w.append(top[k][1]); votes[k >> 4] = w
	var list := PackedInt32Array()
	for k: int in votes:
		var w: PackedInt32Array = votes[k]; var best := w[0]
		for s in w: if w.count(s) > w.count(best): best = s
		list.append(k << 5 | best)
	list.sort()
	return [cs, list]
