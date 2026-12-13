extends Node
## anim349: animation problem logger for everyone but Vesk. `--anim349-log=<dir>/<tag>` (works under story-auto, roam,
## enemy tests). Optional: `--anim349-pause=<s>` opens and closes the pause menu every <s> seconds (1.5 s held),
## `--anim349-reload=<s>` quits to the title once at <s> and continues (the logger lives on the scene root),
## `--anim349-secs=<s>` quits after <s>, `--anim349-near=<m>` (default 40) sampling range from the camera.
##
## Skeletal characters (every AnimationPlayer not on Vesk: citizens of every system, side job people, cutscene actors):
##   SNAP     a bone moved more than SNAP_MS m/s for one frame (skeleton space, so turning the body doesn't count):
##            a clip change with no blend, a seek, a pose jump. Logged with the clip before / after.
##   POP      a SNAP in the frame the character came back on screen (off-screen animation that caught up at once).
##   TPOSE    90 % of the bones sat at their rest pose (the bind / T pose) for 0.15 s while shown.
##   RESTART  the same clip jumped back to its start from mid-clip (play() re-starting it); RESTART_LOOP when it does so
##            more than once a second.
##   FROZEN   shown, game running, the clip stood still for 1 s (not playing, speed 0, or position stuck): after a pause or
##            reload, or a clip that ended and held its last frame. FROZEN_MOVING when the body travelled meanwhile.
##   SLIDE    a planted foot (within 3 cm of its lowest point of the last 1.5 s) moved over the floor faster than 0.35 m/s for
##            0.5 s while walking; GLIDE when the body travelled over 0.6 m/s in a clip with no steps (idle, look, wave...).
## Procedural characters (bots, the Crane Bot, Dodger's drone, Gizmart actors):
##   SNAP     the model jumped against its body by over 35 degrees or 0.35 m in one frame
##   TELEPORT the body jumped over 2.5 m in one frame while shown within range
## Writes <tag>.events.tsv and <tag>.summary.txt (per character type: tracked count, seconds sampled, each kind's count,
## the planted-foot slide speed and walk minutes).

const SNAP_MS := 7.0
const NEAR := 40.0
const STEPLESS := ["idle", "look", "wave", "shout", "cower"]
const WALKS := ["run", "run2", "sneak", "carry"]

var out := ""
var near := NEAR
var secs_cap := 0.0
var pause_every := 0.0
var reload_at := 0.0
var reloaded := false
var t := 0.0
var t_pause := 0.0
var f_ev: FileAccess
var skel := {}        # AnimationPlayer -> state
var proc := {}        # body Node3D -> state
var stats := {}       # type -> { n, secs, kinds{}, slide_sum, slide_n, walk_s }
var scan_t := 0.0
var paused_until := 0.0
var started := false
var trace_clip := ""
var trace_bone := "Spine01"
var trace_id := ""
var trace_n := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100000
	if started: return
	started = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anim349-log="): out = a.substr(14)
		if a.begins_with("--anim349-secs="): secs_cap = a.substr(15).to_float()
		if a.begins_with("--anim349-pause="): pause_every = a.substr(16).to_float()
		if a.begins_with("--anim349-reload="): reload_at = a.substr(17).to_float()
		if a.begins_with("--anim349-near="): near = a.substr(15).to_float()
		if a.begins_with("--anim349-trace="): trace_clip = a.substr(16).get_slice(":", 0); trace_bone = a.substr(16).get_slice(":", 1)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	f_ev = FileAccess.open(out + ".events.tsv", FileAccess.WRITE)
	f_ev.store_line("t\tkind\ttype\tid\tclip_from\tclip_to\tvalue\ton_screen\tdist")
	(func(): reparent(get_tree().root)).call_deferred()

func _ev(kind: String, type: String, id: String, a: String, b: String, v: float, on: bool, d: float) -> void:
	f_ev.store_line("%.2f\t%s\t%s\t%s\t%s\t%s\t%.3f\t%s\t%.1f" % [t, kind, type, id, a, b, v, on, d])
	var s: Dictionary = _st(type)
	s.kinds[kind] = int(s.kinds.get(kind, 0)) + 1

func _st(type: String) -> Dictionary:
	if not stats.has(type): stats[type] = { n = 0, secs = 0.0, kinds = {}, slide_sum = 0.0, slide_n = 0, walk_s = 0.0, slide_m = 0.0 }
	return stats[type]

# ------------------------------------------------------------------ who is who
func _type_of(n: Node) -> String:
	var p := str(n.get_path())
	var sys := p.get_slice("/", 4) if p.begins_with("/root/Main/Level/") else p.get_slice("/", 3)
	if sys.begins_with("@") or sys == "": sys = p.get_slice("/", 3)
	if p.contains("Cutscene") or p.contains("Cinema") or p.contains("Actor"): sys = "cutscene:" + sys
	return sys

func _scan() -> void:
	var vesk: Node = Game.player
	for ap in get_tree().root.find_children("*", "AnimationPlayer", true, false):
		if skel.has(ap) or (vesk and vesk.is_ancestor_of(ap)): continue
		var root: Node = ap.get_node_or_null(ap.root_node)
		if root == null: root = ap.get_parent()
		var sk: Skeleton3D = null
		for c in root.find_children("*", "Skeleton3D", true, false): sk = c; break
		if sk == null: continue
		var bones := {}
		for b in ["Hips", "Head", "LeftFoot", "RightFoot", "LeftHand", "RightHand", "LeftToeBase", "RightToeBase"]:
			var i := sk.find_bone(b)
			if i >= 0: bones[b] = i
		var type := _type_of(ap)
		var holder: Node3D = root as Node3D
		while holder and holder.get_parent() is Node3D and not (holder.get_parent().name in ["Crowd", "Level"]) and str(holder.get_parent().name).begins_with("@"): holder = holder.get_parent()
		skel[ap] = { sk = sk, bones = bones, type = type, root = root, holder = holder, prev = {}, clip = "", pos = -1.0, still = 0.0,
			rest = 0.0, on = false, restarts = [], foot = { LeftFoot = [], RightFoot = [] }, slide_t = 0.0, glide_t = 0.0,
			hp = (root as Node3D).global_position if root is Node3D else Vector3.ZERO, born = t, frozen_logged = false, rest_logged = false, sampled = false }
		_st(type).n += 1
		sk.skeleton_updated.connect(_on_sk.bind(ap))
	for b in get_tree().get_nodes_in_group("bots"):
		if proc.has(b) or not (b is Node3D): continue
		var m = b.get("model")
		if not (m is Node3D): continue
		proc[b] = { vis = m, type = "bot:" + str(b.get_script().resource_path.get_file().get_basename()) if b.get_script() else "bot", prev_rel = null, prev_g = null, born = t }
		_st(proc[b].type).n += 1
	var d: Node = get_tree().root.find_child("DodgerDrone", true, false)
	if d and not proc.has(d): proc[d] = { vis = d, type = "dodger", prev_rel = null, prev_g = null, born = t, world = true }; _st("dodger").n += 1
	if t > 30.0 and fmod(t, 15.0) > 1.5: return
	for g in get_tree().root.find_children("*", "Node3D", true, false):
		if g.get_script() == preload("res://scripts/chars/gizmart_actor.gd") and not proc.has(g) and g.get("model") is Node3D:
			proc[g] = { vis = g.model, type = "gizmart_actor", prev_rel = null, prev_g = null, born = t }; _st("gizmart_actor").n += 1

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	if f_ev == null: return
	var tree := get_tree()
	if tree.paused: return
	t += dt
	_driver()
	scan_t -= dt
	if scan_t <= 0.0: scan_t = 1.0; _scan()
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	for ap in skel.keys():
		if not is_instance_valid(ap): skel.erase(ap); continue
		_skel(ap, skel[ap], dt, cam, cp)
	for b in proc.keys():
		if not is_instance_valid(b) or not is_instance_valid(proc[b].vis): proc.erase(b); continue
		_proc(b, proc[b], dt, cam, cp)
	sum_t -= dt
	if sum_t <= 0.0: sum_t = 30.0; f_ev.flush(); _summary()
	if secs_cap > 0.0 and t > secs_cap: _finish(); tree.quit()

func _onscreen(cam: Camera3D, p: Vector3, cp: Vector3) -> bool:
	return cp.distance_to(p) < near and cam.is_position_in_frustum(p)

func _skel(ap: AnimationPlayer, s: Dictionary, dt: float, cam: Camera3D, cp: Vector3) -> void:
	var root: Node3D = s.root
	if not root.is_inside_tree(): return
	var sk: Skeleton3D = s.sk
	var shown := root.is_visible_in_tree()
	var hp: Vector3 = root.global_position
	var dist := cp.distance_to(hp)
	if dist > near or not shown:
		s.prev = {}; s.on = false; s.sampled = false; s.hp = hp; s.ring = []
		return
	var st: Dictionary = _st(s.type)
	st.secs += dt
	var on := cam.is_position_in_frustum(hp + Vector3(0, 0.8, 0))
	var came_on: bool = on and not bool(s.on) and bool(s.sampled)
	var clip := String(ap.current_animation)
	var pos := ap.current_animation_position if clip != "" else -1.0
	var sc := sk.global_transform.basis.get_scale().x
	var move := Vector2(hp.x - s.hp.x, hp.z - s.hp.z).length() / maxf(dt, 0.001)
	var u = s.get("upd")
	s.upd = null
	# FROZEN, judged every frame against last frame's clip time (farlife360: judging it only on frames with a skeleton
	# update counted half-rate people as frozen: their update lands the frame after the advance, when the clip time has
	# already been read, so every judged frame looked stuck)
	var stuck: bool = clip == "" or not ap.is_playing() or ap.speed_scale == 0.0 or absf(pos - float(s.get("fz", -2.0))) < 0.0001
	s.fz = pos
	s.gap_t = 0.0 if stuck else float(s.still) + dt      # clip time covered by this frame's change (several frames' worth when advanced by hand)
	if stuck:
		s.still += dt
		if s.still > 1.0 and not s.frozen_logged:
			s.frozen_logged = true
			_ev("FROZEN_MOVING" if move > 0.3 else "FROZEN", s.type, _id(ap), clip, "playing=%s sp=%.2f %s" % [ap.is_playing(), ap.speed_scale, _crowd_state(s)], pos, on, dist)
	else: s.still = 0.0; s.frozen_logged = false
	if u == null:
		s.clip = clip; s.pos = pos; s.on = on; s.hp = hp
		return
	var pv: Dictionary = u.pv
	# SNAP / POP: a bone turned further this update than the current or last clip ever turns in that time (at this speed)
	# compare with the last frame's final pose (one comparison per frame, whatever the number of skeleton updates)
	var now := Time.get_ticks_usec()
	var lr: Array = s.get("lr", [])
	var rr: Array = u.rr
	var rj := -1.0
	var gap := (now - int(s.get("lr_us", now))) / 1000000.0
	var lim := 0.0
	if lr.size() == rr.size():
		rj = 0.0
		var A := preload("res://scripts/level/anim349/anim349.gd")
		var va: PackedFloat32Array = A.bone_vmax(ap.get_animation(clip), sk) if clip != "" and ap.has_animation(clip) else PackedFloat32Array()
		var vb: PackedFloat32Array = A.bone_vmax(ap.get_animation(String(s.clip)), sk) if String(s.clip) != "" and ap.has_animation(String(s.clip)) else PackedFloat32Array()
		var pvv: PackedFloat32Array = s.get("pvv", PackedFloat32Array())
		var cvv := PackedFloat32Array(); cvv.resize(rr.size())
		for i in rr.size():
			var aa: float = (lr[i] as Quaternion).angle_to(rr[i])
			cvv[i] = aa / maxf(gap, 0.004)
			var l: float = A.jump_lim(va, vb, i, maxf(gap, 0.004), ap.speed_scale)
			var jump := A.is_jump(aa, l, gap, pvv[i] if pvv.size() == rr.size() else 0.0)
			if jump and aa - l > rj - lim: rj = aa; lim = l; s.rj_bone = sk.get_bone_name(i)
		if gap < 0.12: s.pvv = cvv
		else: s.pvv = PackedFloat32Array()
	s.lr = rr; s.lr_us = now
	if trace_clip != "" and clip == trace_clip and dist < 25.0 and (trace_id == "" or trace_id == _id(ap)) and trace_n < 400:
		if trace_id == "": trace_id = _id(ap)
		trace_n += 1
		var bi := sk.find_bone(trace_bone)
		var q: Quaternion = rr[bi]
		var ql: Quaternion = lr[bi] if lr.size() == rr.size() else q
		print("[a349-trace] %.3f %s pos %.3f sp %.2f gap %.3f %s ang %.1f deg  layers %s" % [t, clip, pos, ap.speed_scale, gap, trace_bone, rad_to_deg((lr[bi] as Quaternion).angle_to(q)) if lr.size() == rr.size() else 0.0, _modinfo(sk, ap)])
	if rj >= 0.0 and gap < 0.12 and t - float(s.born) > 0.5 and bool(s.sampled) and rj > lim:
		_ev("POP" if came_on else "SNAP", s.type, _id(ap), String(s.clip), "%s|%s|%s" % [clip, s.get("rj_bone", ""), _modinfo(s.sk, ap)], rad_to_deg(rj), on, dist)
	s.prev = pv
	s.sampled = true
	# TPOSE
	var at_rest: int = u.rest
	var nb: int = u.nb
	if nb > 4 and at_rest >= int(nb * 0.9):
		s.rest += dt
		if s.rest > 0.15 and not s.rest_logged:
			s.rest_logged = true
			_ev("TPOSE", s.type, _id(ap), clip, "act=%s cb=%d play=%s age=%.1f pos=%.2f %s" % [ap.active, ap.callback_mode_process, ap.is_playing(), t - float(s.born), pos, _crowd_state(s)], s.rest, on, dist)
	else:
		if bool(s.rest_logged): _ev("TPOSE_END", s.type, _id(ap), clip, clip, s.rest, on, dist)
		s.rest = 0.0; s.rest_logged = false
	# RESTART
	if clip != "" and clip == String(s.clip) and float(s.pos) >= 0.0:
		var ln := ap.current_animation_length
		var adv := absf(ap.speed_scale) * maxf(dt * 2.5, float(s.get("gap_t", 0.0)) * 1.5) + 0.03
		if pos < float(s.pos) - 0.02 and float(s.pos) < ln - adv and pos < 0.1:
			var rs: Array = s.restarts
			rs.append(t)
			while not rs.is_empty() and t - float(rs[0]) > 1.0: rs.pop_front()
			_ev("RESTART_LOOP" if rs.size() > 1 else "RESTART", s.type, _id(ap), clip, clip, float(s.pos), on, dist)
	# SLIDE / GLIDE (world space feet)
	var walking: bool = clip in WALKS and move > 0.2
	if walking: st.walk_s += dt
	for f in ["LeftFoot", "RightFoot"]:
		if not (u.fw as Dictionary).has(f): continue
		var w: Vector3 = u.fw[f]
		var hist: Array = s.foot[f]
		hist.append([t, w])
		while hist.size() > 2 and t - float(hist[0][0]) > 1.5: hist.pop_front()
		var lo := INF
		for h in hist: lo = minf(lo, (h[1] as Vector3).y)
		# a contact: from when the foot comes down (within 3 cm of its lowest) until it lifts; its slide = how far it
		# travelled over the floor in that time (averages out people who animate every other frame)
		var planted: bool = hist.size() > 3 and w.y - lo < 0.03
		var ck: String = "c_" + str(f)
		if planted and walking:
			if not s.has(ck): s[ck] = [t, w]
		elif s.has(ck):
			var c0: Array = s[ck]
			s.erase(ck)
			var ct := t - float(c0[0])
			if ct >= 0.08 and walking:
				var cw: Vector3 = c0[1]
				var fs := Vector2(w.x - cw.x, w.z - cw.z).length() / ct
				st.slide_sum += fs * ct; st.slide_n += ct; st.slide_m += fs * ct
				if fs > 0.6 and ct > 0.12:
					s.slide_t = float(s.slide_t) + 1.0
					if s.slide_t >= 3.0: s.slide_t = -20.0; _ev("SLIDE", s.type, _id(ap), clip, "%.2f m/s body sp %.2f" % [move, ap.speed_scale], fs, on, dist)
				else: s.slide_t = maxf(float(s.slide_t) - 0.5, minf(float(s.slide_t), 0.0))
	if clip in STEPLESS and move > 0.6:
		s.glide_t += dt
		if s.glide_t > 0.3: s.glide_t = -3.0; _ev("GLIDE", s.type, _id(ap), clip, _crowd_state(s), move, on, dist)
	elif float(s.glide_t) > 0.0: s.glide_t = 0.0
	if float(s.glide_t) < 0.0: s.glide_t = minf(0.0, float(s.glide_t) + dt)
	s.clip = clip; s.pos = pos; s.on = on; s.hp = hp

## the final pose (after every skeleton modifier) is only readable here: the skeleton puts the unmodified pose back after
func _on_sk(ap: AnimationPlayer) -> void:
	if not skel.has(ap): return
	var s: Dictionary = skel[ap]
	var sk: Skeleton3D = s.sk
	var sc := sk.global_transform.basis.get_scale().x
	var pv := {}
	for b in s.bones: pv[b] = sk.get_bone_global_pose(s.bones[b]).origin * sc
	var at_rest := 0
	var nb := sk.get_bone_count()
	for i in nb:
		if sk.get_bone_pose_rotation(i).is_equal_approx(sk.get_bone_rest(i).basis.get_rotation_quaternion()): at_rest += 1
	var fw := {}
	for f in ["LeftFoot", "RightFoot"]:
		var bi: int = s.bones.get(f.replace("Foot", "ToeBase"), s.bones.get(f, -1))
		if bi >= 0: fw[f] = sk.global_transform * sk.get_bone_global_pose(bi).origin
	var rr: Array = []
	rr.resize(nb)
	for i in nb: rr[i] = sk.get_bone_pose_rotation(i)
	s.upd = { pv = pv, rest = at_rest, nb = nb, fw = fw, rr = rr }     # (the last update of a frame is what is drawn)

func _modinfo(sk: Skeleton3D, ap: AnimationPlayer) -> String:
	var r := ""
	for c in sk.get_children():
		if c is SkeletonModifier3D: r += "%s:%s%s " % [c.name.left(8), "on" if (c as SkeletonModifier3D).active else "off", ("(%d c%d)" % [c.snaps, c.calls]) if "snaps" in c else ""]
	return r + "cb%d" % ap.callback_mode_process

## the panic crowd's own idea of what this person is doing
func _crowd_state(s: Dictionary) -> String:
	var cr: Node = get_tree().root.find_child("Crowd", true, false)
	if cr == null or not ("people" in cr): return ""
	var r: Node = s.root
	for p in cr.people:
		var nd = p.get("node")
		if nd is Node and (nd == r or (nd as Node).is_ancestor_of(r)):
			var ap: AnimationPlayer = p.get("ap")
			var pl: Node3D = Game.player
			var dv := Vector2(p.pos.x - pl.global_position.x, p.pos.z - pl.global_position.z).length() if pl else -1.0
			return "st=%s react=%s anim=%s role=%s near=%s act=%s adt=%.2f skip=%s ph=%s cb=%d apact=%s dV=%.1f" % [p.get("state"), p.get("react"), p.get("anim"), p.get("role"),
				p.get("near"), p.get("active"), float(p.get("adt", 0.0)), p.get("skip"), p.get("phase"), ap.callback_mode_process if ap else -1, ap.active if ap else false, dv]
	return ""

func _id(n: Node) -> String:
	return "%s#%d" % [n.get_parent().name if n.get_parent() else "", n.get_instance_id() % 100000]

func _proc(b: Node3D, s: Dictionary, dt: float, cam: Camera3D, cp: Vector3) -> void:
	var vis: Node3D = s.vis
	if not vis.is_inside_tree() or not vis.is_visible_in_tree(): s.prev_rel = null; s.prev_g = null; return
	var g := b.global_position
	var dist := cp.distance_to(g)
	if dist > near: s.prev_rel = null; s.prev_g = null; return
	var on := cam.is_position_in_frustum(g)
	_st(s.type).secs += dt
	var rel: Transform3D = b.global_transform.affine_inverse() * vis.global_transform if not s.get("world", false) else vis.global_transform
	if s.prev_g != null and dt < 0.05 and t - float(s.born) > 0.5:
		var jump := (g - (s.prev_g as Vector3)).length()
		if jump > 2.5 and on: _ev("TELEPORT", s.type, _id(b), "", "", jump, on, dist)
		if not s.get("world", false) and s.prev_rel != null:
			var pr: Transform3D = s.prev_rel
			var qa := pr.basis.orthonormalized().get_rotation_quaternion()
			var qb := rel.basis.orthonormalized().get_rotation_quaternion()
			var ang := rad_to_deg(qa.angle_to(qb))
			var dp := (rel.origin - pr.origin).length()
			if ang > 35.0 or dp > 0.35: _ev("SNAP", s.type, _id(b), "%.0f deg" % ang, "%.2f m" % dp, maxf(ang, dp), on, dist)
		elif s.get("world", false) and s.prev_rel != null:
			var pr2: Transform3D = s.prev_rel
			var ang2 := rad_to_deg(pr2.basis.orthonormalized().get_rotation_quaternion().angle_to(rel.basis.orthonormalized().get_rotation_quaternion()))
			if ang2 > 35.0 and on: _ev("SNAP", s.type, _id(b), "%.0f deg" % ang2, "", ang2, on, dist)
	s.prev_rel = rel; s.prev_g = g

# ------------------------------------------------------------------ pause / reload driver
func _driver() -> void:
	var M: Node = get_tree().root.find_child("Menus", true, false)
	if M == null: return
	if pause_every > 0.0 and t - t_pause > pause_every and str(M.state) == "" and M._can_pause():
		t_pause = t
		M.open_pause()
		_pm = M
		get_tree().create_timer(1.5, true).timeout.connect(_unpause)
	if reload_at > 0.0 and not reloaded and t > reload_at and str(M.state) == "":
		reloaded = true
		f_ev.store_line("%.2f\tRELOAD\t-\t-\t-\t-\t0\tfalse\t0" % t)
		M._quit_to_title()
		_after_reload()

var _pm: Node
func _unpause() -> void:
	if is_instance_valid(_pm) and str(_pm.state) == "pause": _pm.close_pause()

func _after_reload() -> void:
	for i in 1200:
		await get_tree().process_frame
		var M: Node = get_tree().root.find_child("Menus", true, false)
		if M and str(M.state) == "title" and M.title_root.modulate.a > 0.5: M._start(true); return
		if M and str(M.state) == "" and i > 120: return

func _exit_tree() -> void:
	pass

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE: _finish()

var _done := false
var sum_t := 30.0
func _finish() -> void:
	if _done or f_ev == null: return
	_done = true
	f_ev.flush()
	_summary()
	print("[a349] summary written: %s.summary.txt" % out)

func _summary() -> void:
	var f := FileAccess.open(out + ".summary.txt", FileAccess.WRITE)
	var kinds := ["SNAP", "POP", "TPOSE", "RESTART", "RESTART_LOOP", "FROZEN", "FROZEN_MOVING", "SLIDE", "GLIDE", "TELEPORT"]
	f.store_line("type\ttracked\tsecs\t" + "\t".join(kinds) + "\tfoot_slide_ms\twalk_min\tslide_m_per_walk_min")
	var types := stats.keys(); types.sort()
	for ty in types:
		var s: Dictionary = stats[ty]
		var row := [ty, s.n, "%.0f" % s.secs]
		for k in kinds: row.append(int(s.kinds.get(k, 0)))
		row.append("%.3f" % (s.slide_sum / maxf(0.01, s.slide_n)))
		row.append("%.2f" % (s.walk_s / 60.0))
		row.append("%.2f" % (s.slide_m / maxf(0.01, s.walk_s / 60.0)))
		f.store_line("\t".join(row.map(func(x): return str(x))))
	f.close()
