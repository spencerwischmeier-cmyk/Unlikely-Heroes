extends Node
## impactfx336 probe (`--impactfx336-probe[=file]`, with --no-title --no-bots --no-cutscenes --no-capture): what a shot does to
## each thing you can SEE. For every mesh in the level (and the reactive props, enemies stay out) it fires a ray from four
## sides at the mesh's middle; a ray that lands on the mesh's own box is a sample. Per sample it writes: the look of the mesh
## (material texture / shader, step204's key), the names above it, the collider the shot really hit and the surface
## weapon_feel.impact() picks for it (and so the effect and sound), whether a scorch mark of a bolt's size would hang over an
## edge (4 corner rays), and whether the mesh moves (wind shader, swaying, reactive prop). One TSV row per sample; the offline
## script (report logs) maps looks to what the thing is made of and counts wrong / missing impacts.
## Also: every water surface gets a ray from above (does a shot meet anything at the water's top?).
const S := preload("res://scripts/level/step204/step204.gd")
const I := preload("res://scripts/level/impactfx336/impactfx336.gd")
var samples: Array = []
var out := "user://impactfx336_probe.tsv"
var rows: PackedStringArray = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--impactfx336-probe="): out = a.substr(20)
	_run.call_deferred()

func _run() -> void:
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	print("[impactfx336] probe start")
	for i in 300:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	S.styles()
	I.index_slices(self)
	while not I.ready: await get_tree().process_frame
	Game.player.set_physics_process(false)
	Game.player.global_position = Vector3(0, -500, 0)
	var feel: Node = Game.combat.feel
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--impactfx336-at="):
			var v := a.substr(17).split(",")
			var pt := Vector3(float(v[0]), float(v[1]), float(v[2]))
			for e in I._grid.get(Vector2i(floori(pt.x / I.CELL), floori(pt.z / I.CELL)), []):
				if (e[0] as AABB).grow(0.3).has_point(pt): print("[impactfx336] at %s box %s class '%s' vol %.3f in %s" % [pt, e[0], e[1], e[2], (e[0] as AABB).has_point(pt)])
			print("[impactfx336] at -> '%s'" % I.at(pt))
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	var meshes: Array = []
	_collect(get_tree().current_scene, meshes)
	var n_samp := 0
	var t0 := Time.get_ticks_msec()
	print("[impactfx336] %d meshes" % meshes.size())
	var k_i := 0
	for gi in meshes:
		k_i += 1
		if k_i % 1000 == 0: print("[impactfx336] at %d, %d samples, %d ms" % [k_i, n_samp, Time.get_ticks_msec() - t0])
		var mi := gi as MeshInstance3D
		var bb: AABB = mi.global_transform * mi.get_aabb()
		if bb.size.length() < 0.3 or bb.size.length() > 400.0: continue
		var m: Material = S._mat(mi)
		var look := S._key(m) if m else "nomat"
		var c := bb.get_center()
		var got := 0
		for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.DOWN]:
			var r: float = bb.size.length() * 0.5 + 2.0
			var from: Vector3 = c - d * r
			var q := PhysicsRayQueryParameters3D.create(from, c + d * 0.5)
			var h := space.intersect_ray(q)
			if h.is_empty(): continue
			if not bb.grow(0.08).has_point(h.position): continue
			var col: Object = h.collider
			samples.append([rows.size(), col, h.position, h.normal])
			var surf := "?"
			var n: Vector3 = h.normal
			var over := _overhang(space, h.position, n, 0.16)
			var cn: String = String((col as Node).name) if col is Node else "?"
			var ccls: String = (col as Object).get_class() if col else "?"
			var mv := _moves(mi, m, col)
			var own := _owns(mi, col)
			rows.append("%s\t%s\t%s\t%s\t%s\t%s\t%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s" % [look, _names(mi), surf, cn, ccls, own, over, mv, str(h.position.snapped(Vector3(0.1, 0.1, 0.1))), str(n.snapped(Vector3(0.01, 0.01, 0.01))), "%.1f" % bb.size.length(), _mname(mi), _why(col), _alb(m), I.of_mesh(mi)])
			n_samp += 1; got += 1
			if got >= 2: break
	# old rule vs impactfx336 for every sample (caches cleared between)
	var was: bool = I.ON
	for mode in [false, true]:
		I.ON = mode; I._cache.clear(); feel._surf_cache.clear()
		for sm in samples:
			var cells := rows[sm[0]].split("\t")
			var sv: String = I.resolve(sm[1], sm[2]) if mode else ""
			if sv == "": sv = feel._surface(sm[1])
			if not mode: cells[2] = sv
			else:
				cells.append(sv)
				var mk := I.markable(sm[1], sv)
				cells.append(("mark:%.2f" % I.fit(space, sm[2], sm[3], 0.32)) if mk else "nomark")
			rows[sm[0]] = "\t".join(cells)
	I.ON = was
	var tr := Time.get_ticks_usec()
	I._cache.clear()
	for sm in samples: I.resolve(sm[1], sm[2])
	print("[impactfx336] resolve cost %.1f us per hit (cold cache)" % [float(Time.get_ticks_usec() - tr) / maxf(1, samples.size())])
	# the wrench: stand 0.9 m from every 40th vertical sample and swing at it (no bots near: knocks on the scenery)
	var w0: int = I.stats.wrench
	var tried := 0
	var wsurf := {}
	for k in range(0, samples.size(), 40):
		var sm: Array = samples[k]
		var nn: Vector3 = sm[3]
		if absf(nn.y) > 0.3: continue
		var at: Vector3 = sm[2] + nn * 0.9 - Vector3(0, 1.0, 0)
		Game.player.global_position = at
		var b4: int = I.stats.wrench
		Game.combat.melee(at, -nn, 1)
		tried += 1
		if I.stats.wrench > b4:
			var sv := I.resolve(sm[1], sm[2])
			if sv == "": sv = feel._surface(sm[1])
			wsurf[sv] = int(wsurf.get(sv, 0)) + 1
	print("[impactfx336] wrench: %d swings at walls, %d knocked (%s)" % [tried, I.stats.wrench - w0, wsurf])
	Game.player.global_position = Vector3(0, -500, 0)
	# water: does a shot meet the water's top?
	for gi in meshes:
		var m2: Material = S._mat(gi)
		var k := S._key(m2) if m2 else ""
		var nm := _names(gi).to_lower()
		if not (k.contains("water") or nm.contains("water") or nm.contains("sea") or nm.contains("pool") or nm.contains("canal")): continue
		var bb2: AABB = (gi as Node3D).global_transform * (gi as VisualInstance3D).get_aabb()
		var top := bb2.position.y + bb2.size.y
		var cc := bb2.get_center()
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(cc.x, top + 3.0, cc.z), Vector3(cc.x, top - 30.0, cc.z))
		var h2 := space.intersect_ray(q2)
		var what := "nothing" if h2.is_empty() else "%s:%s %.2f below" % [String((h2.collider as Node).name), Game.combat.feel._surface(h2.collider), top - h2.position.y]
		rows.append("WATER\t%s\t%s\t%s\t%.1f" % [k, _names(gi), what, bb2.size.length()])
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string("\n".join(rows) + "\n"); f.close()
	print("[impactfx336] probe %d meshes, %d samples, %d ms -> %s" % [meshes.size(), n_samp, Time.get_ticks_msec() - t0, out])
	get_tree().quit()

func _collect(n: Node, acc: Array) -> void:
	if n == Game.player or n.is_in_group("targets"): return
	if n is MeshInstance3D and (n as MeshInstance3D).visible and (n as MeshInstance3D).mesh: acc.append(n)
	for c in n.get_children(): _collect(c, acc)

func _names(n: Node) -> String:
	var s := []
	var p := n
	for i in 4:
		if p == null or p == Game.level or p == get_tree().current_scene: break
		var nm := String(p.name)
		if not nm.begins_with("@"): s.append(nm)
		p = p.get_parent()
	return "/".join(s) if s.size() else "-"

## does the collider belong to this mesh (parent/child/sibling), or is it something else's (merged / a blocker)?
func _owns(mi: Node, col: Object) -> String:
	var c := col as Node
	if c == null: return "?"
	if c.get_parent() == mi or mi.get_parent() == c or c.get_parent() == mi.get_parent(): return "own"
	if c.has_meta("mesh") and c.get_meta("mesh") == mi: return "own"
	return "other"

## how many of a mark's 4 corners have no surface under them (within 6 cm of the hit plane)
func _overhang(space: PhysicsDirectSpaceState3D, p: Vector3, n: Vector3, r: float) -> int:
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	var t1 := n.cross(up).normalized(); var t2 := n.cross(t1).normalized()
	var miss := 0
	for o in [t1 + t2, t1 - t2, -t1 + t2, -t1 - t2]:
		var a: Vector3 = p + o * r * 0.7071 + n * 0.2
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a - n * 0.28))
		if h.is_empty(): miss += 1
	return miss

func _moves(mi: Node, m: Material, col: Object) -> String:
	if col is AnimatableBody3D or col is CharacterBody3D or col is RigidBody3D: return "body"
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		if sh and sh.code.contains("wind"): return "wind"
	var p := mi
	for i in 5:
		if p == null: break
		if p.has_meta("react") or String(p.name).to_lower().contains("react"): return "react"
		p = p.get_parent()
	return "-"

func _mname(mi: MeshInstance3D) -> String:
	var m := mi.mesh
	var r := String(m.resource_name)
	if r == "" and m.resource_path != "": r = m.resource_path.get_file()
	if r == "": r = String(mi.name) if not String(mi.name).begins_with("@") else "?"
	if mi.has_meta("piece"): r += "|" + str(mi.get_meta("piece"))
	return r

## which rule weapon_feel._surface used: a floor material or a name (and the name it matched)
func _why(col: Object) -> String:
	var d = Snd.director
	var n: Node = col as Node
	if n == null: return "?"
	var m: Node = n
	for i in 3:
		if m == null or m == Game.level: break
		if m is GeometryInstance3D and (m as GeometryInstance3D).material_override and d.ground_mat.has((m as GeometryInstance3D).material_override): return "mat"
		for ch in m.get_children():
			if ch is GeometryInstance3D and (ch as GeometryInstance3D).material_override and d.ground_mat.has((ch as GeometryInstance3D).material_override): return "mat"
		m = m.get_parent()
	var ns: Array = d.get_script().get_script_constant_map().get("NAME_SURFACE", [])
	for i in 4:
		if n == null or n == Game.level: break
		var nm := String(n.name).to_lower()
		if not nm.begins_with("@"):
			for k in ns:
				if nm.contains(k[0]): return "name:%d:%s" % [i, nm.left(24)]
		n = n.get_parent()
	return "default"

func _alb(m: Material) -> String:
	if m is BaseMaterial3D: return (m as BaseMaterial3D).albedo_color.to_html(false)
	return "-"
