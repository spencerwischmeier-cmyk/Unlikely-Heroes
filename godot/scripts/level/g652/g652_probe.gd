extends "res://scripts/level/clip231/clip231_probe.gd"
## `--g652-probe=<out.tsv>`: feet and hands of the townsfolk at their spots (life43, life48 and the crews), with everyone
## standing round them. Vesk is set down 7 m from each spot in turn for STOP s and, for every person within 13 m:
##   slide    cm a second a foot moves over the ground while it is down (toe within 2.5 cm of its standing height), read
##            from the finished pose (skeleton_updated: after life107's and anim349's layers), standing people only
##   sunk     share of the time a toe is more than 3 cm under its standing height
##   hand     share of the 10 Hz samples a hand (4.5 cm ball in the palm) or forearm (elbow to fingertips) is cut by a drawn
##            mesh; props that move with a person (broom, rod, can, bag) are left out and counted as `grip` instead:
##   grip     mean metres from the nearest palm to the tool someone is shown using
## Rows: area, spot kind, species, clip. Run with --fixed-fps 60 --liberate=all --no-bots --no-crowd498 (all on screen).
const STOP := 22.0
const SETTLE := 5.0
const TOE := {frog = 0.052, bird = 0.044, mole = 0.036, goat = 0.068}
var out := ""
var only := ""                 # `--g652-only=plaza|docks|terrace|gardens|junkyard`
var pts_ := {}                 # tool mesh -> its corners (each once)
var stops: Array = []          # [name, position]
var stop_i := -1
var st_t := 0.0
var ppl := {}                  # skeleton id -> record
var acc_ := {}                 # "area|kind|species|clip" -> sums
var what_ := {}                # "area|kind|what" -> samples
var hand_t := 0.0
var ready_t := 0.0
var L_: Node
var faces_ := {}

func _ready() -> void:
	super()
	process_priority = 190
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g652-probe="): out = a.get_slice("=", 1)
		if a.begins_with("--g652-only="): only = a.get_slice("=", 1)
	sphere.radius = 0.045
	L_ = get_parent()

func _plan() -> void:
	for g in L_.get_node("Life43").groups:
		if String(g.d.k) in ["flag", "snd"]: continue
		stops.append(["%s %s" % ["plaza" if g.d.zone == "plaza" else "docks", g.d.k], g.at])
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		var p := (n as Node3D).global_position
		var seen := false
		for s in stops: if (s[1] as Vector3).distance_to(p) < 9.0: seen = true
		if not seen: stops.append([_area2(p), p])
	if only != "": stops = stops.filter(func(s): return String(s[0]).begins_with(only))
	print("[g652] %d stops" % stops.size())

func _area2(p: Vector3) -> String:
	if p.y > 6.0: return "gardens"
	if p.z > 100.0: return "junkyard"
	if p.x < -50.0: return "terrace"
	if p.x > 45.0: return "docks"
	return "plaza"

func _process(dt: float) -> void:
	if done: return
	ready_t += dt
	preload("res://scripts/level/afk301/afk301.gd").last_input = preload("res://scripts/level/afk301/afk301.gd").now()
	if stop_i < 0:
		if ready_t < 45.0: return
		_plan(); _go_next(); return
	st_t += dt
	if st_t < SETTLE: return
	if st_t - dt < SETTLE: _people(); _near_meshes(stops[stop_i][1])
	hand_t += dt
	if hand_t >= 0.1: hand_t = 0.0; _hands()
	if st_t > SETTLE + STOP: _go_next()

func _go_next() -> void:
	for r in ppl.values(): if is_instance_valid(r.sk) and r.sk.skeleton_updated.is_connected(r.cb): r.sk.skeleton_updated.disconnect(r.cb)
	ppl.clear(); stop_i += 1; st_t = 0.0
	_save()
	if stop_i >= stops.size(): done = true; print("[g652] done"); get_tree().quit(); return
	var at: Vector3 = stops[stop_i][1]
	var pl: Node3D = Game.player
	var sp := pl.get_world_3d().direct_space_state
	var best := at + Vector3(0, 0.3, 7)
	for i in 12:                                      # open floor 7 m off
		var c := at + Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0)) * 7.0
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 2.2, 0), c - Vector3(0, 1.0, 0), 1))
		if not h.is_empty() and absf(h.position.y - at.y) < 0.3: best = h.position + Vector3(0, 0.1, 0); break
	pl.global_position = best; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
	if "respawn_pos" in pl: pl.respawn_pos = best
	Game.cam.yaw = atan2(at.x - best.x, at.z - best.z)

func _people() -> void:
	var at: Vector3 = stops[stop_i][1]
	for sk in L_.find_children("*", "Skeleton3D", true, false):
		var m: Node3D = sk.get_parent()
		while m != null and not String(m.scene_file_path).get_file().begins_with("cit_"): m = m.get_parent() as Node3D
		if m == null or not m.is_visible_in_tree() or m.global_position.distance_to(at) > 13.0: continue
		var h: Node3D = m.get_parent()
		var k := _owner(m)
		if h.has_meta("c77") and k != "life":
			var it = h.get_meta("c77").get("it")
			k += ":" + String(it.get("kind", "")) if it is Dictionary else ""
		if k == "life": k += ":" + String(h.get_parent().name).trim_prefix("Life_").rstrip("0123456789")
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		var r := {sk = sk, h = h, m = m, ap = ap, kind = k, sp = String(m.scene_file_path).get_file().get_basename().trim_prefix("cit_"), last = [], area = _area2(h.global_position), hp = h.global_position}
		r.cb = _upd.bind(r)
		sk.skeleton_updated.connect(r.cb)
		ppl[sk.get_instance_id()] = r

func _row(r: Dictionary) -> Dictionary:
	var c := String(r.ap.current_animation) if r.ap else ""
	var key := "%s\t%s\t%s\t%s" % [r.area, r.kind, r.sp, c]
	if not acc_.has(key): acc_[key] = {t = 0.0, down = 0.0, slide = 0.0, sunk = 0.0, n = 0, hand = 0, grip = 0.0, gn = 0, turn = 0.0, why = {}}
	return acc_[key]

func _upd(r: Dictionary) -> void:
	var sk: Skeleton3D = r.sk
	if not sk.is_visible_in_tree(): r.last = []; return
	var dt := get_process_delta_time()
	var fr := Engine.get_process_frames()
	if r.get("fr", -1) == fr: return
	r.fr = fr
	var hp: Vector3 = r.h.global_position
	var s: float = r.h.global_basis.get_scale().y
	var now: Array = []
	for b in ["LeftToeBase", "RightToeBase"]: now.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin)
	var v := Vector2(hp.x - r.hp.x, hp.z - r.hp.z).length() / dt
	r.hp = hp
	r.v = lerpf(r.get("v", 0.0), v, 0.2)
	# walkers belong to citlook496; the sweeper (0.28 m/s) counts
	if not (r.last as Array).is_empty() and r.v < 0.35 and r.kind != "life:kids":
		var a := _row(r)
		a.t += dt
		var ref: float = hp.y + TOE.get(r.sp, 0.05) * s
		var cl := String(r.ap.current_animation) if r.ap else ""
		if r.get("cl", "") != cl: r.cl = cl; r.cl_t = 0.0
		r.cl_t = float(r.get("cl_t", 0.0)) + dt
		var since: float = r.cl_t
		var turning := absf(angle_difference(r.get("yaw", r.h.global_rotation.y), r.h.global_rotation.y)) > 0.25 * dt
		for i in 2:
			if now[i].y < ref - 0.03 * s: a.sunk += dt * 0.5
			if now[i].y < ref + 0.025 * s:
				a.down += dt
				var d := Vector2(now[i].x - r.last[i].x, now[i].z - r.last[i].z).length()
				if d > 0.5: continue
				a.slide += d
				if turning: a.turn += d
				if r.kind == "crowd":
					var y := "blend" if since < 0.6 else "turn" if turning else "move" if r.v > 0.05 else "still"
					if r.h.global_position.distance_to(get_viewport().get_camera_3d().global_position) > 15.0: y += "+far"
					var q: Array = a.why.get(y, [0.0, 0.0]); q[0] += d; q[1] += dt; a.why[y] = q
	r.yaw = r.h.global_rotation.y
	r.last = now
	r.arm = []
	for b in ["Left", "Right"]:
		var e: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b + "ForeArm")).origin
		var w: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b + "Hand")).origin
		var d := (w - e).normalized()
		r.arm.append([e, w + d * 0.06 * s, w + d * 0.12 * s])

# ------------------------------------------------------------------ hands
var tools := {}        # holder id -> [MeshInstance3D]
func _near_meshes(at: Vector3) -> void:
	for b in vbodies: PhysicsServer3D.free_rid(b)
	vbodies.clear(); vnames.clear(); tools.clear()
	if not vspace.is_valid():
		vspace = PhysicsServer3D.space_create(); PhysicsServer3D.space_set_active(vspace, true)
	var st: Array = [L_]
	var box := AABB(at - Vector3(13, 3, 13), Vector3(26, 8, 26))
	var n_sh := 0
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n == Game.player or n.is_in_group("bots") or (n is Node3D and _is_citizen(n)): continue
		for c in n.get_children(): st.append(c)
		if not (n is MeshInstance3D or n is MultiMeshInstance3D) or not (n as Node3D).is_visible_in_tree(): continue
		var g := n as GeometryInstance3D
		var ab: AABB = g.global_transform * g.get_aabb()
		if not ab.intersects(box) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var mesh: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh if g.multimesh else null
		if mesh == null or _skip_mat(g, mesh): continue
		var owner_ := _holder(n)
		if owner_ != null:
			if not tools.has(owner_.get_instance_id()): tools[owner_.get_instance_id()] = []
			tools[owner_.get_instance_id()].append(n); continue
		var xfs: Array = []
		if g is MeshInstance3D: xfs = [g.global_transform]
		elif g.multimesh.instance_count <= 4000:
			var src = g.get_meta("use371_xfs", g.get_meta("xforms", g.get_meta("xfs", [])))
			for i in g.multimesh.instance_count: xfs.append(g.global_transform * (src[i] if i < src.size() else g.multimesh.get_instance_transform(i)))
		var sh: RID = faces_.get(mesh, RID())
		for xf: Transform3D in xfs:
			if absf(xf.basis.determinant()) < 1e-6 or not (xf * mesh.get_aabb()).intersects(box): continue
			if not sh.is_valid():
				var f := mesh.get_faces()
				if f.size() < 3: break
				sh = PhysicsServer3D.concave_polygon_shape_create(); PhysicsServer3D.shape_set_data(sh, {"faces": f, "backface_collision": true}); faces_[mesh] = sh
			var b := PhysicsServer3D.body_create(); PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_add_shape(b, sh, xf); PhysicsServer3D.body_set_space(b, vspace)
			vbodies.append(b); vnames[b.get_id()] = [_name(g), g if g is MeshInstance3D else null, xf]; n_sh += 1
	print("[g652] stop %d/%d %s %s: %d people, %d pieces" % [stop_i, stops.size(), stops[stop_i][0], at.snapped(Vector3.ONE * 0.1), ppl.size(), n_sh])

## the person a mesh hangs on (their tool), or null
func _holder(n: Node) -> Node:
	for r in ppl.values(): if r.h.is_ancestor_of(n): return r.h
	return null

func _hands() -> void:
	# props that moved (awning, hoist, crates) are put where they are now
	for b: RID in vbodies:
		var e: Array = vnames[b.get_id()]
		if e[1] != null and is_instance_valid(e[1]) and e[1].is_inside_tree() and e[1].global_transform != e[2]:
			e[2] = e[1].global_transform
			PhysicsServer3D.body_set_shape_transform(b, 0, e[2])
	var vis := PhysicsServer3D.space_get_direct_state(vspace)
	for r in ppl.values():
		if not is_instance_valid(r.sk) or not r.sk.is_visible_in_tree() or not r.has("arm") or r.v > 0.35: continue
		var a := _row(r)
		a.n += 1
		var hit := ""
		for h in r.arm:
			shape_q.transform = Transform3D(Basis(), h[1])
			for q in vis.intersect_shape(shape_q, 1): hit = vnames[(q.rid as RID).get_id()][0]
			if hit == "":
				var q := vis.intersect_ray(PhysicsRayQueryParameters3D.create(h[0], h[2]))
				if not q.is_empty(): hit = vnames[(q.rid as RID).get_id()][0]
		if hit != "":
			a.hand += 1
			var k := "%s\t%s\t%s\t%s @%s" % [r.area, r.kind, r.sp, hit, r.h.global_position.snapped(Vector3.ONE * 0.1)]
			what_[k] = int(what_.get(k, 0)) + 1
		var tl: Array = tools.get(r.h.get_instance_id(), [])
		if not tl.is_empty():
			var best := 9.0
			for m in tl:
				if not is_instance_valid(m): continue
				var me: Mesh = (m as MeshInstance3D).mesh
				if not pts_.has(me):
					var seen := {}
					for f in me.get_faces(): seen[f.snapped(Vector3.ONE * 0.03)] = true
					pts_[me] = seen.keys()
				for f: Vector3 in pts_[me]:
					var w: Vector3 = m.global_transform * f
					for h in r.arm: best = minf(best, w.distance_to(h[1]))
			a.grip += best; a.gn += 1

func _save() -> void:
	var o := "area\tkind\tspecies\tclip\tsecs\tslide_cm_s\tturn_share\tsunk_pct\thand_pct\tgrip_m\n"
	var ks := acc_.keys(); ks.sort()
	for k in ks:
		var a: Dictionary = acc_[k]
		o += "%s\t%.1f\t%.1f\t%.2f\t%.0f\t%.1f\t%s\n" % [k, a.t, 100.0 * a.slide / maxf(a.down, 0.05), a.turn / maxf(a.slide, 0.001), 100.0 * a.sunk / maxf(a.t, 0.01), 100.0 * a.hand / maxi(a.n, 1), "%.2f" % (a.grip / a.gn) if a.gn > 0 else "-"]
	o += "\n# crowd: cm slid and cm/s by cause (blend = 0.6 s after a clip change, turn, move = the body is carried along, still), +far = over 15 m from the camera\n"
	for k in ks:
		for y in acc_[k].why: o += "%s\t%s\t%.0f cm\t%.1f cm/s\t%.1f s\n" % [k, y, 100.0 * acc_[k].why[y][0], 100.0 * acc_[k].why[y][0] / maxf(acc_[k].why[y][1], 0.01), acc_[k].why[y][1]]
	o += "\n# hands in\n"
	ks = what_.keys(); ks.sort_custom(func(x, y): return what_[x] > what_[y])
	for k in ks: o += "%d\t%s\n" % [what_[k], k]
	var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(o)
