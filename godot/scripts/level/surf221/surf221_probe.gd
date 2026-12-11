extends Node
## surf221 probe (`--surf221-probe`, with --no-title --no-bots --no-cutscenes --no-capture): every 3 m over every island it
## finds the walkable top, stands Vesk there and asks the audio director for the footstep set twice (surf221 off, then on).
## Next to that it writes down what the floor LOOKS like: the collider's own look (step204), its mesh path, its albedo
## (material colour or the mesh's vertex colours), and any thin collider-less cover lying on it (a lawn, a rug, a mat).
## Prints one row per island (tag before -> after, looks, covers) and every spot whose look has no step204 opinion.
## `--surf221-only=a,b` probes only those islands; `--surf221-at=x,y,z` prints one spot.

const S := preload("res://scripts/level/step204/step204.gd")
const F := preload("res://scripts/level/surf221/surf221.gd")
const GP := preload("res://scripts/level/ground/ground.gd")
var rows := {}         # island -> { before: {set:n}, after: {set:n}, looks: {look:n}, covers: {}, n }
var unknown := {}      # look|path -> [n, albedo, sets, example]
var changed := {}      # island: "before->after" -> [n, example, why]
var vis_bad := {}      # island: "visible -> after" -> [n, example]
var grid := {}         # Vector2i (8 m) -> [[aabb, label, set]]  every floor-like mesh / multimesh instance (what you SEE)

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var L = Game.level
	S.styles()
	Game.player.set_physics_process(false)
	_build_grid(L)    # stood still at each spot: no rail grabs / lifts in between (a grabbed rail reads "metal")
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--surf221-only="): only = a.substr(15).split(",")
		if a.begins_with("--surf221-at="):
			var p := a.substr(13).split(",")
			var at := Vector3(float(p[0]), float(p[1]), float(p[2]))
			_probe(at + Vector3(0, 3, 0), "", true)
			for gi in L.find_children("*", "GeometryInstance3D", true, false):
				var boxes := []
				var ga: AABB = (gi as Node3D).global_transform * (gi as GeometryInstance3D).get_aabb()
				if at.x < ga.position.x - 1 or at.x > ga.end.x + 1 or at.z < ga.position.z - 1 or at.z > ga.end.z + 1: continue
				if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh and (gi as MultiMeshInstance3D).multimesh.mesh:
					var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
					for i in mm.instance_count: boxes.append((gi as Node3D).global_transform * mm.get_instance_transform(i) * mm.mesh.get_aabb())
				elif gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
					boxes.append((gi as Node3D).global_transform * (gi as MeshInstance3D).mesh.get_aabb())
				for bx: AABB in boxes:
					if at.x >= bx.position.x and at.x <= bx.end.x and at.z >= bx.position.z and at.z <= bx.end.z and bx.end.y > at.y - 1.0 and bx.position.y < at.y + 1.0:
						var m: Material = (gi as GeometryInstance3D).material_override
						if m == null and gi is MeshInstance3D: m = S._mat(gi)
						if m == null and gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh.mesh.get_surface_count() > 0: m = (gi as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0)
						print("[surf221]   piece %s top %.2f size %s vis %s mat %s" % [_path(gi), bx.end.y, bx.size.snapped(Vector3(0.1, 0.1, 0.1)), (gi as Node3D).is_visible_in_tree(), S._key(m) if m else "-"])
			get_tree().quit(); return
	var n := 0
	var isls: Array = L.islands.keys(); isls.sort()
	for isl in isls:
		if not only.is_empty() and not only.has(isl): continue
		var r: Rect2 = L.islands[isl]
		var h: float = float(L.heights.get(isl, 0.0))
		var x := r.position.x + 1.0
		while x < r.end.x:
			var z := r.position.y + 1.0
			while z < r.end.y:
				_probe(Vector3(x, h + 12.0, z), isl, false); n += 1
				z += 3.0
			x += 3.0
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	print("[surf221] %d spots probed" % n)
	var d = Snd.director
	for isl in isls:
		if not rows.has(isl): continue
		var rw: Dictionary = rows[isl]
		print("[surf221] ZONE %-22s area %-9s n %3d before %s after %s seen %s looks %s covers %s" % [isl, d.island_area.get(isl, "?"), rw.n, _top(rw.before), _top(rw.after), _top(rw.get("seen", {}), 4), _top(rw.looks, 3), _top(rw.covers, 2)])
	var vk := vis_bad.keys(); vk.sort()
	for k in vk: print("[surf221] SEEN %-58s x%d e.g. %s" % [k, vis_bad[k][0], vis_bad[k][1]])
	var ck := changed.keys(); ck.sort()
	for k in ck: print("[surf221] CHANGED %-44s x%d e.g. %s (%s)" % [k, changed[k][0], changed[k][1], changed[k][2]])
	var uk := unknown.keys(); uk.sort()
	for k in uk: print("[surf221] UNKNOWN %-60s x%d albedo %s sets %s e.g. %s" % [k, unknown[k][0], unknown[k][1], unknown[k][2], unknown[k][3]])
	get_tree().quit()

func _top(d: Dictionary, k := 3) -> String:
	var ks := d.keys(); ks.sort_custom(func(a, b): return d[a] > d[b])
	var s := []
	for i in mini(k, ks.size()): s.append("%s:%d" % [ks[i], d[ks[i]]])
	return "{" + ",".join(s) + "}"

func _probe(from: Vector3, isl: String, verbose: bool) -> void:
	var space := get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 24, 0), 1, [Game.player.get_rid()])
	var hit := space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.7: return
	var pos: Vector3 = hit.position
	var look := S.look_of(hit.collider)
	var pl: CharacterBody3D = Game.player
	pl.global_position = pos + Vector3(0, 0.05, 0)
	pl.riding = false
	var d = Snd.director
	if d == null: return
	if isl != "": d.cur_island = isl
	F.enabled = false
	var before: String = d.surface()
	F.enabled = true
	var after: String = d.surface()
	var why := F.last_why
	var cov := F.cover_at(pos)
	var cover := "" if cov.is_empty() else "%s(%s)" % [cov.kind, cov.set]
	var path := _path(hit.collider)
	var alb := _albedo(hit.collider)
	if not rows.has(isl): rows[isl] = { before = {}, after = {}, looks = {}, covers = {}, n = 0 }
	var rw: Dictionary = rows[isl]
	rw.n += 1
	rw.before[before] = int(rw.before.get(before, 0)) + 1
	rw.after[after] = int(rw.after.get(after, 0)) + 1
	rw.looks[look] = int(rw.looks.get(look, 0)) + 1
	if cover != "": rw.covers[cover] = int(rw.covers.get(cover, 0)) + 1
	var spot := "%s" % pos.snapped(Vector3(0.1, 0.1, 0.1))
	var vis := _seen(pos)
	if not rw.has("seen"): rw.seen = {}
	rw.seen[vis[0]] = int(rw.seen.get(vis[0], 0)) + 1
	if vis[1] != "" and vis[1] != after and not (vis[1] in ["tile", "concrete"] and after == "stone" and not Snd.has_sound("step_" + vis[1])):
		var vk := "%s: %s=%s -> %s" % [isl, vis[0], vis[1], after]
		if not vis_bad.has(vk): vis_bad[vk] = [0, spot + " look " + look]
		vis_bad[vk][0] += 1
	if before != after:
		var ck := "%s: %s -> %s" % [isl, before, after]
		if not changed.has(ck): changed[ck] = [0, spot, why]
		changed[ck][0] += 1
	if not S.EXPECT.has(look):
		var uk := "%s | %s | %s" % [look, _short(path), isl]
		if not unknown.has(uk): unknown[uk] = [0, alb, {}, spot + " " + _detail(hit.collider)]
		unknown[uk][0] += 1
		unknown[uk][2][after] = int(unknown[uk][2].get(after, 0)) + 1
	if verbose: print("[surf221] at %s collider %s look %s albedo %s cover %s before %s after %s (%s) %s" % [pos, path, look, alb, cover, before, after, why, _detail(hit.collider)])

## the visible mesh next to the collider: mesh type, size, material class / shader uniforms
func _detail(col: Object) -> String:
	var n := col as Node
	var cands: Array = []
	if n.get_parent() is GeometryInstance3D: cands.append(n.get_parent())
	for c in n.get_children(): if c is GeometryInstance3D: cands.append(c)
	if n.get_parent():
		for c in n.get_parent().get_children(): if c is GeometryInstance3D and not cands.has(c): cands.append(c)
	var out := []
	for gi in cands.slice(0, 3):
		var m: Material = S._mat(gi)
		var s := "%s[%s %s]" % [gi.name, (gi as MeshInstance3D).mesh.get_class() if gi is MeshInstance3D and gi.mesh else gi.get_class(), gi.get_aabb().size.snapped(Vector3(0.1, 0.1, 0.1))]
		if m is ShaderMaterial and (m as ShaderMaterial).shader:
			var us := []
			for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
				var v = (m as ShaderMaterial).get_shader_parameter(u.name)
				us.append("%s=%s" % [u.name, (v.resource_path.get_file() if v is Resource else str(v)).left(24)])
			s += " u{" + ",".join(us).left(220) + "}"
		elif m is BaseMaterial3D:
			s += " std(%s tex %s vc %s)" % [(m as BaseMaterial3D).albedo_color.to_html(false), (m as BaseMaterial3D).albedo_texture.resource_path.get_file() if (m as BaseMaterial3D).albedo_texture else "-", (m as BaseMaterial3D).vertex_color_use_as_albedo]
		out.append(s)
	return " ; ".join(out)

func _short(p: String) -> String:
	var parts := p.split("/")
	var out := []
	for s in parts: out.append("@" if s.begins_with("@") else s)
	return "/".join(out)

func _path(n: Node) -> String:
	var s := []
	for i in 5:
		if n == null or n == Game.level: break
		s.append(String(n.name)); n = n.get_parent()
	return "/".join(s)

## the colour the floor shows: its material's albedo, or the average of its mesh's vertex colours
func _albedo(col: Object) -> String:
	var n := col as Node
	if n == null: return "?"
	var cands: Array = []
	if n.get_parent() is GeometryInstance3D: cands.append(n.get_parent())
	for c in n.get_children(): if c is GeometryInstance3D: cands.append(c)
	if n.get_parent():
		for c in n.get_parent().get_children(): if c is GeometryInstance3D and not cands.has(c): cands.append(c)
	for gi in cands:
		var m: Material = S._mat(gi)
		var c := F.colour_of(gi, m)
		if c.a >= 0.0: return "#" + c.to_html(false) + ("/" + String(gi.name).left(16))
	return "-"

# ---------------------------------------------------------------- what you see
## every visible floor-like piece: mesh instances and multimesh instances (box-ish, footprint >= 0.5 m2, under 3 m tall),
## by world AABB on an 8 m grid; the lawns are labelled "lawn"
func _build_grid(L: Node) -> void:
	var t0 := Time.get_ticks_msec()
	var K = L.get_meta("garden_kit") if L.has_meta("garden_kit") else null
	var lawn_mat = K.lawn_mat if K else null
	var n := 0
	for gi in L.find_children("*", "GeometryInstance3D", true, false):
		if not (gi as Node3D).is_visible_in_tree() or gi is Label3D or gi is GPUParticles3D or gi is CPUParticles3D: continue
		if gi is MultiMeshInstance3D:
			var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D: continue
			var m: Material = (gi as GeometryInstance3D).material_override
			if m == null and mm.mesh.get_surface_count() > 0: m = mm.mesh.surface_get_material(0)
			var lab := _label(m, lawn_mat)
			var gx := (gi as Node3D).global_transform
			var ma := mm.mesh.get_aabb()
			# headless: the RenderingServer copy of the instances can't be read back; the kits keep theirs in "xforms"
			if not gi.has_meta("xforms"): continue
			for xf: Transform3D in gi.get_meta("xforms"):
				n += int(_add(gx * xf * ma, lab))
		elif gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			var m: Material = S._mat(gi)
			n += int(_add((gi as Node3D).global_transform * (gi as MeshInstance3D).mesh.get_aabb(), _label(m, lawn_mat)))
	# the ground pass's own list of the floor slabs it styled (multimesh decks split per area included)
	var g: Node = L.get_node_or_null("Ground")
	if g and g.get("floors") != null:
		for f in g.floors:
			var r: Rect2 = f.rect
			if r.size == Vector2.ZERO: continue
			var nm: String = GP.STYLE_NAMES[f.style] if f.style < GP.STYLE_NAMES.size() else "curb"
			n += int(_add(AABB(Vector3(r.position.x, f.top - 0.5, r.position.y), Vector3(r.size.x, 0.5, r.size.y)), ["ground:" + nm, S.EXPECT.get("ground:" + nm, "")]))
	print("[surf221] seen-grid %d pieces in %d ms" % [n, Time.get_ticks_msec() - t0])

func _label(m: Material, lawn_mat) -> Array:
	if m == null: return ["none", ""]
	if lawn_mat and m == lawn_mat: return ["lawn", "grass"]
	var k := S._key(m)
	return [k, S.EXPECT.get(k, "")]

func _add(a: AABB, lab: Array) -> bool:
	if a.size.y > 3.0 or a.size.x * a.size.z < 0.5 or a.size.x > 80.0 or a.size.z > 80.0: return false
	var lo := Vector2i(floori(a.position.x / 8.0), floori(a.position.z / 8.0))
	var hi := Vector2i(floori(a.end.x / 8.0), floori(a.end.z / 8.0))
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var k := Vector2i(x, z)
			if not grid.has(k): grid[k] = []
			grid[k].append([a, lab[0], lab[1]])
	return true

## the visible top at a floor point: the piece whose top is nearest above the hit (within -0.12..+0.2 m), thinnest on ties
func _seen(p: Vector3) -> Array:
	var k := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
	var best: Array = ["?", ""]
	var bt := -INF
	var bs := INF
	for e in grid.get(k, []):
		var a: AABB = e[0]
		if p.x < a.position.x or p.x > a.end.x or p.z < a.position.z or p.z > a.end.z: continue
		var top := a.end.y
		if top < p.y - 0.12 or top > p.y + 0.2: continue
		if top > bt + 0.02 or (absf(top - bt) <= 0.02 and a.size.y < bs):
			bt = top; bs = a.size.y; best = [e[1], e[2]]
	return best
