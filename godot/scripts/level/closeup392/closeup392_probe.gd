extends Node
## closeup392 probe (`--closeup392-probe=<file.tsv>`): Vesk is walked up to people one at a time and stands 1.6 m in front
## of them, facing them, with the gameplay camera behind him, for HOLD seconds. Every skinned person in the level is found
## (crowd.gd people, life43/48/70 "ambient_citizens", and any other skeleton that is not Vesk, Dodger or a bot); up to
## PER people of each type in each area are visited. What it measures while Vesk stands there:
##   still    the most any bone moved (mm, relative to the body's root) over the hold: a body that never breathes or shifts
##   gaze     the head's angle to Vesk at the start and the end (deg): whether the head turns to him (Vesk in front, < 60 deg
##            off the body's forward, as life107 has it)
##   hand     the hands' nearest distance to the spine (hips -> neck) in metres: under HAND_IN a hand is inside the torso
##   others   the nearest other person's root (m): under 0.38 two people stand inside each other
##   prop     a 0.18 m capsule at the person's middle overlaps a solid thing (not a floor, not people)
##   lod      the person's meshes' lod_bias / visibility range end (a mesh that would swap or vanish close up)
##   gaze_med / on30   the head's angle off Vesk through the hold (median) and the share of the hold within 30 deg of him
##   moved / pushed    how far the person walked in the hold, and how far Vesk was put off his spot (set down inside a
##            blocker such as a stall's walk-block box, or off a ledge): rows with Vesk pushed > 0.6 m make no gaze claim
## Body forward is the face bone at rest (`headfront`; the citizens' feet splay 17-64 deg); the head's direction is that
## forward carried by the Head bone (the goat's face bone sits mostly above the head, so it is not read directly).
## The probe drives Vesk as a player would, so afk301 never counts it as idle.
## Options: `--closeup392-per=N` (6), `--closeup392-hold=S` (3.0), `--closeup392-tag=<label>` (the run's state: panic /
## freed), `--closeup392-only=x,z` (just the people within 3 m of there, with a frame trace). Rows are written as it goes;
## it quits when done.

const HOLD_D := 1.6
const HAND_IN := 0.06
var out := "/tmp/closeup392.tsv"
var per := 6
var hold := 3.0
var tag := "run"
var rows: PackedStringArray = []
var picks: Array = []
var skipped := {}
var only := Vector3.INF            # `--closeup392-only=x,z`: just the people within 3 m of there (with a frame-by-frame trace)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--closeup392-probe="): out = a.substr(19)
		elif a.begins_with("--closeup392-per="): per = int(a.substr(17))
		elif a.begins_with("--closeup392-hold="): hold = float(a.substr(18))
		elif a.begins_with("--closeup392-tag="): tag = a.substr(17)
		elif a.begins_with("--closeup392-only="):
			var v := a.substr(18).split(","); only = Vector3(float(v[0]), 0, float(v[1]))
	rows.append("tag\ttype\tarea\tname\tscale\tstill_mm\tgaze0\tgaze1\tfront\thand\tothers\tprop\tlod\tflags\tclip\tl107\tlook\tx,y,z\taxis\tgaze_med\tmoved\tpushed\ton30")
	_run.call_deferred()

func _wait(s: float) -> bool:
	var t := 0.0
	while t < s:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
		t += get_process_delta_time()
		# this drives Vesk about as a player would: not an idle player (afk301 would hush the crowd's interest after 45 s)
		preload("res://scripts/level/afk301/afk301.gd").last_input = preload("res://scripts/level/afk301/afk301.gd").now()
	return true

func _run() -> void:
	if not await _wait(45.0): return
	_collect()
	print("[closeup392] %d people to visit" % picks.size())
	var pl = Game.player
	for e in picks:
		if not is_instance_valid(e.n) or not is_instance_valid(e.sk) or not (e.n as Node3D).is_inside_tree(): continue   # (a respawn freed them)
		var n: Node3D = e.n
		var sk: Skeleton3D = e.sk
		if not n.is_visible_in_tree():        # life48 people sleep hidden while Vesk is far: walk up first
			pl.global_position = n.global_position + _fwd(n) * 3.0 + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
			if not await _wait(1.0): return
			if not is_instance_valid(n) or not is_instance_valid(sk): continue
			if not n.is_visible_in_tree():
				var hk := "hidden %s (%s)" % [e.type, _hider(n)]
				skipped[hk] = int(skipped.get(hk, 0)) + 1; continue
		# stand in front of them (where their hips face), facing them
		var b0 := _bones(sk)
		var fw := _hip_fwd(sk, b0, n)
		var at: Vector3 = n.global_position + fw * HOLD_D
		pl.global_position = at + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		var to := n.global_position - at
		Game.cam.yaw = atan2(to.x, to.z); pl.face_yaw = Game.cam.yaw     # looking at them (camera forward() = (sin yaw, 0, cos yaw))
		if not await _wait(0.8): return       # settle (the crowd sees him arrive)
		if not is_instance_valid(sk) or not is_instance_valid(n): continue
		var b := _bones(sk)
		# the final pose (after life107's and the other modifiers) is only readable as the skeleton updates (anim349)
		_m = {sk = sk, b = b, n = n, base = [], mv = 0.0, hand = 9.0, g0 = -1.0, g1 = -1.0, k = 0, gs = [], p0 = n.global_position}
		sk.skeleton_updated.connect(_on_upd)
		if not await _wait(hold): return
		if is_instance_valid(sk) and sk.skeleton_updated.is_connected(_on_upd): sk.skeleton_updated.disconnect(_on_upd)
		if not is_instance_valid(sk) or not is_instance_valid(n): continue
		var mv: float = _m.mv; var hand: float = _m.hand; var g0: float = _m.g0; var g1: float = _m.g1
		var pushed := Vector2(pl.global_position.x - at.x, pl.global_position.z - at.z).length()   # Vesk set down inside a blocker is put out of it
		var front := absf(rad_to_deg(_hip_fwd(sk, b, n).signed_angle_to((pl.global_position - n.global_position) * Vector3(1, 0, 1), Vector3.UP))) < 60.0
		var oth := _others(n)
		var prop := _prop(n)
		var lod := _lod(n)
		var flags := []
		if _m.k < 3:          # never updated while he stood there
			skipped["no update " + str(e.type)] = int(skipped.get("no update " + str(e.type), 0)) + 1; continue
		if mv * 1000.0 < 4.0: flags.append("STILL")
		# NO_GAZE: someone standing (moved under 0.5 m) with Vesk in front whose head stayed off him through the hold (median)
		var gs: Array = _m.gs; gs.sort()
		var gmed: float = gs[gs.size() / 2] if not gs.is_empty() else g1
		var on30 := 0
		for g in gs: if g < 30.0: on30 += 1
		var share: float = float(on30) / maxf(gs.size(), 1)          # the share of the hold the face was within 30 deg of him
		var moved: float = (n.global_position - (_m.p0 as Vector3)).length()
		if pushed > 0.6: flags.append("VESK_PUSHED")
		if front and moved < 0.5 and pushed <= 0.6 and gmed > 25.0 and gmed >= g0 - 5.0: flags.append("NO_GAZE")
		if hand < HAND_IN: flags.append("HAND_IN")
		if oth < 0.38: flags.append("INSIDE_PERSON")
		if prop != "": flags.append("IN_PROP")
		if lod != "": flags.append("LOD")
		var why := _why(n)
		rows.append("%s\t%s\t%s\t%s\t%.2f\t%.1f\t%.0f\t%.0f\t%s\t%.3f\t%.2f\t%s\t%s\t%s\t%s\t%s\t%s\t%.1f,%.1f,%.1f\t%s\t%.0f\t%.2f\t%.2f\t%.2f" % [tag, e.type, e.area, n.name, n.global_transform.basis.get_scale().x,
			mv * 1000.0, g0, g1, "F" if front else "-", hand, oth, prop, lod, ",".join(flags), why[0], why[1], why[2], n.global_position.x, n.global_position.y, n.global_position.z, _axis(sk, n), gmed, moved, pushed, share])
		_write()
	_write()
	print("[closeup392] done, %d rows -> %s" % [rows.size() - 1, out])
	get_tree().quit()

var _m := {}
func _on_upd() -> void:
	var sk: Skeleton3D = _m.sk
	var cur := _pose(sk, _m.b)
	if (_m.base as Array).is_empty(): _m.base = cur; _m.g0 = _gaze(sk, _m.b, _m.n)
	for i in cur.size(): _m.mv = maxf(_m.mv, (cur[i] as Vector3).distance_to(_m.base[i]))
	_m.hand = minf(_m.hand, _hand(sk, _m.b))
	_m.g1 = _gaze(sk, _m.b, _m.n)
	if _m.k >= 15 and _m.g1 >= 0.0: (_m.gs as Array).append(_m.g1)     # the gaze through the hold (after the first moment)
	_m.k += 1
	if only != Vector3.INF and _m.k % 10 == 1: _trace(sk, _m.b, _m.n)

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n#skipped\t" + str(skipped) + "\n")

# ---------------------------------------------------------------- who is there
func _collect() -> void:
	var seen := {}
	var all: Array = []
	var crowd = Game.level.get_node_or_null("Panic/Crowd") if Game.level else null
	if crowd and "people" in crowd:
		for p in crowd.people:
			if not is_instance_valid(p.node): continue
			var t := "crowd:" + str(p.role)
			if p.has("sl") or p.get("u371_on", false): t += "+use"
			all.append([p.node, t]); seen[p.node.get_instance_id()] = true
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		if not n is Node3D or seen.has(n.get_instance_id()): continue
		var c: Dictionary = n.get_meta("c77", {})
		var k := str((c.get("it", {}) as Dictionary).get("kind", "")) if c.get("it") is Dictionary else ""
		all.append([n, "ambient:%s%s" % [c.get("src", "?"), (":" + k) if k != "" else ""]]); seen[n.get_instance_id()] = true
	# any other skinned body that is not Vesk, Dodger or a bot
	var skip := [Game.player]
	for g in ["bots", "boss"]: skip.append_array(get_tree().get_nodes_in_group(g))
	var dg = Game.main.get_node_or_null("Dodger") if Game.main else null
	if dg: skip.append(dg)
	for sk in Game.level.find_children("*", "Skeleton3D", true, false):
		var top := _person_root(sk as Node3D)
		if top == null or seen.has(top.get_instance_id()): continue
		var bad := false
		for s in skip:
			if s != null and is_instance_valid(s) and (s == top or (s as Node).is_ancestor_of(top)): bad = true; break
		if bad or _under_seen(top, seen): continue
		seen[top.get_instance_id()] = true
		all.append([top, "other:" + _label(top)])
	# up to `per` of each type in each area, spread out
	var lib = Game.main.get_node_or_null("Liberation") if Game.main else null
	var count := {}
	all.shuffle()
	for x in all:
		var n: Node3D = x[0]
		if not n.is_inside_tree(): continue
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0] if not n.find_children("*", "Skeleton3D", true, false).is_empty() else null
		if sk == null or sk.find_bone("Head") < 0: continue
		if only != Vector3.INF and Vector2(n.global_position.x - only.x, n.global_position.z - only.z).length() > 3.0: continue
		var a: String = lib.area_at(n.global_position) if lib and lib.has_method("area_at") else ""
		var k: String = "%s|%s" % [x[1], a]
		if int(count.get(k, 0)) >= per: continue
		count[k] = int(count.get(k, 0)) + 1
		picks.append({n = n, sk = sk, type = x[1], area = a})

func _person_root(sk: Node3D) -> Node3D:
	# the node just under a container that holds many people (Crowd, Life_*, a spot group ...): walk up while the parent holds
	# only this body
	var n: Node3D = sk
	while n.get_parent() is Node3D and n.get_parent() != Game.level and (n.get_parent() as Node).get_child_count() <= 3:
		n = n.get_parent()
	return n

func _under_seen(n: Node, seen: Dictionary) -> bool:
	var p := n
	while p != null:
		if seen.has(p.get_instance_id()): return true
		p = p.get_parent()
	return false

func _label(n: Node) -> String:
	var p := n.get_parent()
	var s := str(n.name)
	for i in 3:
		if p == null or p == Game.level: break
		s = str(p.name) + "/" + s; p = p.get_parent()
	return s.replace("\t", " ").left(60)

# ---------------------------------------------------------------- measures
## where the hips face (the model's +Z carried by the hips bone from its rest pose), flat
func _hip_fwd(sk: Skeleton3D, b: Dictionary, n: Node3D) -> Vector3:
	if not b.has("Hips"): return _fwd(n)
	var hi: int = b.Hips
	var f := (sk.global_transform.basis * sk.get_bone_global_pose(hi).basis * (sk.get_bone_global_rest(hi).basis.inverse() * _rig_fwd(sk)))
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else _fwd(n)

## the rig's forward in skeleton space: the way the face points at rest
func _rig_fwd(sk: Skeleton3D) -> Vector3:
	var hp := sk.get_bone_global_rest(maxi(sk.find_bone("Hips"), 0)).origin
	var hd := sk.get_bone_global_rest(maxi(sk.find_bone("Head"), 0)).origin
	var up := (hd - hp).normalized()
	var fb := sk.find_bone("headfront")      # the face at rest (the citizens' feet splay 17-64 deg, so not the toes)
	var fw := Vector3(0, 0, 1)
	if fb >= 0: fw = sk.get_bone_global_rest(fb).origin - hd
	fw -= up * fw.dot(up)
	return fw.normalized() if fw.length() > 0.001 else Vector3(0, 0, 1)

## how far the rig's own forward (the feet) is turned from its holder's +Z, the axis life107 aims the gaze in (degrees)
func _axis(sk: Skeleton3D, n: Node3D) -> String:
	var a := sk.global_transform.basis * _rig_fwd(sk); a.y = 0.0
	var fb := sk.find_bone("headfront"); var hb := sk.find_bone("Head")
	var f2 := ""
	if fb >= 0 and hb >= 0:       # and the face at rest
		var c := sk.global_transform.basis * (sk.get_bone_global_rest(fb).origin - sk.get_bone_global_rest(hb).origin); c.y = 0.0
		var z2 := n.global_transform.basis.z; z2.y = 0.0
		if c.length() > 0.001 and z2.length() > 0.01: f2 = "/face %.0f" % rad_to_deg(z2.signed_angle_to(c, Vector3.UP))
	return "feet %.0f%s" % [_axis_f(a, n), f2]

func _axis_f(a: Vector3, n: Node3D) -> float:
	var z := n.global_transform.basis.z; z.y = 0.0
	if a.length() < 0.01 or z.length() < 0.01: return 0.0
	return rad_to_deg(z.signed_angle_to(a, Vector3.UP))

## `--closeup392-only` trace: the person's frames in world yaw (deg): holder +Z, hips, face, the layer's forward, and Vesk
func _trace(sk: Skeleton3D, b: Dictionary, n: Node3D) -> void:
	var yw := func(v: Vector3) -> float: return rad_to_deg(atan2(v.x, v.z))
	var hp := sk.global_transform * sk.get_bone_global_pose(b.Head).origin
	var hr := sk.get_bone_global_rest(b.Head).basis
	var face: Vector3 = sk.global_transform.basis * sk.get_bone_global_pose(b.Head).basis * (hr.inverse() * _rig_fwd(sk))
	var m = sk.get_node_or_null("L107")
	var mf: Vector3 = (sk.global_transform.basis * m.fwd) if m else Vector3.ZERO
	var hfb := sk.find_bone("headfront")
	var hfy := 999.0
	if hfb >= 0: hfy = yw.call(sk.global_transform.basis * (sk.get_bone_global_pose(hfb).origin - sk.get_bone_global_pose(b.Head).origin))
	print("[closeup392] trace hf %.0f" % hfy)
	print("[closeup392] trace %s holder %.0f hips %.0f face %.0f layer %.0f vesk %.0f gaze_yaw %.2f clip %s gaze %.0f face_up %.2f skel %s" % [n.name, yw.call(n.global_transform.basis.z),
		yw.call(_hip_fwd(sk, b, n)), yw.call(face), yw.call(mf), yw.call(Game.player.global_position - hp), m.gaze_yaw if m else 0.0, _why(n)[0], _gaze(sk, b, n), face.normalized().y, sk.global_transform.basis.get_euler()])

## the nearest hidden node above a hidden person (who hid them)
func _hider(n: Node) -> String:
	var x: Node = n
	var top := ""
	while x != null and x is Node3D:
		if not (x as Node3D).visible: top = str(x.name) + "@" + str(x.get_parent().name if x.get_parent() else "")
		x = x.get_parent()
	return top

func _fwd(n: Node3D) -> Vector3:
	var z := n.global_transform.basis.z
	z.y = 0.0
	return z.normalized() if z.length() > 0.01 else Vector3.FORWARD

func _bones(sk: Skeleton3D) -> Dictionary:
	var b := {}
	for nm in ["Hips", "Spine", "Spine01", "Spine02", "neck", "Neck", "Head", "LeftHand", "RightHand", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm"]:
		var i := sk.find_bone(nm)
		if i >= 0: b[nm] = i
	b.all = []
	for i in sk.get_bone_count(): (b.all as Array).append(i)
	return b

## every bone's position relative to the hips, in metres in the person's own frame (walking away is not motion)
func _pose(sk: Skeleton3D, b: Dictionary) -> Array:
	var hi: int = b.get("Hips", 0)
	var xf := sk.global_transform
	var rot := xf.basis.orthonormalized().inverse()
	var root := xf * sk.get_bone_global_pose(hi).origin
	var r := []
	for i in b.all: r.append(rot * ((xf * sk.get_bone_global_pose(i).origin) - root))
	return r

## the head's angle to Vesk (deg). The head's own forward is the body's forward carried by the head bone from its rest pose.
func _gaze(sk: Skeleton3D, b: Dictionary, n: Node3D) -> float:
	if not b.has("Head"): return -1.0
	var hi: int = b.Head
	var rest := sk.get_bone_global_rest(hi).basis
	var fwd_in_head := rest.inverse() * _rig_fwd(sk)
	var hb := sk.global_transform.basis * sk.get_bone_global_pose(hi).basis
	var hf := (hb * fwd_in_head).normalized()
	var hp := sk.global_transform * sk.get_bone_global_pose(hi).origin

	var to: Vector3 = (Game.player.global_position + Vector3(0, 1.4, 0) - hp)
	hf.y = 0.0; to.y = 0.0
	if hf.length() < 0.01 or to.length() < 0.01: return -1.0
	return rad_to_deg(hf.normalized().angle_to(to.normalized()))

## the hands' nearest distance to the spine line (m, world)
func _hand(sk: Skeleton3D, b: Dictionary) -> float:
	var top := "Neck" if b.has("Neck") else ("neck" if b.has("neck") else "Head")
	if not b.has("Hips") or not b.has(top): return 9.0
	var a := sk.global_transform * sk.get_bone_global_pose(b.Hips).origin
	var c := sk.global_transform * sk.get_bone_global_pose(b[top]).origin
	var best := 9.0
	for h in ["LeftHand", "RightHand"]:
		if not b.has(h): continue
		var p := sk.global_transform * sk.get_bone_global_pose(b[h]).origin
		best = minf(best, p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, c)))
	return best

func _others(n: Node3D) -> float:
	var best := 99.0
	for x in picks_all():
		if x == n or not is_instance_valid(x) or not (x as Node3D).is_visible_in_tree(): continue
		var d := Vector2((x as Node3D).global_position.x - n.global_position.x, (x as Node3D).global_position.z - n.global_position.z).length()
		if absf((x as Node3D).global_position.y - n.global_position.y) < 1.0: best = minf(best, d)
	return best

var _all_cache: Array = []
func picks_all() -> Array:
	if _all_cache.is_empty():
		var crowd = Game.level.get_node_or_null("Panic/Crowd") if Game.level else null
		if crowd and "people" in crowd:
			for p in crowd.people: _all_cache.append(p.node)
		_all_cache.append_array(get_tree().get_nodes_in_group("ambient_citizens"))
	return _all_cache

## a capsule at the person's middle overlaps something solid (layer 1, not the floor under them)
func _prop(n: Node3D) -> String:
	var cap := CapsuleShape3D.new(); cap.radius = 0.18; cap.height = 0.9
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap; q.collision_mask = 1
	q.transform = Transform3D(Basis(), n.global_position + Vector3(0, 0.85, 0))
	if Game.player is CollisionObject3D: q.exclude = [(Game.player as CollisionObject3D).get_rid()]
	var ss := n.get_world_3d().direct_space_state
	var hits := ss.intersect_shape(q, 4)
	for h in hits:
		var c = h.get("collider")
		if c == null: continue
		# how deep: the smallest radius that still touches it
		var rr := 0.18
		while rr > 0.02:
			cap.radius = rr - 0.02
			if ss.intersect_shape(q, 1).is_empty(): break
			rr -= 0.02
		var what := ""
		if only != Vector3.INF:      # (trace: what that body is)
			var co := c as Node
			for ch in co.get_children():
				if ch is CollisionShape3D and (ch as CollisionShape3D).shape:
					var sh: Shape3D = (ch as CollisionShape3D).shape
					what += " %s%s at %s" % [sh.get_class(), str(sh.size) if sh is BoxShape3D else "", str((ch as Node3D).global_position)]
			what = " parent %s%s" % [co.get_parent().name if co.get_parent() else "-", what]
			what += " | drawn here: " + _drawn_at(n.global_position + Vector3(0, 0.85, 0), n)
		# fix-back (beta 53): a market prop's collider is its whole box (a stall's walk-block box takes in the keeper's
		# spot behind the counter); what counts is whether the DRAWN prop is in the body
		var cp = (c as Node).get_parent()
		if cp != null and String(cp.name) == "MarketBuildUp":
			var dc := _drawn_clear(n.global_position, cp)
			if dc >= 0.18: continue
			what += " drawn %.2f" % dc
		return "%s d%.2f%s" % [str((c as Node).name).left(30), 0.18 - rr, what]
	return ""

## why: the clip playing, life107's pose layer on this person (on / off / none / cap), and where its gaze points
func _why(n: Node3D) -> Array:
	var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
	var clip := str(ap.current_animation) if ap else "-"
	var l107 = Game.level.get_node_or_null("Life107") if Game.level else null
	if l107 == null: return [clip, "none", "-"]
	for r in l107.rigs:
		if r.n != n: continue
		var m = r.mod
		var st := "none" if m == null else ("on" if m.active else "off")
		var look := "vesk" if (r.gv and (r.gw as Vector3).distance_to(Game.player.global_position + Vector3(0, 1.2, 0)) < 1.5) else ("about" if r.gn else "ahead")
		return [clip, st, look]
	return [clip, "norig", "-"]

func _lod(n: Node3D) -> String:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as GeometryInstance3D
		if g.visibility_range_end > 0.0 and g.visibility_range_end < 6.0: return "vis_end %.1f" % g.visibility_range_end
		if g.lod_bias < 0.5: return "lod_bias %.2f" % g.lod_bias
	return ""

## (trace) visible meshes, not people, whose box holds the point: is anything drawn where the person stands
func _drawn_at(p: Vector3, who: Node) -> String:
	var hits := []
	for mi in get_tree().current_scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or who.is_ancestor_of(m) or m.get_parent() is Skeleton3D: continue
		var bb: AABB = m.global_transform * m.get_aabb()
		if bb.grow(0.1).has_point(p) and bb.size.length() < 12.0: hits.append("%s(%s %.1fx%.1fx%.1f)" % [m.name, m.get_parent().name, bb.size.x, bb.size.y, bb.size.z])
	return ", ".join(hits.slice(0, 6)) if not hits.is_empty() else "nothing"

## the drawn market props' nearest surface (knee to head height) to a body's axis at p, m (their multimesh instances
## carry their transforms in meta "xforms"; the meshes' surface points are sampled once)
var _pts_cache := {}
func _drawn_clear(p: Vector3, root: Node) -> float:
	var best := 99.0
	for mm in root.get_children():
		if not (mm is MultiMeshInstance3D) or not mm.has_meta("xforms") or (mm as MultiMeshInstance3D).multimesh == null: continue
		var mesh: Mesh = (mm as MultiMeshInstance3D).multimesh.mesh
		if mesh == null: continue
		if not _pts_cache.has(mesh): _pts_cache[mesh] = _sample(mesh)
		var pts: PackedVector3Array = _pts_cache[mesh]
		for xf: Transform3D in mm.get_meta("xforms"):
			if Vector2(xf.origin.x - p.x, xf.origin.z - p.z).length() > 4.0: continue
			for q in pts:
				var w := xf * q
				if w.y - p.y < 0.25 or w.y - p.y > 1.6: continue
				best = minf(best, Vector2(w.x - p.x, w.z - p.z).length())
	return best

func _sample(mesh: Mesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	for si in mesh.get_surface_count():
		var arr = mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		var n: int = idx.size() if idx != null and idx.size() > 0 else v.size()
		for i in range(0, n, 3):
			var a: Vector3 = v[idx[i] if idx else i]; var b: Vector3 = v[idx[i + 1] if idx else i + 1]; var c: Vector3 = v[idx[i + 2] if idx else i + 2]
			for u in 5:
				for w in 5 - u: out.append(a + (b - a) * (u / 4.0) + (c - a) * (w / 4.0))
	return out
