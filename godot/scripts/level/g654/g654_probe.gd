extends Node
## `--g654-probe=<dir>` (xvfb + gl_compatibility, --no-title --no-bots --no-cutscenes --no-capture --quality=pc --draw309-pc): every
## flat puddle against what is DRAWN round it (water351's own probe only knows colliders): things standing in it or lying over it, and
## roofs over it. Writes <dir>/list.txt; `--g654-stills=a,b,..` also takes pictures of those puddles (numbers from the list; "all").
const W := preload("res://scripts/level/water351/water351.gd")
const X := preload("res://scripts/level/wet502/wet502.gd")
const G654 := preload("res://scripts/level/g654/g654.gd")
var dir := ""
var lines: PackedStringArray = []

func _ready() -> void: get_viewport().disable_3d = true; RenderingServer.render_loop_enabled = false; _run.call_deferred()

func _run() -> void:
	while W.inst == null or not W.inst.ready_done or X.inst == null or not X.inst.done: await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(25.0).timeout
	DirAccess.make_dir_recursive_absolute(dir)
	var sp: Array = W.spots.filter(func(s): return s.kind != "pool")
	sp.sort_custom(func(a, b): return a.c.x * 1000.0 + a.c.z < b.c.x * 1000.0 + b.c.z)
	# everything drawn, as [mesh, transform, box, name]
	var all: Array = []
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree(): continue
		if g is MeshInstance3D and (g as MeshInstance3D).mesh: _put(all, sp, g.mesh, g.global_transform, g)
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			var mm: MultiMesh = g.multimesh
			for i in (mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count): _put(all, sp, mm.mesh, g.global_transform * mm.get_instance_transform(i), g)
	_all = all
	for i in sp.size():
		var s: Dictionary = sp[i]
		var res := _check(i, s); var over: Dictionary = res[0]; var roofs: Dictionary = res[1]; var n: int = res[2]
		var t := "%d %s %s (%.1f, %.2f, %.1f) %.1fx%.1f" % [i, s.src, s.kind, s.c.x, s.c.y, s.c.z, s.hx * 2, s.hz * 2]
		for k in over: t += "\n     in it %d%%, %.0f mm up: %s" % [100.0 * over[k][0] / n, over[k][1] * 1000.0, k]
		for k in roofs: t += "\n     roof %d%%, %.1f m up: %s" % [100.0 * roofs[k][0] / n, roofs[k][1], k]
		lines.append(t)
	FileAccess.open(dir + "/list.txt", FileAccess.WRITE).store_string("\n".join(lines) + "\n")
	print("[g654-probe] list done")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g654-find="): _find(sp, float(a.substr(12)))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g654-stills="): await _stills(sp, a.substr(14))
	get_tree().quit()

var _all: Array = []
var _tm := {}

## what is drawn in and over the puddle: [{name: [samples, highest]}, {name: [samples, height]}, samples]
func _check(i: int, s: Dictionary) -> Array:
	var over := {}; var roofs := {}; var n := 0
	var r := maxf(s.hx, s.hz)
	var near: Array = _all[i].filter(func(e): var b: AABB = e[3]; return b.position.x < s.c.x + r and b.end.x > s.c.x - r and b.position.z < s.c.z + r and b.end.z > s.c.z - r)
	for u in range(-3, 4): for v in range(-3, 4):
		var q := Vector2(u, v) / 3.0
		if q.length() > 1.01: continue
		n += 1
		var p := W.at(s, q.x * 0.85, q.y * 0.85)
		var o := {}; var rf := {}
		for e in near:
			var id: int = (e[0] as Mesh).get_instance_id()
			if not _tm.has(id): _tm[id] = (e[0] as Mesh).generate_triangle_mesh()
			if _tm[id] == null: continue
			var inv: Transform3D = (e[1] as Transform3D).affine_inverse()
			var a := p + Vector3(0, 1.5, 0); var dn := Vector3(0, -1, 0)
			var h: Dictionary = (_tm[id] as TriangleMesh).intersect_ray(inv * a, (inv.basis * dn).normalized())
			if not h.is_empty():
				var y: float = ((e[1] as Transform3D) * (h.position as Vector3)).y - (s.c as Vector3).y
				if y > 0.003: o[e[2]] = maxf(y, float(o.get(e[2], 0.0)))
			h = (_tm[id] as TriangleMesh).intersect_ray(inv * a, (inv.basis * -dn).normalized())
			if not h.is_empty() and ((e[1] as Transform3D) * (h.position as Vector3)).y < a.y + 12.0: rf[e[2]] = ((e[1] as Transform3D) * (h.position as Vector3)).y - (s.c as Vector3).y
		for k in o:
			if not over.has(k): over[k] = [0, 0.0]
			over[k][0] += 1; over[k][1] = maxf(over[k][1], o[k])
		for k in rf:
			if not roofs.has(k): roofs[k] = [0, rf[k]]
			roofs[k][0] += 1
	return [over, roofs, n]

## things that stand in the water (not people, loose props, moving parts), and a roof over most of it
const LOOSE := ["React", "Chaos_", "SkyTurbine", "Life", "@Node3D@16745", "B513", "rotor", "Mach230", "SkyWorld", "SideJobs", "Rail507"]
var strict := false      # `--g654-strict=a,b`: only these puddles, nothing at all in them, and at least 1.6 m away
func _bad(res: Array, roof_under: float) -> String:
	for k: String in res[0]:
		if strict and not ["Look64/L64_0", "Look64/L64_1", "Look64/L64_3", "Look64/L64_4"].any(func(l): return k.ends_with(l)): return "touches: " + k
		if LOOSE.any(func(l): return k.contains(l)): continue
		if k.contains("RoofGardens") and res[0][k][0] >= res[2] * 0.4: return "under the lawn: " + k      # (elsewhere what lies 1-3 cm up is paint and stains)
		if res[0][k][1] > 0.05 and res[0][k][0] >= 2: return "stands in it: " + k
	for k: String in res[1]:
		if LOOSE.any(func(l): return k.contains(l)): continue
		if res[1][k][1] < roof_under and res[1][k][0] >= res[2] * 0.5: return "roof: " + k
	return ""

## `--g654-find=<metres>`: for each puddle with something in it, or a roof lower than that over it, the nearest clear place
func _find(sp: Array, roof_under: float) -> void:
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	var L64 = W.Look64
	var out: PackedStringArray = []
	for i in sp.size():
		var s: Dictionary = sp[i]
		if s.src == "look68": continue
		strict = false
		for a in OS.get_cmdline_user_args(): if a.begins_with("--g654-strict="): strict = true
		if strict and not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--g654-strict=") and str(i) in a.substr(14).split(",")): continue
		var why := _bad(_check(i, s), roof_under)
		if why == "": continue
		var got := ""
		for k: float in [1.0, 0.8]:
			var d := 1.6 if strict else 0.4
			while d <= REACH and got == "":
				for a in 24:
					var an := TAU * a / 24.0 + d
					var t := s.duplicate(); t.c = s.c + Vector3(cos(an) * d, 0, sin(an) * d); t.hx = s.hx * k; t.hz = s.hz * k
					var r := W.audit(space, t)
					if r.miss > 0 or r.wall != "" or r.spread > 0.03 or r.ny_min < 0.99 or absf(r.gap_max - 0.012) > 0.012: continue
					if s.src == "look64" and (L64._kept(t.c) or L64._by_label(t.c, 2.0)): continue
					var clash := false
					for o in sp:
						if o != s and absf(o.c.y - t.c.y) < 1.0 and Vector2(o.c.x - t.c.x, o.c.z - t.c.z).length() < maxf(t.hx, t.hz) + maxf(o.hx, o.hz) + 0.3: clash = true; break
					if clash or _bad(_check(i, t), roof_under) != "": continue
					s.c = t.c; s.hx = t.hx; s.hz = t.hz
					got = "%.2f, %.2f, %.2f x%.1f (%.1f m)" % [t.c.x, t.c.y, t.c.z, k, d]; break
				d += 0.4
			if got != "": break
		out.append("%d %s | %s | %s" % [i, lines[i].get_slice("\n", 0), why, got if got != "" else "NONE"])
	FileAccess.open(dir + "/find.txt", FileAccess.WRITE).store_string("\n".join(out) + "\n")

const REACH := 6.0
func _put(all: Array, sp: Array, m: Mesh, xf: Transform3D, g: Node) -> void:
	var b := xf * m.get_aabb()
	while all.size() < sp.size(): all.append([])
	for i in sp.size():
		var s: Dictionary = sp[i]; var r: float = maxf(s.hx, s.hz) + REACH
		if b.position.x > s.c.x + r or b.end.x < s.c.x - r or b.position.z > s.c.z + r or b.end.z < s.c.z - r: continue
		if b.end.y < s.c.y + 0.003 or b.position.y > s.c.y + 14.0: continue
		var nm := String(g.name); var q := g
		for k in 3:
			q = q.get_parent()
			if q: nm = String(q.name) + "/" + nm
		(all[i] as Array).append([m, xf, nm, b])

func _stills(sp: Array, which: String) -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	for l: Light3D in get_tree().root.find_children("*", "Light3D", true, false): if not l is DirectionalLight3D: l.shadow_enabled = false
	RenderingServer.render_loop_enabled = true
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.fov = 60.0; cam.far = 2000.0; Game.level.add_child(cam); cam.make_current()
	Game.player.set_physics_process(false)
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	for i in sp.size():
		if which == "moved":
			if not G654.MOVES.any(func(m): return (sp[i].c as Vector3).distance_to(m[1]) < 0.05): continue
		elif which != "all" and not str(i) in which.split(","): continue
		var s: Dictionary = sp[i]
		var best := Vector3.ZERO; var bd := -1.0
		for k in 16:
			var an := TAU * k / 16.0; var to: Vector3 = s.c + Vector3(cos(an) * 3.4, 1.9, sin(an) * 3.4)
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(s.c + Vector3(0, 0.3, 0), to + (to - s.c) * 0.3))
			var d := 99.0 if h.is_empty() else (h.position as Vector3).distance_to(s.c)
			if d > bd + 0.01: bd = d; best = to
		cam.global_position = best; cam.look_at(s.c + Vector3(0, 0.1, 0))
		Game.player.global_position = best + (best - s.c) * Vector3(1.5, 0, 1.5)
		get_viewport().disable_3d = false
		for k in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%02d.jpg" % [dir, i], 0.9)
		get_viewport().disable_3d = true
		print("[g654-probe] still ", i)
