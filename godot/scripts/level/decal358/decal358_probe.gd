extends Node
## `--decal358-probe[=out.tsv]` (headless; --no-title --no-bots --no-cutscenes --no-capture): lists every Decal node and
## flat see-through quad in level 1 with what it lies on. Run with and without --no-decal358 for the before/after table.
const A := preload("res://scripts/level/decal358/decal358_audit.gd")
var out := ""
var lines: PackedStringArray = []
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--decal358-probe="): out = a.substr(17)
	_run.call_deferred()
func _p(s: String) -> void:
	lines.append(s)
func _run() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 45000:
		if not await F.frame(self, true): return
	var L: Node3D = Game.level
	var sp := L.get_world_3d().direct_space_state
	var ds := L.find_children("*", "Decal", true, false)
	var tot := { decals = ds.size(), lost = 0, off_floor = 0, steep = 0, walls = 0, tall = 0, touch = 0, ymax = 0.0, avg_y = 0.0 }
	_p("kind\tname\ttex\tx\ty\tz\tw\th\td\tfade\tcull\tlost\toff_floor\tsteep\twalls\ttouch")
	for n in ds:
		var d := n as Decal
		var fl := A.decal_floor(sp, d)
		var hs: Array = fl.h; var nys: Array = fl.ny
		var half := d.size.y * 0.5
		var med := A.floor_level(hs, nys, 0.5 if d.size.y > 1.0 and d.normal_fade < 0.05 else 0.0)
		var vf: Array = []
		for i in hs.size():
			if not is_nan(hs[i]) and nys[i] > 0.9: vf.append(hs[i])
		var rec := 0; var onfloor := 0; var off := 0; var steep := 0
		for i in hs.size():
			if is_nan(hs[i]) or absf(hs[i]) > half: continue
			var fade := smoothstep(d.normal_fade, 1.0, nys[i])
			if fade < 0.1: continue
			rec += 1
			if nys[i] < 0.7: steep += 1
			if not is_nan(med) and absf(hs[i] - med) > 0.05: off += 1
			else: onfloor += 1
		var lost := 1 if (not vf.is_empty() and vf.size() >= 15 and onfloor < vf.size() * 0.5) else 0
		if is_nan(med): lost = 0
		# vertical faces inside the footprint that a normal fade of 0 would paint: 8 rays out from the box middle
		var walls := 0
		if d.normal_fade < 0.05:
			var xf := d.global_transform
			for k in 8:
				var dir := (xf.basis * Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0))).normalized()
				var h := A.ray(sp, xf.origin, xf.origin + dir * maxf(d.size.x, d.size.z) * 0.5)
				if not h.is_empty() and absf((h.normal as Vector3).y) < 0.3: walls += 1
		var t := A.decal_touch(sp, d, fl.floors)
		var tex := d.texture_albedo.resource_path.get_file() if d.texture_albedo and d.texture_albedo.resource_path != "" else (d.texture_albedo.get_class() if d.texture_albedo else "-")
		var gp := d.global_position
		_p("D\t%s\t%s\t%.1f\t%.2f\t%.1f\t%.1f\t%.2f\t%.1f\t%.2f\t%d\t%d\t%d\t%d\t%d\t%d" % [d.name, tex, gp.x, gp.y, gp.z, d.size.x, d.size.y, d.size.z, d.normal_fade, d.cull_mask, lost, off, steep, walls, t.props + t.chars])
		tot.lost += lost
		if lost == 1 and OS.get_cmdline_user_args().has('--decal358-dump'): print('LOST ', d.name, ' hs=', hs.map(func(v): return snappedf(v, 0.01)), ' ny=', nys.map(func(v): return snappedf(v, 0.01)))
		if off > 0: tot.off_floor += 1
		if steep > 0: tot.steep += 1
		if walls > 0: tot.walls += 1
		if d.size.y > 1.0: tot.tall += 1
		if t.props + t.chars > 0: tot.touch += 1
		tot.ymax = maxf(tot.ymax, d.size.y); tot.avg_y += d.size.y / maxi(1, ds.size())
	# character meshes a decal would paint (layer overlap with any decal's cull mask)
	var mask := 0
	for n in ds: mask |= (n as Decal).cull_mask
	var cm := 0; var ct := 0
	for m in L.get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var is_c := mi.skin != null
		var p: Node = mi.get_parent(); var k := 0
		while not is_c and p != null and k < 7:
			if p is Skeleton3D or p is CharacterBody3D or p.is_in_group("bots") or p.is_in_group("player"): is_c = true
			p = p.get_parent(); k += 1
		if not is_c: continue
		ct += 1
		if mi.layers & mask != 0: cm += 1
	tot.char_meshes = ct; tot.char_meshes_painted = cm
	var qs := A.quads(L)
	tot.quads = qs.size(); tot.q_hang = 0; tot.q_float = 0; tot.q_sink = 0; tot.q_cover = 0; tot.q_edge = 0
	_p("kind\tname\tparent\tx\ty\tz\tw\td\tgap_mm\tmiss\tfloat\tsink\tcover\tedge")
	for g in qs:
		var r := A.quad_audit(sp, g)
		var c: Vector3 = r.c
		_p("Q\t%s\t%s\t%.1f\t%.2f\t%.1f\t%.2f\t%.2f\t%.0f\t%d\t%d\t%d\t%d\t%d" % [g.name, g.get_parent().name, c.x, c.y, c.z, r.sz.x, r.sz.y, r.gap * 1000.0, r.miss, r.float, r.sink, r.cover, r.edge])
		if r.miss > 0: tot.q_hang += 1
		if r.float > 2: tot.q_float += 1
		if r.sink > 2: tot.q_sink += 1
		if r.cover > 1: tot.q_cover += 1
		if r.edge > 0: tot.q_edge += 1
	var dd = L.get_node_or_null("Decal358")
	_p("SUMMARY\t" + str(tot) + ("\tfix " + str(dd.stats) if dd != null and "stats" in dd else "\tfix off"))
	print("[decal358-probe] ", tot)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0)
