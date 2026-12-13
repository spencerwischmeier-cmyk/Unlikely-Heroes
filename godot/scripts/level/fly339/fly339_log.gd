extends "res://scripts/level/clip231/clip231_probe.gd"
## fly339 logger (`--fly339-log [--fly339-tag=<t>]`, dev only): flying bots (Tin Hornets, any `flier`) and Dodger as a check,
## in level 1 fights. Every physics frame, per flier within 70 m of Vesk:
##   in_col   its core (sphere FLY_R) is inside a game collider (any layer; bots, Vesk, crates that move and triggers left out)
##   in_vis   its core is inside a visible mesh (clip231's triangle copy of the still level, batches included; headless,
##            multimeshes count only where their transforms are kept in "xfs"/"xforms" meta, see _build_visual)
##   enters   in_col/in_vis starts (a pass into something), named in the spot lines
##   hidden   seconds past HIDE_S with no line from Vesk's eyes to it (colliders on layer 1 + visible meshes)
##   under    seconds with something solid over it (within 4 m) while Vesk stands above that thing (under a deck)
## Its shots: from_in (fired from inside something), cover (the line from the muzzle to Vesk crosses a visible mesh or a
## collider of another layer than 1, which enemy shots fly through), and bolts that fly through such things in flight.
## Prints "[fly339] <tag> ..." at exit and writes /tmp/fly339_<tag>.txt every 15 s.
const FLY_R := 0.3
const HIDE_S := 1.5
## colliders that stand for something you can see: not rails31/late197 guards (layers 10, 11) or snag320 fillers (24)
const SOLID := 0xFFFFFFFF & ~((1 << 9) | (1 << 10) | (1 << 23))
var tag := "run"
var rows := {}           # kind -> counters
var spots: Array = []
var hid := {}            # id -> seconds unseen
var was_in := {}         # id -> bool
var seen_shots := {}     # shot node id -> true (judged at the muzzle)
var thru_shots := {}     # shot node id -> true (counted once in flight)
var _dump := 0.0
var _rq := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fly339-tag="): tag = a.substr(13)
		if a.begins_with("--fly339-still="): still = a.substr(15)
	sphere = SphereShape3D.new(); sphere.radius = FLY_R
	shape_q = PhysicsShapeQueryParameters3D.new(); shape_q.shape = sphere
	shape_q.collide_with_areas = false; shape_q.collide_with_bodies = true
	get_tree().root.tree_exiting.connect(_report)

func _exit_tree() -> void: pass

var still := ""          # --fly339-still=<prefix> (xvfb): the game camera when a hornet goes into something, up to 6
var shots_n := 0
var shot_last := -10.0
func _grab(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)
	print("[fly339] still ", path)

func _row(k: String) -> Dictionary:
	if not rows.has(k): rows[k] = { frames = 0, in_col = 0, in_vis = 0, enters = 0, hidden = 0.0, under = 0.0, shots = 0, from_in = 0, cover = 0, thru = 0 }
	return rows[k]

func _process(dt: float) -> void:
	if done or not is_inside_tree() or get_tree().paused: return
	t += dt
	if not settled:
		var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
		var busy: bool = b != null and "done" in b and not b.done
		if (busy and t < 240.0) or t < 14.0: return
		settled = true; _build_visual()
		return
	_dump += dt
	if _dump > 15.0: _dump = 0.0; _write(false)

func _physics_process(dt: float) -> void:
	if not settled or done or get_tree().paused or Game.player == null: return
	var pl: Node3D = Game.player
	var pp := pl.global_position
	var eye := pp + Vector3(0, 1.5, 0)
	var world := get_viewport().world_3d.direct_space_state
	var vis := PhysicsServer3D.space_get_direct_state(vspace)
	var list: Array = []
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b is Node3D and b.get("flier") == true and not b.get("dead") and (b as Node3D).is_visible_in_tree():
			list.append([b, String(b.get_script().resource_path).get_file().get_basename()])
	var d := _dodger()
	if d and d.is_visible_in_tree(): list.append([d, "dodger"])
	var ex := _agent_rids([])
	for b in get_tree().get_nodes_in_group("bots"): if b is CollisionObject3D: ex.append((b as CollisionObject3D).get_rid())
	for a in list:
		var n: Node3D = a[0]; var kind: String = a[1]
		var p := n.global_position
		if p.distance_to(pp) > 70.0: continue
		var r := _row(kind)
		r.frames += 1
		var id := n.get_instance_id()
		var what := _inside(world, vis, p, ex)
		if what != "":
			if what.begins_with("mesh:"): r.in_vis += 1
			else: r.in_col += 1
			if not was_in.get(id, false):
				r.enters += 1
				spots.append("%s enter %s %s t=%.1f" % [kind, what, str(p.snapped(Vector3.ONE * 0.1)), t])
				if still != "" and kind != "dodger" and shots_n < 6 and t - shot_last > 3.0:
					shots_n += 1; shot_last = t
					_grab("%s_%d_%s.png" % [still, shots_n, what.get_slice("/", what.get_slice_count("/") - 1).replace(":", "_")])
		was_in[id] = what != ""
		if kind == "dodger": continue
		# seen from Vesk's eyes?
		var blocked := _blocked(world, vis, eye, p, ex)
		var h: float = hid.get(id, 0.0)
		h = h + dt if blocked else 0.0
		hid[id] = h
		if h > HIDE_S:
			r.hidden += dt
			if absf(h - HIDE_S - dt) < dt * 0.5: spots.append("%s hidden %s t=%.1f" % [kind, str(p.snapped(Vector3.ONE * 0.1)), t])
		# under a deck he stands on
		_rq.from = p; _rq.to = p + Vector3(0, 4.0, 0); _rq.collision_mask = 1; _rq.exclude = ex
		var up := world.intersect_ray(_rq)
		if not up.is_empty() and pp.y > float(up.position.y) - 0.3:
			r.under += dt
	# enemy shots: at the muzzle, then in flight
	var shots = Game.combat.get("shots") if Game.combat else null
	if shots is Array:
		for s in shots:
			var sn = s.get("node")
			if not is_instance_valid(sn) or s.get("reflected", false): continue
			var sid: int = (sn as Node).get_instance_id()
			var sp: Vector3 = (sn as Node3D).global_position
			if not seen_shots.has(sid):
				seen_shots[sid] = true
				var src := _shooter(sp)
				var r := _row(src[1] if src.size() > 0 else "shot?")
				r.shots += 1
				if src.size() > 0 and (src[0] as Node).get("flier") == true and _inside(world, vis, (src[0] as Node3D).global_position, ex) != "":
					r.from_in += 1; spots.append("%s shot_from_inside %s t=%.1f" % [r_name(src), str(sp.snapped(Vector3.ONE * 0.1)), t])
				var c := _cover(world, vis, sp, pp + Vector3(0, 0.9, 0), ex)
				if c != "":
					r.cover += 1; spots.append("%s shot_through_cover %s %s t=%.1f" % [r_name(src), c, str(sp.snapped(Vector3.ONE * 0.1)), t])
			elif not thru_shots.has(sid):
				var v: Vector3 = s.get("vel", Vector3.ZERO)
				var c2 := _cover(world, vis, sp, sp + v * dt, ex)
				if c2 != "":
					thru_shots[sid] = true
					_row("bolts").thru += 1
					spots.append("bolt_through %s %s t=%.1f" % [c2, str(sp.snapped(Vector3.ONE * 0.1)), t])
	if seen_shots.size() > 400: seen_shots.clear(); thru_shots.clear()

func r_name(src: Array) -> String: return String(src[1]) if src.size() > 1 else "?"

## the flier nearest a fresh shot (shots leave 0.9 m in front of the muzzle)
func _shooter(sp: Vector3) -> Array:
	var best: Array = []; var bd := 3.0
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b is Node3D:
			var dd := (b as Node3D).global_position.distance_to(sp)
			if dd < bd: bd = dd; best = [b, String(b.get_script().resource_path).get_file().get_basename()]
	return best

func _inside(world: PhysicsDirectSpaceState3D, vis: PhysicsDirectSpaceState3D, p: Vector3, ex: Array) -> String:
	# a collider first (what the flight steering could know about), then a visible mesh with no collider round it
	shape_q.transform = Transform3D(Basis(), p); shape_q.exclude = ex; shape_q.collision_mask = SOLID
	for r in world.intersect_shape(shape_q, 6):
		var col: Object = r.collider
		if col == null or col is Area3D or col is CharacterBody3D or col is RigidBody3D: continue
		if (col as Node).is_in_group("bots") or (col as Node).is_in_group("crate"): continue
		return "collider:" + _name(col as Node) + "@L" + str((col as CollisionObject3D).collision_layer)
	shape_q.collision_mask = 0xFFFFFFFF; shape_q.exclude = []
	for r in vis.intersect_shape(shape_q, 2):
		return "mesh:" + String(vnames.get("%d:%d" % [(r.rid as RID).get_id(), int(r.shape)], "?"))
	return ""

func _blocked(world: PhysicsDirectSpaceState3D, vis: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array) -> bool:
	_rq.from = a; _rq.to = b; _rq.collision_mask = 1; _rq.exclude = ex
	if not world.intersect_ray(_rq).is_empty(): return true
	_rq.exclude = []; _rq.collision_mask = 0xFFFFFFFF
	return not vis.intersect_ray(_rq).is_empty()

## what a shot line crosses that a shot doesn't stop on (combat stops enemy shots on layer 1 only)
func _cover(world: PhysicsDirectSpaceState3D, vis: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array) -> String:
	_rq.from = a; _rq.to = b; _rq.collision_mask = 1; _rq.exclude = ex
	var w := world.intersect_ray(_rq)
	var lim := b
	if not w.is_empty(): lim = w.position     # it stops there anyway
	if a.distance_to(lim) < 0.05: return ""
	_rq.to = lim; _rq.exclude = []; _rq.collision_mask = 0xFFFFFFFF
	var h := vis.intersect_ray(_rq)
	if not h.is_empty(): return "mesh:" + String(vnames.get("%d:%d" % [(h.rid as RID).get_id(), int(h.shape)], "?"))
	_rq.collision_mask = SOLID & ~1; _rq.exclude = ex
	var o := world.intersect_ray(_rq)
	if not o.is_empty():
		var col: Object = o.collider
		if col and not (col is Area3D) and not (col is CharacterBody3D) and not (col as Node).is_in_group("bots") and not (col as Node).is_in_group("targets"):
			return "collider:" + _name(col as Node) + "@L" + str((col as CollisionObject3D).collision_layer)
	return ""

var _headless := DisplayServer.get_name() == "headless"
var skipped_mm := 0
func _build_visual() -> void:
	vspace = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(vspace, true)
	var st: Array = [Game.main]
	var shapes := {}
	var n_mesh := 0
	var n_inst := 0
	var cur := RID()
	var cur_n := 0
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n.name == "SkyWorld" or n == Game.player: continue
		if n is Node3D and _is_citizen(n): continue
		if n.is_in_group("bots") or n == _dodger(): continue
		if n is CollisionObject3D and not (n is StaticBody3D): continue   # moving things (props that react, crates, bodies)
		for c in n.get_children(): st.append(c)
		if not (n is GeometryInstance3D) or not (n as GeometryInstance3D).is_visible_in_tree(): continue
		if n is GPUParticles3D or n is CPUParticles3D or n is Label3D: continue
		var g := n as GeometryInstance3D
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var mesh: Mesh = null
		var xfs: Array = []
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh; xfs = [g.global_transform]
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			if mm.instance_count > 4000: continue   # grass / scatter
			if _headless:
				# the dummy renderer reads every instance back as identity: use the kept transforms, else leave it out
				var kept = g.get_meta("xfs") if g.has_meta("xfs") else (g.get_meta("xforms") if g.has_meta("xforms") else null)
				if not (kept is Array):
					skipped_mm += 1
					if OS.get_cmdline_user_args().has("--fly339-mm"): print("[fly339-mm] ", _name(g), " n=", mm.instance_count, " aabb=", g.get_aabb())
					continue
				for xf in kept: if xf is Transform3D: xfs.append(g.global_transform * (xf as Transform3D))
			else:
				for i in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count): xfs.append(g.global_transform * mm.get_instance_transform(i))
		if mesh == null or _skip_mat(g, mesh): continue
		var ab := g.get_aabb()
		if ab.size.length() > 400.0: continue
		var sh: RID = shapes.get(mesh, RID())
		if not sh.is_valid():
			var faces := mesh.get_faces()
			if faces.size() < 3: continue
			n_tris += faces.size() / 3
			sh = PhysicsServer3D.concave_polygon_shape_create()
			PhysicsServer3D.shape_set_data(sh, { "faces": faces, "backface_collision": true })
			shapes[mesh] = sh
		var nm := _name(g)
		if n_mesh % 400 == 0 and self_test_pts.size() < 20 and xfs.size() > 0:
			var f0: Vector3 = mesh.get_faces()[0]
			self_test_pts.append((xfs[0] as Transform3D) * f0)
		for xf: Transform3D in xfs:
			if absf(xf.basis.determinant()) < 1e-6: continue     # (pieces hidden by a zero scale: Jolt would take them as unscaled)
			# up to PER_BODY shapes share one static body: Jolt's space holds 10240 bodies at most
			if cur_n >= PER_BODY or not cur.is_valid():
				if cur.is_valid(): PhysicsServer3D.body_set_space(cur, vspace)
				cur = PhysicsServer3D.body_create(); cur_n = 0
				PhysicsServer3D.body_set_mode(cur, PhysicsServer3D.BODY_MODE_STATIC)
				vbodies.append(cur)
			PhysicsServer3D.body_add_shape(cur, sh, xf)
			vnames["%d:%d" % [cur.get_id(), cur_n]] = nm
			cur_n += 1; n_inst += 1
		n_mesh += 1
	if cur.is_valid(): PhysicsServer3D.body_set_space(cur, vspace)
	print("[fly339] (%d multimeshes left out headless) " % skipped_mm, "visual space: %d meshes, %d pieces in %d bodies, %d triangles" % [n_mesh, n_inst, vbodies.size(), n_tris])
	_selftest_at = self_test_pts

func _report() -> void:
	if done: return
	done = true
	_write(true)

func _write(final: bool) -> void:
	var lines := PackedStringArray()
	for k in rows:
		var r: Dictionary = rows[k]
		lines.append("[fly339] %s %s frames %d in_col %d in_vis %d enters %d hidden %.1f under %.1f shots %d from_in %d cover %d thru %d" % [tag, k, r.frames, r.in_col, r.in_vis, r.enters, r.hidden, r.under, r.shots, r.from_in, r.cover, r.thru])
	if final: for l in lines: print(l)
	var f := FileAccess.open("/tmp/fly339_%s.txt" % tag, FileAccess.WRITE)
	if f:
		for l in lines: f.store_line(l)
		for s in spots: f.store_line(s)
