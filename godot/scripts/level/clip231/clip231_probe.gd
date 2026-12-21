extends Node
## clip231 probe (`--clip231-probe[=<secs>]`): how often citizens, Dodger and the bots stand or walk inside the
## level's props, walls, benches, counters and railings, and inside each other.
## Every SAMPLE s, for every agent it tests two small spheres on the body (knee and chest height, scaled with the
## agent) against
##  - the level's colliders (static bodies; agents, triggers and the floor under the feet don't count), and
##  - the level's visible meshes: once the level has settled, every still mesh (batches included) is copied as a
##    triangle shape into a physics space of the probe's own (grass, lawn, leaves, decals, particles,
##    glass and the agents themselves are left out),
## plus agent-vs-agent overlaps (two bodies closer than 0.45 m). A hit is counted per agent kind, per area and per
## 2 m cell; "[clip231] spot" lines list the worst cells with what they hit.
## `--clip231-tour=<spot>,<spot>,...`: calm-area idle run, Vesk stands at each debug spot for TOUR_S s (no story).
## `--clip231-shot=<file.png> --clip231-at=x,y,z [--clip231-cam=x,y,z]`: stills of one hotspot (run under xvfb):
## Vesk stands by the spot, a camera looks at it, and the frame is saved the first time an agent clips within
## 2.5 m of it (or after SHOT_WAIT s if none does, which the log says), then the game quits.
## Also counts "moving" hits (the agent moved since the last sample) apart from standing ones.
## `--clip231-bones` (seat493): ":seated" hits are bench sitters and rail leaners by design (the knee and chest spheres
## sit inside the bench's one 2.1 x 0.9 x 0.7 box collider and touch its seat); this tests their skeleton joints
## instead and splits mesh contact into up-facing (a hand on an armrest, a foot on the ground) and side faces.

const SAMPLE := 0.5
var _why := OS.get_cmdline_user_args().has("--clip231-why")   # crowd488: name the crowd state of each citizen hit
var _why_seen := {}
const TOUR_S := 45.0
const R := 0.2
var secs := 600.0
var t := 0.0
var acc := 0.0
var settled := false
var vspace: RID
var vbodies: Array = []
const PER_BODY := 128
var vnames := {}          # "body RID id:shape index" -> source name
var n_tris := 0
var tour: PackedStringArray = []
var tour_i := -1
var tour_t := 0.0
var last_pos := {}        # agent id -> Vector3
var hits := {}            # "kind|what" -> count
var samples := {}         # kind -> count
var area_samples := {}    # crowd488: area -> citizen samples (to read the per-area hits against)
var cells := {}           # "area|x,z" -> { n, kinds: {}, what: {} }
var done := false
var self_test_pts: Array = []
var _selftest_at: Array = []
var SHOT_WAIT := 120.0
var shot := ""
var shot_at := Vector3.INF
var shot_cam := Vector3.INF
var shot_t := 0.0
var shot_busy := false
var shape_q: PhysicsShapeQueryParameters3D
var sphere: SphereShape3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clip231-probe="): secs = float(a.substr(16))
		if a.begins_with("--clip231-tour="): tour = a.substr(15).split(",")
		if a.begins_with("--clip231-shot="): shot = a.substr(15)
		if a.begins_with("--clip231-shot-wait="): SHOT_WAIT = float(a.substr(20))
		if a.begins_with("--clip231-at="): shot_at = _v3(a.substr(13))
		if a.begins_with("--clip231-cam="): shot_cam = _v3(a.substr(14))
	sphere = SphereShape3D.new(); sphere.radius = R
	shape_q = PhysicsShapeQueryParameters3D.new(); shape_q.shape = sphere
	shape_q.collide_with_areas = false; shape_q.collide_with_bodies = true

static func _v3(s: String) -> Vector3:
	var f := s.split_floats(",")
	return Vector3(f[0], f[1], f[2]) if f.size() >= 3 else Vector3.INF

func _shot_setup() -> void:
	if shot_cam == Vector3.INF: shot_cam = shot_at + Vector3(5.0, 3.0, 5.0)
	var flat := Vector3(shot_cam.x - shot_at.x, 0, shot_cam.z - shot_at.z).normalized()
	if Game.player:
		Game.player.global_position = shot_at + flat * 7.0 + Vector3(0, 0.5, 0); Game.player.velocity = Vector3.ZERO
	var cam := Camera3D.new(); cam.name = "Clip231Cam"; cam.fov = 55.0
	get_parent().add_child(cam)
	cam.look_at_from_position(shot_cam, shot_at + Vector3(0, 0.8, 0))
	cam.current = true
	print("[clip231] shot: waiting at %s" % shot_at)

func _shot_take(why: String) -> void:
	if shot_busy: return
	shot_busy = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img: img.save_png(shot)
	print("[clip231] shot %s saved: %s" % [shot, why])
	done = true
	get_tree().quit()

# ---------------------------------------------------------------- agents
func _agents() -> Array:
	var out: Array = []   # [node, kind, height]
	var st: Array = [Game.main]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is Node3D and _is_citizen(n):
			if (n as Node3D).is_visible_in_tree(): out.append([n, "citizen:" + _owner(n), 1.6])
			continue
		for c in n.get_children(): st.append(c)
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b is Node3D and (b as Node3D).is_visible_in_tree() and not b.get("dead"): out.append([b, "bot:" + String(b.get_script().resource_path).get_file().get_basename() if b.get_script() else "bot", 1.0])
	var d := _dodger()
	if d: out.append([d, "dodger", 0.0])
	return out

var _dg: Node3D
func _dodger() -> Node3D:
	if _dg and is_instance_valid(_dg): return _dg
	for c in Game.main.get_children():
		var s: Script = c.get_script()
		if s and String(s.resource_path).get_file() == "dodger.gd" and c.get("drone") is Node3D: _dg = c.get("drone"); return _dg
	return null

func _agent_rids(list: Array) -> Array:
	var ex: Array = []
	for a in list:
		var n: Node = a[0]
		if n is CollisionObject3D: ex.append((n as CollisionObject3D).get_rid())
		var p := n.get_parent()
		while p and p != Game.main:
			if p is CollisionObject3D: ex.append((p as CollisionObject3D).get_rid()); break
			p = p.get_parent()
	if Game.player: ex.append(Game.player.get_rid())
	return ex

static func _is_citizen(n: Node) -> bool:
	var f := String(n.scene_file_path)
	return f != "" and f.get_file().begins_with("cit_")

func _owner(n: Node) -> String:
	var p := n.get_parent()
	while p and p != Game.main:
		var s: Script = p.get_script()
		if s: return String(s.resource_path).get_file().get_basename()
		p = p.get_parent()
	return "?"

# ---------------------------------------------------------------- visible meshes as triangles
const SKIP_SHADERS := ["lawn", "grass", "leaf", "ground", "garden_surface", "deck_fill", "water", "cloud", "sky"]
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
		if B493 and String(n.name).begins_with("WayBeacon"): continue   # beacon493: tested live (_beacon_in), not as a still mesh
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
	print("[clip231] visual space: %d meshes, %d pieces in %d bodies, %d triangles" % [n_mesh, n_inst, vbodies.size(), n_tris])
	_selftest_at = self_test_pts

func _skip_mat(g: GeometryInstance3D, mesh: Mesh) -> bool:
	var mats: Array = [g.material_override]
	for i in mesh.get_surface_count(): mats.append(mesh.surface_get_material(i))
	if g is MeshInstance3D:
		for i in mesh.get_surface_count(): mats.append((g as MeshInstance3D).get_surface_override_material(i))
	for m in mats:
		if m is ShaderMaterial and (m as ShaderMaterial).shader:
			var f := String((m as ShaderMaterial).shader.resource_path).get_file()
			for k in SKIP_SHADERS: if f.contains(k): return true
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return true
	var nm := String(g.name).to_lower()
	for k in ["grass", "lawn", "leaf", "decal", "puddle", "shadow", "glass", "beam", "fog", "dust", "mote", "rug", "mat_", "floor", "ground", "deck", "plank"]:
		if nm.contains(k): return true
	return false

func _name(n: Node) -> String:
	var parts := PackedStringArray()
	var p := n
	for i in 3:
		if p == null or p == Game.main: break
		var s := String(p.name).get_slice("@", 0)
		if s != "": parts.insert(0, s)
		p = p.get_parent()
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).mesh.resource_name != "": parts.append((n as MeshInstance3D).mesh.resource_name)
	return "/".join(parts)

# ---------------------------------------------------------------- sampling
func _process(dt: float) -> void:
	if done or not is_inside_tree() or get_tree().paused: return
	t += dt
	if not settled:
		var busy := false
		var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
		if b != null and "done" in b and not b.done: busy = true
		var fix = get_parent().get_node_or_null("Clip231")
		if fix != null and fix.is_processing(): busy = true     # wait for the crowd grid fix
		if (busy and t < 240.0) or t < 14.0: return
		settled = true; _build_visual(); t = 0.0
		if shot != "" and shot_at != Vector3.INF: _shot_setup()
		if not tour.is_empty(): _next_spot()
		return
	if not tour.is_empty():
		tour_t += dt
		if tour_t >= TOUR_S: _next_spot()
		if done: return
	if shot != "" and not shot_busy:
		var cam := get_parent().get_node_or_null("Clip231Cam") as Camera3D
		if cam: cam.current = true
		shot_t += dt
		if shot_t >= SHOT_WAIT: _shot_take("no clipping near the spot in %.0f s" % SHOT_WAIT)
	acc += dt
	if acc >= SAMPLE:
		acc = 0.0
		_sample()
	if t >= secs: _report(); get_tree().quit()

## (left492, `--clip231-revisit`) each tour stop counts on its own and the drawn meshes are taken again before it,
## so a prop that crowd488 moved during one stop is where it now is at the next (`--clip231-tour=docks,docks`)
var revisit := OS.get_cmdline_user_args().has("--clip231-revisit")
var _visit_n := {}
func _visit_end() -> void:
	if tour_i >= 0 and tour_i < tour.size():
		var rows: Array = []
		for k in cells:
			var d: int = int(cells[k].n) - int(_visit_n.get(k, 0))
			if d > 0: rows.append([d, k])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		print("[clip231] visit %d (%s): %s" % [tour_i, tour[tour_i], ", ".join(rows.slice(0, 8).map(func(r): return "%s %d" % [r[1], r[0]]))])
	for k in cells: _visit_n[k] = int(cells[k].n)
	for b in vbodies: PhysicsServer3D.free_rid(b)
	vbodies.clear(); vnames.clear()
	if vspace.is_valid(): PhysicsServer3D.free_rid(vspace)
	_build_visual()

func _next_spot() -> void:
	if revisit and tour_i >= 0: _visit_end()
	tour_i += 1; tour_t = 0.0; last_pos.clear()
	if tour_i >= tour.size(): _report(); get_tree().quit(); return
	var L = Game.level
	var s: Array = L.debug_spots.get(tour[tour_i], [])
	if s.is_empty() or Game.player == null: _next_spot(); return
	Game.player.global_position = s[0] + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO
	if "respawn_pos" in Game.player: Game.player.respawn_pos = s[0]
	print("[clip231] tour: %s" % tour[tour_i])

func _area(p: Vector3) -> String:
	if not tour.is_empty() and tour_i >= 0 and tour_i < tour.size(): return tour[tour_i]
	var zs: Array = Game.level.zones if Game.level and "zones" in Game.level else []
	var best := "route"; var bd := 1e9
	for z in zs:
		var c: Vector2 = (z.rect as Rect2).get_center()
		var d := Vector2(p.x, p.z).distance_to(c)
		if d < bd: bd = d; best = String(z.id)
	return best

func _selftest() -> void:
	var vis := PhysicsServer3D.space_get_direct_state(vspace)
	var ok := 0
	for p in _selftest_at:
		shape_q.transform = Transform3D(Basis(), p); shape_q.exclude = []
		if vis.intersect_shape(shape_q, 1).size() > 0: ok += 1
	print("[clip231] self-test: %d of %d mesh vertices found by the visual query" % [ok, _selftest_at.size()])
	_selftest_at = []

func _sample() -> void:
	if not _selftest_at.is_empty(): _selftest()
	var list := _agents()
	var ex := _agent_rids(list)
	var world := get_viewport().world_3d.direct_space_state
	var vis := PhysicsServer3D.space_get_direct_state(vspace)
	var near_v := Game.player.global_position if Game.player else Vector3.ZERO
	var pts: Array = []   # for agent-vs-agent
	var sl_ids := _seated_ids()
	for a in list:
		var n: Node3D = a[0]
		var kind: String = a[1]
		if sl_ids.has(n.get_instance_id()): kind += ":seated"     # crowd488: sitting on a bench / leaning on a rail (sitlean373) touches it by design
		var p := n.global_position
		if p.distance_to(near_v) > 70.0: continue          # (only where the player can see them; the crowd freezes past ~70 m)
		var id := n.get_instance_id()
		var moving: bool = last_pos.has(id) and (last_pos[id] as Vector3).distance_to(p) > 0.05
		last_pos[id] = p
		samples[kind] = int(samples.get(kind, 0)) + 1
		if kind.begins_with("citizen"):
			var ar := _area(p)
			area_samples[ar] = int(area_samples.get(ar, 0)) + 1
		var sc: float = n.global_transform.basis.get_scale().y
		var hs: Array = [0.45, 1.05] if kind.begins_with("citizen") else ([0.0] if kind == "dodger" else [0.35, 0.7])
		var what := ""
		var coll := ""
		for h in hs:
			var c := p + Vector3(0, float(h) * sc, 0)
			shape_q.transform = Transform3D(Basis(), c); shape_q.exclude = []
			shape_q.collision_mask = 0xFFFFFFFF
			if what == "":
				for r in vis.intersect_shape(shape_q, 4):
					what = "mesh:" + String(vnames.get("%d:%d" % [(r.rid as RID).get_id(), int(r.shape)], "?")); break
			if coll == "":
				shape_q.exclude = ex
				for r in world.intersect_shape(shape_q, 4):
					var col: Object = r.collider
					if col == null or col == Game.player or col is Area3D: continue
					if col is CharacterBody3D or col is RigidBody3D: continue
					coll = "collider:" + _name(col as Node); break
		if _bones and kind.ends_with(":seated"): _bone_test(n, world, vis, ex)
		if B493 and what == "": what = _beacon_in(p)
		if what == "" and coll != "": what = coll   # (inside a collider but no visible mesh: an invisible blocker, reported apart)
		pts.append([p, kind, id])
		if what == "": continue
		if _why and kind.begins_with("citizen"): _why_line(n, kind, what, p)
		_hit(kind, what, p, moving)
	# agents inside each other (citizens and bots; Dodger flies)
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			var a: Array = pts[i]; var b: Array = pts[j]
			if a[1] == "dodger" or b[1] == "dodger": continue
			var d := Vector2((a[0] as Vector3).x - (b[0] as Vector3).x, (a[0] as Vector3).z - (b[0] as Vector3).z).length()
			if d < 0.45 and absf((a[0] as Vector3).y - (b[0] as Vector3).y) < 1.0:
				_hit(String(a[1]), "agent:" + String(b[1]), a[0], true)

## seat493 (`--clip231-bones`): a seated / leaning body's own pose against the prop it sits on. The knee and chest spheres
## above touch a bench by design (crowd488's ":seated"); here each skeleton bone (a joint, inside the body) is tested
## with a small sphere, so a hit is a body part really inside a seat, backrest, rail or anything else. Bones within
## 0.12 m of the floor under the person (feet on the ground) are left out.
var _bones := OS.get_cmdline_user_args().has("--clip231-bones")
var bone_samples := 0
var bone_hits := {}          # "bone|what" -> count
var bone_people := {}        # "what" -> people samples with any bone in it
var _bq: PhysicsShapeQueryParameters3D
func _bone_test(n: Node, world: PhysicsDirectSpaceState3D, vis: PhysicsDirectSpaceState3D, ex: Array) -> void:
	var sk: Skeleton3D = null
	for c in n.find_children("*", "Skeleton3D", true, false): sk = c; break
	if sk == null: return
	if _bq == null:
		_bq = PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.05; _bq.shape = sp
		_bq.collide_with_areas = false
	bone_samples += 1
	var floor_y := (n as Node3D).global_position.y
	var fr := world.intersect_ray(PhysicsRayQueryParameters3D.create((n as Node3D).global_position + Vector3(0, 0.3, 0), (n as Node3D).global_position + Vector3(0, -1.0, 0), 1, ex))
	if not fr.is_empty(): floor_y = (fr.position as Vector3).y
	var any := {}
	for i in sk.get_bone_count():
		var bp: Vector3 = sk.global_transform * sk.get_bone_global_pose(i).origin
		if bp.y < floor_y + 0.12: continue
		_bq.transform = Transform3D(Basis(), bp)
		var what := ""
		_bq.exclude = []; _bq.collision_mask = 0xFFFFFFFF
		for r in vis.intersect_shape(_bq, 4):
			what = "mesh:" + String(vnames.get("%d:%d" % [(r.rid as RID).get_id(), int(r.shape)], "?")); break
		if what != "":
			var ri := vis.get_rest_info(_bq)
			if not ri.is_empty(): what += " (floor)" if (ri.normal as Vector3).y > 0.7 else " (side %.2f m up)" % ((ri.point as Vector3).y - floor_y)
		if what == "":
			_bq.exclude = ex; _bq.collision_mask = 0xFFFFFFFF
			for r in world.intersect_shape(_bq, 4):
				var col: Object = r.collider
				if col == null or col == Game.player or col is Area3D or col is CharacterBody3D or col is RigidBody3D: continue
				what = "collider:" + _name(col as Node); break
		if what == "": continue
		var k := "%s|%s|%s|%s" % [_phase(n), sk.get_bone_name(i), what, _shape_of(what, bp)]
		bone_hits[k] = int(bone_hits.get(k, 0)) + 1
		any[what] = true
	for w in any: bone_people[w] = int(bone_people.get(w, 0)) + 1

## the sitlean373 phase (turn / in / on / out) and mode of the person this body belongs to
func _phase(n: Node) -> String:
	var cr := n.get_parent()
	var body := n
	while cr != null and not ("people" in cr): body = cr; cr = cr.get_parent()
	if cr == null: return "?"
	for q in cr.people:
		if q.node == body and q.has("sl"): return "%s:%s" % [q.sl.mode, q.sl.ph]
	return "-"

## a collider hit: the shape there (a bench's one box, or what)
func _shape_of(what: String, p: Vector3) -> String:
	if not what.begins_with("collider"): return ""
	var w := get_viewport().world_3d.direct_space_state
	_bq.transform = Transform3D(Basis(), p)
	for r in w.intersect_shape(_bq, 4):
		var co := r.collider as CollisionObject3D
		if co == null or co is CharacterBody3D or co is RigidBody3D: continue
		var ow := co.shape_find_owner(int(r.shape))
		var sh: Shape3D = co.shape_owner_get_shape(ow, 0) if ow >= 0 else null
		var on := co.shape_owner_get_owner(ow) as Node if ow >= 0 else null
		var d := sh.get_class() + ((" %s" % (sh as BoxShape3D).size.snapped(Vector3.ONE * 0.01)) if sh is BoxShape3D else "")
		return "%s %s" % [on.name if on else "?", d]
	return "?"

## crowd488: the panic crowd's people sitting or leaning on a prop (sitlean373), by their body's instance id (this sample only)
var _crowd_id := 0
func _seated_ids() -> Dictionary:
	var out := {}
	var cr = instance_from_id(_crowd_id) if _crowd_id != 0 else null
	if cr == null or not is_instance_valid(cr):
		cr = preload("res://scripts/level/use371/use371.gd").find_crowd(get_tree())
		if cr == null: return out
		_crowd_id = (cr as Node).get_instance_id()
	for q in cr.people:
		if q.has("sl") and is_instance_valid(q.node):
			for ch in (q.node as Node).get_children(): out[ch.get_instance_id()] = true
			out[(q.node as Node).get_instance_id()] = true
	return out

## crowd488 (`--clip231-why`): one line per citizen and state: role/state/anim, whether its grid cell is walkable
func _why_line(n: Node, kind: String, what: String, p: Vector3) -> void:
	var cr := n.get_parent()
	var body := n
	while cr != null and not ("people" in cr): body = cr; cr = cr.get_parent()
	if cr == null: return
	for q in cr.people:
		if q.node != body: continue
		var ly: Dictionary = cr.layers[q.layer]
		var w: int = cr._walk_at(ly, cr._cell(ly, q.pos))
		var k := "%d|%s|%s" % [n.get_instance_id(), q.state, q.anim]
		if _why_seen.has(k): return
		_why_seen[k] = true
		print("[clip231-why] t=%.1f %s in %s at %s role %s state %s anim %s react %s walk %d cover %s" % [t, kind, what, p.snapped(Vector3.ONE * 0.1), q.role, q.state, q.anim, q.get("react", ""), w, q.get("d364_cv", false)])
		return

func _hit(kind: String, what: String, p: Vector3, moving: bool) -> void:
	if shot != "" and shot_t > 3.0 and not shot_busy and p.distance_to(shot_at) < 2.5: _shot_take("%s in %s at %s" % [kind, what, p])
	var k := "%s|%s|%s" % [kind, what, "moving" if moving else "standing"]
	hits[k] = int(hits.get(k, 0)) + 1
	var ck := "%s|%d,%d,%d" % [_area(p), int(floor(p.x / 2.0)) * 2, int(floor(p.y)), int(floor(p.z / 2.0)) * 2]
	var c: Dictionary = cells.get(ck, { n = 0, kinds = {}, what = {} })
	c.n += 1
	c.kinds[kind] = int(c.kinds.get(kind, 0)) + 1
	c.what[what] = int(c.what.get(what, 0)) + 1
	cells[ck] = c

func _exit_tree() -> void:
	_report()

func _top(d: Dictionary, n: int) -> Array:
	var ks := d.keys()
	ks.sort_custom(func(a, b): return int(d[a]) > int(d[b]))
	return ks.slice(0, n)

func _report() -> void:
	if done: return
	done = true
	var tot := 0
	for k in hits: tot += int(hits[k])
	print("[clip231] %.0f s: samples %s, hits %d" % [t, samples, tot])
	var kc := {}      # "kind mesh|collider|agent" -> count
	for k in hits:
		var parts: PackedStringArray = String(k).split("|")
		var key := "%s %s" % [parts[0], parts[1].get_slice(":", 0)]
		kc[key] = int(kc.get(key, 0)) + int(hits[k])
	print("[clip231] by kind and what: %s" % JSON.stringify(kc, "", true))
	if _bones:
		var bp := 0
		for w in bone_people: bp += int(bone_people[w])
		print("[clip231] seated bones: %d seated samples, %d with a bone inside something; by what %s" % [bone_samples, bp, JSON.stringify(bone_people, "", true)])
		for k in _top(bone_hits, 80): print("[clip231] seated bone %s %d" % [k, bone_hits[k]])
	var by_kind := {}; var by_area := {}
	for k in hits:
		var kind: String = String(k).get_slice("|", 0)
		by_kind[kind] = int(by_kind.get(kind, 0)) + int(hits[k])
	for ck in cells:
		var ar: String = String(ck).get_slice("|", 0)
		by_area[ar] = int(by_area.get(ar, 0)) + int(cells[ck].n)
	print("[clip231] by kind: ", by_kind)
	var vis_k := {}
	for k in hits:
		var kind: String = String(k).get_slice("|", 0).get_slice(":", 0)
		var w: String = String(k).get_slice("|", 1).get_slice(":", 0)
		vis_k["%s %s %s" % [kind, w, String(k).get_slice("|", 2)]] = int(vis_k.get("%s %s %s" % [kind, w, String(k).get_slice("|", 2)], 0)) + int(hits[k])
	print("[clip231] summary: ", vis_k)
	print("[clip231] by area: ", by_area)
	print("[clip231] citizen samples by area: ", area_samples)
	for k in _top(hits, 18): print("[clip231] what %s %d" % [k, hits[k]])
	var cn := {}
	for ck in cells: cn[ck] = int(cells[ck].n)
	for ck in _top(cn, 24):
		var c: Dictionary = cells[ck]
		print("[clip231] spot %s n %d kinds %s what %s" % [ck, c.n, c.kinds, _top(c.what, 2)])
	for b in vbodies: PhysicsServer3D.free_rid(b)
	vbodies.clear()

## beacon493 (health493 #7, "Dodger inside WayBeacon0 at the start"): the goal beacons (wayfinding.gd) move with the
## goal and scale with Vesk's distance every frame: far from Vesk the shaft is up to 2.6x wide, next to him it is
## faded out and hidden. The visual space is a snapshot taken before each tour stop, while Vesk was still at the
## last stop, so it held the far, fat shaft over the junk_crash goal (-11, 2.4, 119.8), and Dodger, waiting by Vesk
## at the start, stood "inside" it for the whole stop. The beacons now stay out of the snapshot and are tested
## where they are drawn this frame (visible, shaft radius x scale, gem). `--no-beacon493`: the old snapshot.
var B493 := not OS.get_cmdline_user_args().has("--no-beacon493")
var _beacon_ids: Array = []
func _beacon_in(p: Vector3) -> String:
	if _beacon_ids.is_empty() and Game.main:
		for c in Game.main.get_children(): if String(c.name).begins_with("WayBeacon"): _beacon_ids.append(c.get_instance_id())
	for bid in _beacon_ids:
		var root := instance_from_id(bid) as Node3D
		if root == null or not root.is_visible_in_tree(): continue
		var o := root.global_position
		for c in root.get_children():
			var m := c as MeshInstance3D
			if m == null or not m.visible or m.mesh == null: continue
			var sc := m.global_transform.basis.get_scale()
			if m.mesh is CylinderMesh:
				var cm := m.mesh as CylinderMesh
				var y0 := m.global_position.y - cm.height * 0.5 * sc.y
				var rad := cm.bottom_radius * maxf(sc.x, sc.z)
				if p.y >= y0 and p.y <= y0 + cm.height * sc.y and Vector2(p.x - o.x, p.z - o.z).length() < rad: return "mesh:%s/shaft (live)" % root.name
			elif m.mesh is SphereMesh:
				if p.distance_to(m.global_position) < (m.mesh as SphereMesh).radius * maxf(sc.x, sc.y): return "mesh:%s/gem (live)" % root.name
	return ""
