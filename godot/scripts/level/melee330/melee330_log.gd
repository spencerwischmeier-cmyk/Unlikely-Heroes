extends Node
## melee330 swing logger (`--melee330-log[=out]`, `--melee330-secs=N` quits after N s; `--melee330-bot` adds it by itself).
## For every wrench swing: the wrench tip (right hand + 0.55 m along the forearm) every physics frame of the swing, every
## live target within 8 m with where it was, which of them the contact frame really hit (combat.melee -> on_landed), the
## bot the lunge turned to and the stick direction at the press. At the end of the swing, per target in reach (6 m):
##   VIS   the tip came within (body radius + 0.45 m) of it during the fast part of the swing (frames with tip speed
##         >= 60% of the swing's peak), so the swing LOOKS like it connects
##   REG   the contact frame damaged it
##   whiff-looks-hit  VIS and not REG        hit-looks-whiff  REG and the tip never within (body radius + 1.2 m)
##   through-wall     REG with a world ray from Vesk's chest to its centre blocked (layer 1)
##   behind           REG, another bot nearer by 0.8 m within 25 degrees of it, and it is hit-looks-whiff
##   wrong-pull       the lunge turned Vesk > 60 deg off the stick (or camera) while a bot within 35 deg of it was in reach
##   timing           contact frame minus the time of peak tip speed (s)
## Prints a table per kind (and per combo) and the worst cases at the end, and every 10 s.

const M := preload("res://scripts/level/melee330/melee330.gd")
var out := "/tmp/melee330.txt"
var secs := 0.0
var t := 0.0
var p
var hand := -1
var fore := -1
var sw: Dictionary = {}          # the swing in progress ({} = none)
var swings: Array = []
var prev_hit := 0.0
var prev_yaw := 0.0
var rows := {}                   # kind -> counters
var worst: Array = []            # [score, text]
var timing := {}                 # combo -> [deltas]
var wrong := []
var _write_t := 0.0
var _shots := {}

const RAD := { roller = 0.75, plated = 0.8, hornet = 0.55, welder = 0.7, patch = 0.6, hoarder = 0.95, riveter = 0.75, crew = 0.75, chief = 1.1, crate = 0.6, relay = 0.8, switch = 0.6 }

func _ready() -> void:
	process_priority = 1000
	process_physics_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--melee330-log="): out = a.get_slice("=", 1)
		elif a.begins_with("--melee330-secs="): secs = float(a.get_slice("=", 1))
		elif a.begins_with("--melee330-shots="): shot_prefix = a.get_slice("=", 1)
	M.logger = self
	if OS.get_cmdline_user_args().has("--melee330-dump"): _dump()
	get_tree().root.tree_exiting.connect(_write)
	print("[melee330] logging to %s (fix %s)" % [out, "on" if M.ON else "off"])

func _exit_tree() -> void:
	M.logger = null

func _kind(b: Node) -> String:
	if b.is_in_group("boss"): return "crane"
	if b.is_in_group("switches"): return "switch"
	if b.is_in_group("crate"): return "crate"
	var k := ""
	if b.has_method("kind"): k = String(b.kind())
	else:
		var s: Script = b.get_script()
		k = s.resource_path.get_file().get_basename().trim_prefix("enemy_") if s else "?"
	if b.get("plated") == true: k = "plated"
	if k == "crew_roller": k = "riveter"
	return k

func _rad(b: Node) -> float:
	return float(RAD.get(_kind(b), 0.75))

func _tip() -> Vector3:
	if p == null: return Vector3.ZERO
	var sk: Skeleton3D = p.skel
	if hand < 0:
		for n in ["mixamorig_RightHand", "mixamorig:RightHand", "RightHand"]:
			hand = sk.find_bone(n)
			if hand >= 0: break
		for n in ["mixamorig_RightForeArm", "mixamorig:RightForeArm", "RightForeArm"]:
			fore = sk.find_bone(n)
			if fore >= 0: break
		if hand < 0: print("[melee330] no right hand bone")
	if hand < 0: return p.global_position + Vector3(0, 1.2, 0)
	var xf: Transform3D = sk.global_transform
	var h: Vector3 = xf * sk.get_bone_global_pose(hand).origin
	if fore < 0: return h
	var f: Vector3 = xf * sk.get_bone_global_pose(fore).origin
	return h + (h - f).normalized() * 0.55

func _live() -> Array:
	var r := []
	for b in get_tree().get_nodes_in_group("targets"):
		if is_instance_valid(b) and not b.dead: r.append(b)
	return r

func _physics_process(dt: float) -> void:
	if get_tree().paused: return    # a still is being taken: the swing is held where it is
	t += dt
	if Game.player == null: return
	p = Game.player
	if secs > 0.0 and t > secs: get_tree().quit(); return
	_write_t += dt
	if _write_t > 10.0: _write_t = 0.0; _write()
	var mh: float = p.melee_hit
	var tip := _tip()
	if sw.is_empty():
		if mh > 0.0 and prev_hit <= 0.0 and p.slam == 0: _begin(tip)
	else:
		_frame(tip)
		if combo_shots: _shot_check(tip)
		if sw.contact == null and t - float(sw.t0) >= 0.14:   # a swing that hit nothing: look at who was around, as at a hit
			on_contact(p.global_position, Vector3(sin(p.face_yaw), 0, cos(p.face_yaw)), int(sw.combo))
		if p.melee_t <= 0.02 or t - float(sw.t0) > 0.6: _finish()
	prev_hit = mh
	prev_yaw = p.face_yaw

var flagged := ""
var shot_prefix := ""
var shot_n := {}
var combo_shots := false
var shot_pending := ""
var shot_wait := 0
var marker: MeshInstance3D
func _shot_check(tip: Vector3) -> void:
	if shot_prefix == "" or not shot_pending.is_empty(): return
	var c: int = sw.combo
	var want := 0.17 if c >= 3 else (0.14 if c == 1 else 0.10)
	var tt: float = t - float(sw.t0)
	if tt >= want and int(shot_n.get(c, 0)) < 2 and not sw.has("shot"):
		sw.shot = true
		if marker == null: _make_marker()
		marker.global_position = tip
		shot_n[c] = int(shot_n.get(c, 0)) + 1
		shot_pending = "%s_c%d_%d.png" % [shot_prefix, c, shot_n[c]]; get_tree().paused = true

func _make_marker() -> void:
	marker = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.12; sm.height = 0.24; marker.mesh = sm
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(1, 0, 0); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.no_depth_test = true
	marker.material_override = mt; get_tree().root.add_child(marker)

var snap_wait := 0
var snap_img: Image = null
var saved_tag := {}
func _process(_dt: float) -> void:
	if snap_wait > 0:
		snap_wait -= 1
		if snap_wait == 0:
			snap_img = get_viewport().get_texture().get_image()
			get_tree().paused = false
			if marker and shot_pending.is_empty(): marker.global_position = Vector3(0, -500, 0)
	if shot_pending.is_empty(): return
	shot_wait += 1
	if shot_wait < 3: return
	shot_wait = 0
	var img := get_viewport().get_texture().get_image()
	if img: img.save_png(shot_pending)
	shot_pending = ""; get_tree().paused = false
	if marker: marker.global_position = Vector3(0, -500, 0)

func _begin(tip: Vector3) -> void:
	var wish: Vector3 = p.wish_dir()
	var want := Vector3(wish.x, 0, wish.z)
	if want.length() < 0.2 and Game.cam and Game.cam.has_method("forward"): want = Game.cam.forward()
	want.y = 0
	sw = { t0 = t, combo = p.combo, pos0 = p.global_position, yaw0 = prev_yaw, yaw1 = p.face_yaw, want = want.normalized() if want.length() > 0.01 else Vector3(sin(prev_yaw), 0, cos(prev_yaw)),
		pick = p.melee_last if is_instance_valid(p.melee_last) else null, frames = [], contact = null, landed = [], clip = String(p.cur_anim) }
	sw.pick_kind = _kind(sw.pick) if sw.pick else ""
	sw.pick_d = Vector2(sw.pick.center().x - p.global_position.x, sw.pick.center().z - p.global_position.z).length() if sw.pick else 0.0
	# candidates the lunge could have turned to (for the wrong-pull check): in reach of the lunge pick
	_frame(tip)

func _frame(tip: Vector3) -> void:
	var ts := []
	for b in _live():
		var c: Vector3 = b.center()
		if (c - p.global_position).length() < 8.0: ts.append([b.get_instance_id(), c])
	sw.frames.append({ t = t - float(sw.t0), tip = tip, ts = ts, pos = p.global_position, yaw = p.face_yaw })

## called from combat.melee at the contact frame (before any damage)
func on_contact(origin: Vector3, facing: Vector3, step: int) -> void:
	if sw.is_empty() or sw.contact != null:
		return
	var los := {}
	var sp: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var list := []
	for b in _live():
		var c: Vector3 = b.center()
		var d := c - origin
		d.y = 0
		if d.length() > 7.0: continue
		var q := PhysicsRayQueryParameters3D.create(origin + Vector3(0, 1.0, 0), c)
		q.collision_mask = 1; q.exclude = [p.get_rid()]
		var hr := sp.intersect_ray(q)
		var blocked := not hr.is_empty()
		var bname := ""
		if blocked:
			var col: Node = hr.collider
			bname = "%s@%.1f" % [col.get_path() if col else "?", (hr.position as Vector3).distance_to(c)]
			if col and (col == b or b.is_ancestor_of(col) or col.is_ancestor_of(b)) or (hr.position as Vector3).distance_to(c) < 0.7: blocked = false
		list.append({ id = b.get_instance_id(), node = b, kind = _kind(b), c = c, d = d.length(), ang = rad_to_deg(acos(clampf(d.normalized().dot(Vector3(facing.x, 0, facing.z).normalized()), -1.0, 1.0))) if d.length() > 0.01 else 0.0, blocked = blocked, bname = bname, rad = _rad(b) })
	if shot_prefix != "" and shot_pending.is_empty():
		snap_wait = 3; get_tree().paused = true
		if marker == null: _make_marker()
		marker.global_position = sw.frames[sw.frames.size() - 1].tip
	sw.contact = { t = t - float(sw.t0), origin = origin, facing = facing, list = list, step = step }

func on_landed(b: Node) -> void:
	if not sw.is_empty(): sw.landed.append(b.get_instance_id())

func _row(kind: String) -> Dictionary:
	if not rows.has(kind):
		rows[kind] = { swings = 0, reg = 0, vis = 0, vis_reg = 0, whiff_hit = 0, hit_whiff = 0, wall = 0, behind = 0, pulled = 0, timing = [] }
	return rows[kind]

func _finish() -> void:
	var s := sw
	sw = {}
	if s.contact == null: return
	flagged = ""
	var fr: Array = s.frames
	var peak := 0.0
	var speeds := []
	for i in fr.size():
		var v := 0.0
		if i > 0 and fr[i].t >= 0.03: v = (fr[i].tip as Vector3).distance_to(fr[i - 1].tip) / maxf(fr[i].t - fr[i - 1].t, 0.004)
		speeds.append(v); peak = maxf(peak, v)
	var peak_t := 0.0
	var pk := 0.0
	for i in fr.size(): if speeds[i] > pk: pk = speeds[i]; peak_t = fr[i].t
	# the moment the wrench is out in front: the largest forward reach of the tip in the first 0.3 s after the pop
	var ext_t := 0.0
	var ext_r := 9.0
	for i in fr.size():
		if fr[i].t < 0.04 or fr[i].t > (0.3 if s.combo >= 3 else 0.24): continue
		var fw := Vector3(sin(fr[i].yaw), 0, cos(fr[i].yaw))
		var rt := Vector3(fw.z, 0, -fw.x)
		var rel: Vector3 = (fr[i].tip as Vector3) - (fr[i].pos as Vector3)
		if rel.dot(fw) >= 0.7 and absf(rel.dot(rt)) < ext_r: ext_r = absf(rel.dot(rt)); ext_t = fr[i].t
	ext.get_or_add(s.combo, []).append(ext_t)
	# mean tip path per 25 ms bin (forward f, sideways r relative to Vesk and his facing then) and the farthest horizontal reach
	var cv: Dictionary = curve.get_or_add(s.combo, {})
	var rmax := 0.0
	for i in fr.size():
		var fw2 := Vector3(sin(fr[i].yaw), 0, cos(fr[i].yaw))
		var rt2 := Vector3(fw2.z, 0, -fw2.x)
		var rel2: Vector3 = (fr[i].tip as Vector3) - (fr[i].pos as Vector3)
		var bin := int(fr[i].t / 0.025)
		var a3: Array = cv.get_or_add(bin, [0, 0.0, 0.0, 0.0])
		a3[0] += 1; a3[1] += rel2.dot(fw2); a3[2] += rel2.dot(rt2); a3[3] += speeds[i]
		if fr[i].t >= 0.04 and fr[i].t <= 0.3 and speeds[i] >= 0.5 * peak: rmax = maxf(rmax, Vector2(rel2.x, rel2.z).length())
	reach_max.get_or_add(s.combo, []).append(rmax)
	var win := []
	for i in fr.size(): if speeds[i] >= 0.6 * peak and i > 0: win.append(i)
	var ct: float = s.contact.t
	if traces.get(s.combo, 0) < 0:
		traces[s.combo] = traces.get(s.combo, 0) + 1
		var tl := "TRACE combo %d contact %.3f clip %s:" % [s.combo, ct, s.clip]
		var fy: float = p.face_yaw
		for i in fr.size():
			var rel: Vector3 = (fr[i].tip as Vector3) - (s.pos0 as Vector3)
			var fw := Vector3(sin(fy), 0, cos(fy)); var rt := Vector3(cos(fy), 0, -sin(fy))
			tl += " [%.3f f%.2f r%.2f y%.2f v%.1f]" % [fr[i].t, rel.dot(fw), rel.dot(rt), rel.y, speeds[i]]
		trace_lines.append(tl)
	var landed: Array = s.landed
	var con: Dictionary = s.contact
	# per-target
	for e in con.list:
		var id: int = e.id
		if e.d > 6.0 and not landed.has(id): continue
		var kind: String = e.kind
		var r := _row(kind)
		var reg := landed.has(id)
		var mind := INF
		var mind_all := INF
		var close_d := INF
		var close_t := 0.0
		for i in fr.size():
			var cc: Vector3 = e.c
			for q in fr[i].ts: if q[0] == id: cc = q[1]
			var dd: float = (fr[i].tip as Vector3).distance_to(cc)
			mind_all = minf(mind_all, dd)
			if fr[i].t >= 0.03 and dd < close_d: close_d = dd; close_t = fr[i].t
			if win.has(i): mind = minf(mind, dd)
		if close_d <= e.rad + 0.6 and e.kind != "crate": closes.append([s.combo, close_t, e.ang, reg])
		var vis: bool = mind <= e.rad + 0.3
		var away: bool = mind_all > e.rad + 1.2
		# a target the swing could not reach at all (beyond the arm's reach, never landed): ignore
		if not reg and not vis: continue
		r.swings += 1
		if reg: r.reg += 1
		if vis: r.vis += 1
		if vis and reg: r.vis_reg += 1
		var tag := ""
		if vis and not reg:
			r.whiff_hit += 1; tag = "WHIFF-LOOKS-HIT"; flagged = "whiff_" + kind
			_note_worst(e.d + 1.0, "whiff-looks-hit %s combo %d d %.2f ang %.0f tipmin %.2f blocked %s at %.1f" % [kind, s.combo, e.d, e.ang, mind, e.blocked, t], s, e)
		if reg and away:
			r.hit_whiff += 1; tag = "HIT-LOOKS-WHIFF"; flagged = "hitaway_" + kind
			_note_worst(mind, "hit-looks-whiff %s combo %d d %.2f ang %.0f tipmin %.2f at %.1f" % [kind, s.combo, e.d, e.ang, mind, t], s, e)
		if reg and e.blocked:
			r.wall += 1; tag += " THROUGH-WALL"; flagged = "wall_" + kind
			_note_worst(20.0 + e.d, "through-wall %s combo %d d %.2f ang %.0f at %.1f by %s" % [kind, s.combo, e.d, e.ang, t, e.bname], s, e)
		if reg and away:
			for o in con.list:
				if o.id != id and o.kind != "crate" and e.kind != "crate" and o.d < e.d - 0.8 and _ang(o, e, con.origin) < 25.0:
					r.behind += 1; tag += " BEHIND"
					_note_worst(30.0 + e.d, "behind %s hit past %s combo %d at %.1f" % [kind, o.kind, s.combo, t], s, e)
					break
		if reg: r.timing.append(ct - ext_t)
	if flagged != "" and shot_prefix != "" and snap_img != null and int(saved_tag.get(flagged, 0)) < 2:
		saved_tag[flagged] = int(saved_tag.get(flagged, 0)) + 1
		snap_img.save_png("%s_%s_%d.png" % [shot_prefix, flagged, saved_tag[flagged]])
		print("[melee330] saved still ", flagged, " combo ", s.combo)
	# the pick / pull
	if s.pick != null:
		var pd: Vector3 = s.pick.center() - s.pos0; pd.y = 0
		var pa := rad_to_deg(acos(clampf(pd.normalized().dot(s.want), -1.0, 1.0))) if pd.length() > 0.01 else 0.0
		var turn := absf(rad_to_deg(angle_difference(s.yaw0, s.yaw1)))
		var better := false
		for e in con.list:
			if e.kind == "crate" or e.id == s.pick.get_instance_id(): continue
			var ed: Vector3 = e.c - s.pos0; ed.y = 0
			if ed.length() < 4.0 and rad_to_deg(acos(clampf(ed.normalized().dot(s.want), -1.0, 1.0))) < 35.0: better = true
		var r2 := _row("(pick)")
		r2.swings += 1
		if pa > 60.0 and better and turn > 30.0:
			r2.pulled += 1
			wrong.append("pick %s d %.1f was %.0f deg off the stick, turned %.0f deg, a bot lay within 35 deg of it (t=%.1f)" % [s.pick_kind, s.pick_d, pa, turn, t])
	_row("(all)").swings += 1
	timing[s.combo] = timing.get(s.combo, [])
	swings.append({ combo = s.combo, t = ct - ext_t })
	(timing[s.combo] as Array).append(ct - ext_t)

func _ang(o: Dictionary, e: Dictionary, origin: Vector3) -> float:
	var a: Vector3 = o.c - origin; a.y = 0
	var b: Vector3 = e.c - origin; b.y = 0
	if a.length() < 0.01 or b.length() < 0.01: return 0.0
	return rad_to_deg(acos(clampf(a.normalized().dot(b.normalized()), -1.0, 1.0)))

func _note_worst(score: float, text: String, s: Dictionary, e: Dictionary) -> void:
	worst.append([score, text])
	# snapshot for stills: Vesk pose and target positions
	if worst.size() < 400: pass
	last_worst = { text = text, vesk = s.pos0, yaw = p.face_yaw, target = e.c, tip = s.frames[s.frames.size() - 1].tip }
	if bad_cases.size() < 60: bad_cases.append(last_worst)
var closes: Array = []
var ext := {}
var curve := {}
var reach_max := {}
var traces := {}
var trace_lines: Array = []
var last_worst := {}
var bad_cases: Array = []

func _write() -> void:
	var L := []
	L.append("melee330 swings: %d (fix %s)" % [int(_row("(all)").swings), "on" if M.ON else "off"])
	L.append("kind | in-play | registered | looks-connected | whiff-looks-hit | hit-looks-whiff | through-wall | behind | timing median (s)")
	var keys := rows.keys(); keys.sort()
	for k in keys:
		if k == "(all)" or k == "(pick)": continue
		var r: Dictionary = rows[k]
		var tm: Array = r.timing.duplicate(); tm.sort()
		L.append("%s | %d | %d | %d | %d | %d | %d | %d | %s" % [k, r.swings, r.reg, r.vis, r.whiff_hit, r.hit_whiff, r.wall, r.behind, "%.3f" % tm[tm.size() / 2] if not tm.is_empty() else "-"])
	var pr: Dictionary = _row("(pick)")
	L.append("picks %d, wrong pulls %d" % [pr.swings, pr.pulled])
	for c in timing.keys():
		var a: Array = timing[c].duplicate(); a.sort()
		if a.is_empty(): continue
		L.append("timing combo %d: n %d, contact minus the wrench-out-front time: min %.3f median %.3f max %.3f" % [c, a.size(), a[0], a[a.size() / 2], a[a.size() - 1]])
	for c in ext.keys():
		var a2: Array = ext[c].duplicate(); a2.sort()
		L.append("wrench out in front (max forward tip reach) combo %d: n %d, at %.3f s median (p10 %.3f p90 %.3f); the hit lands at %.3f s" % [c, a2.size(), a2[a2.size() / 2], a2[a2.size() / 10], a2[a2.size() * 9 / 10], 0.12 if c >= 3 else 0.09])
	worst.sort_custom(func(x, y): return x[0] < y[0])
	for tl in trace_lines: L.append(tl)
	L.append("--- worst")
	for i in mini(worst.size(), 25): L.append(worst[i][1])
	L.append("--- wrong pulls")
	for w in wrong.slice(0, 12): L.append(w)
	var jf := FileAccess.open(out + ".json", FileAccess.WRITE)
	if jf: jf.store_string(JSON.stringify({ closes = closes, curve = curve, reach_max = reach_max, rows = rows, ext = ext, timing = timing, wrong = wrong, worst = worst.slice(0, 60) })); jf.close()
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(L) + "\n"); f.close()
	for l in L: print("[melee330] ", l)

## --melee330-dump: print Vesk's skeleton bones and any wrench / attachment nodes
func _dump() -> void:
	await get_tree().create_timer(12.0).timeout
	var pl = Game.player
	var sk: Skeleton3D = pl.skel
	var names := []
	for i in sk.get_bone_count(): names.append(sk.get_bone_name(i))
	print("[melee330] bones ", names)
	for n in pl.find_children("*", "", true, false):
		var nm := String(n.name).to_lower()
		if "wrench" in nm or "tool" in nm or "hammer" in nm or n is BoneAttachment3D: print("[melee330] node ", pl.get_path_to(n), " ", n.get_class())
	for n in sk.find_children("*", "MeshInstance3D", true, false): print("[melee330] mesh ", n.name, " ", (n as MeshInstance3D).mesh.get_aabb() if (n as MeshInstance3D).mesh else "")
	get_tree().quit()
