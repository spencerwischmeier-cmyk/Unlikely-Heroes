extends Node
## vidle441 probe (`--vidle441-probe=<tsv>`, with --no-title --no-cutscenes --no-bots --no-capture --save=<x> --fixed-fps 60):
## Vesk is put down and the stick let go, then watched standing still. Cases per fight zone:
##   flat   the zone's floor middle                    slope  a tilted floor in the zone (8-35 deg)
##   land   dropped from 4 m onto the flat spot          talk   flat spot, a Dodger line starts at 4 s
##   aim    flat spot, fire held 1 s at 3 s (head look must stay on the aim)
## and deck_<id> on each moving platform. Per bout (BOUT s): clip time shares, time to the first variation (a one-shot
## look/breath or a vidle441 fidget), head motion (deg/s, skeleton space), chest motion (mm/s), share of time the head is
## turned (> 6 deg), what it looked at, the floor tilt, the highest foot float over the floor, the deck speed, and for talk
## the closest the head got to Dodger (deg, 999 = never looked) / for aim the head-to-aim error while firing.
## `--vi441-only=<case prefix,...>`  `--vi441-bout=<s>`  `--vi441-shots=<dir>` (xvfb stills: one per case at 6 s)
var out := "user://vidle441.tsv"
var rows: PackedStringArray = []
var L: Node
var P: CharacterBody3D
var only: Array = []
var BOUT := 24.0
var shots := ""
var SHOT_T := 6.0
const VI := preload("res://scripts/level/vidle441/vidle441.gd")
var _ex: Array[RID] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 300
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vidle441-probe="): out = a.substr(17)
		if a.begins_with("--vi441-only="): only = Array(a.substr(13).split(","))
		if a.begins_with("--vi441-bout="): BOUT = float(a.substr(13))
		if a.begins_with("--vi441-shots="): shots = a.substr(14)
		if a.begins_with("--vi441-shot-t="): SHOT_T = float(a.substr(15))
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[vidle441] ", s)

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _rel() -> void:
	for a in ["move_forward", "jump", "move_left", "move_right", "move_back", "dash", "fire"]: Input.action_release(a)

func _floor_at(p: Vector3, up := 3.0, down := 6.0) -> Dictionary:
	var ss := P.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, up, 0), p - Vector3(0, down, 0)); q.collision_mask = 1; q.exclude = _ex
	return ss.intersect_ray(q)

func _fits(fp: Vector3) -> bool:
	var ss := P.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new(); cap.radius = 0.45; cap.height = 1.7
	var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = cap; sq.transform = Transform3D(Basis(), fp + Vector3(0, 1.0, 0)); sq.collision_mask = 1; sq.exclude = _ex
	return ss.intersect_shape(sq, 1).is_empty()

## an open floor near (x, y, z): normal.y in [nmin, nmax]
func _spot(c: Vector3, nmin: float, nmax: float, rmax := 8.0, step := 1.0) -> Vector3:
	var r := 0.0
	while r <= rmax:
		var nk := 1 if r == 0.0 else int(maxf(8.0, r * 4.0))
		for k in nk:
			var a := TAU * k / nk
			var h := _floor_at(c + Vector3(sin(a) * r, 0, cos(a) * r))
			if h.is_empty(): continue
			var n: Vector3 = h.normal
			if n.y < nmin or n.y > nmax: continue
			if not (h.collider is StaticBody3D): continue
			if _fits(h.position): return h.position
		r += step
	return Vector3.INF

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _frames(240)
	L = Game.level; P = Game.player
	_ex = [P.get_rid()]
	Game.input_locked = false
	for g in L.gates.keys(): L.open_gate(g)
	await _frames(30)
	_row("# vidle441 %s  bout %.0f s" % ["OFF" if not VI.ON else "on", BOUT])
	_row("case\tclips\tfirst_var\thead_dps\tchest_mms\tturned\tlooked\ttilt\tfoot_float\tdeck\textra")
	var done_rect := {}
	var cases: Array = []
	for z in L.zones:
		var r: Rect2 = z.rect
		var key := str(r)
		if done_rect.has(key): continue
		done_rect[key] = true
		var zy: float = float(z.get("y", 0.0))
		var c := Vector3(r.get_center().x, zy, r.get_center().y)
		var f := _spot(c, 0.97, 1.01)
		if f == Vector3.INF: continue
		cases.append(["flat_" + String(z.id), f])
		var s := _spot(c, 0.82, 0.985, minf(r.size.x, r.size.y) * 0.5, 1.5)
		if s != Vector3.INF: cases.append(["slope_" + String(z.id), s])
		cases.append(["land_" + String(z.id), f])
		cases.append(["talk_" + String(z.id), f])
		cases.append(["aim_" + String(z.id), f])
		if String(z.id) in ["junkyard", "plaza", "docks"]: cases.append(["bot_" + String(z.id), f])
	for m in L.movers:
		var b: Node3D = m.body
		var h := _floor_at(b.global_position, 4.0, 4.0)
		if not h.is_empty(): cases.append(["deck_" + String(m.id), h.position, m])
	for cs in cases:
		var nm: String = cs[0]
		if not only.is_empty():
			var hit := false
			for o in only: if nm.begins_with(o): hit = true
			if not hit: continue
		await _bout(cs)
	_row("done")
	var fo := FileAccess.open(out, FileAccess.WRITE)
	if fo: fo.store_string("\n".join(rows) + "\n")
	get_tree().quit()

func _bout(cs: Array) -> void:
	var nm: String = cs[0]
	var at: Vector3 = cs[1]
	_rel()
	P.riding = false; P.swing_hook = null; P.velocity = Vector3.ZERO; P.dash_t = 0.0; P.aim_hold = 0.0
	P.global_position = at + (Vector3(0, 4.0, 0) if nm.begins_with("land_") else Vector3(0, 0.05, 0))
	if P.cam.has_method("snap"): P.cam.snap(P)
	var A = P.apol
	if A: A.idle_t = 0.0; A.shot = ""; A.fidget_at = 9.0
	VI.reset()
	# on a deck: wait for it to come round, keep him on it
	await _frames(2)
	var t := 0.0
	var clips := {}
	var first_var := -1.0
	var head_i: int = P.skel.find_bone("head")
	var chest_i: int = P.skel.find_bone("chest")
	var prev_h := Basis(); var prev_c := Vector3.INF
	var hd := 0.0; var cm := 0.0; var n := 0; var turned := 0
	var looked := {}
	var tilt := 0.0; var ffl := 0.0; var deck := 0.0
	var talk_best := 999.0; var aim_err := 0.0; var aim_n := 0
	var said := false; var fired := false
	var bot: Node3D = null; var bot_seen := -1.0
	var idle_from := -1.0
	var nvar := 0; var prev_vk := ""; var last_var := -1.0; var gap_max := 0.0
	var dgn: Node = Game.main.get_node_or_null("Dodger")
	var dg: Node3D = dgn.get("drone") if dgn else null
	var shot_done := false
	while t < BOUT:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if nm.begins_with("talk_") and not said and t > 4.0:
			said = true
			var ids := ["sky_junk_found_1", "sky_junk_bots_1", "dock_intro_1", "sky_mast_climb_1"]
			for id in ids:
				if Game.say(id, true) > 0.0: break
		if nm.begins_with("bot_") and bot == null and t > 4.0:
			# a roller comes in from 24 m off to his left front: when does the head first go to it?
			var fw2: Vector3 = (P.model.global_basis * Vector3(0, 0, 1)); fw2.y = 0; fw2 = fw2.normalized()
			var bp := P.global_position + (fw2 + fw2.cross(Vector3.UP) * -0.8).normalized() * 24.0
			var fh2 := _floor_at(bp, 4.0, 8.0)
			if not fh2.is_empty(): bp = fh2.position
			bot = Game.main.spawn_bot("roller", bp + Vector3(0, 0.6, 0))
		if bot and is_instance_valid(bot) and bot_seen < 0.0 and VI.look_kind(P) == "bot":
			bot_seen = Vector2(bot.global_position.x - P.global_position.x, bot.global_position.z - P.global_position.z).length()
		if nm.begins_with("aim_"):
			if t > 3.0 and t < 4.0: Input.action_press("fire"); fired = true
			elif fired: Input.action_release("fire")
		if not P.grounded or Vector2(P.velocity.x, P.velocity.z).length() > 0.6: continue
		if idle_from < 0.0: idle_from = t; last_var = t
		var ca: String = P.cur_anim
		clips[ca] = float(clips.get(ca, 0.0)) + dt
		var vk: String = (A.shot if A and A.shot in ["m/look", "m/breath"] else "") + VI.fidget_kind()
		if vk != "" and vk != prev_vk:
			nvar += 1; gap_max = maxf(gap_max, t - last_var); last_var = t
		if vk != "": last_var = t
		prev_vk = vk
		if first_var < 0.0 and vk != "": first_var = t - idle_from
		if head_i >= 0:
			var hb: Basis = P.skel.get_bone_global_pose(head_i).basis.orthonormalized()
			if n > 0: hd += rad_to_deg((prev_h.inverse() * hb).get_rotation_quaternion().get_angle()) / dt
			prev_h = hb
		if chest_i >= 0:
			var co: Vector3 = P.skel.get_bone_global_pose(chest_i).origin
			if prev_c != Vector3.INF: cm += (co - prev_c).length() * P.skel.global_basis.get_scale().y * 1000.0 / dt
			prev_c = co
		n += 1
		if A and (absf(A.look_yaw) > 0.1 or absf(A.look_pitch) > 0.1): turned += 1
		var lk := VI.look_kind(P)
		looked[lk] = int(looked.get(lk, 0)) + 1
		var fh := _floor_at(P.global_position, 0.5, 1.0)
		if not fh.is_empty():
			tilt = maxf(tilt, rad_to_deg(acos(clampf((fh.normal as Vector3).y, -1, 1))))
			if fh.collider is AnimatableBody3D: deck = maxf(deck, P.get_platform_velocity().length())
		ffl = maxf(ffl, _foot_float())
		# talk: how close the head comes to facing Dodger while the line plays
		if said and Snd.talking() and dg and is_instance_valid(dg) and head_i >= 0:
			var hx: Transform3D = P.skel.global_transform * P.skel.get_bone_global_pose(head_i)
			var hf: Vector3 = (P.model.global_basis * Basis(Vector3.UP, A.look_yaw if A else 0.0) * Vector3(0, 0, 1)).normalized()
			var to: Vector3 = dg.global_position - hx.origin; to.y = 0
			hf.y = 0
			if to.length() > 0.5: talk_best = minf(talk_best, rad_to_deg(hf.normalized().angle_to(to.normalized())))
		if fired and P.aim_hold > 0.0 and A and Input.is_action_pressed("fire"):
			# the head keeps to the aim point while firing (vidle441 must not pull it away)
			var hx2: Transform3D = P.skel.global_transform * P.skel.get_bone_global_pose(head_i)
			var d: Vector3 = P.model.global_basis.inverse() * (P.aim_point - hx2.origin)
			var want := clampf(atan2(d.x, d.z), -1.0, 1.0)
			aim_err += absf(rad_to_deg(want - A.look_yaw)); aim_n += 1
		if shots != "" and not shot_done and t > SHOT_T:
			shot_done = true
			# a camera in front of him, a little to his left, at chest height: the chase camera only shows his back
			var c := Camera3D.new(); c.fov = 40.0
			P.get_parent().add_child(c)
			var fw: Vector3 = (P.model.global_basis * Vector3(0, 0, 1)); fw.y = 0; fw = fw.normalized()
			var lf := fw.cross(Vector3.UP)
			c.global_position = P.global_position + fw * 3.6 - lf * 1.4 + Vector3(0, 1.5, 0)
			c.look_at(P.global_position + Vector3(0, 1.2, 0), Vector3.UP)
			c.make_current()
			for k in 3: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [shots, nm, "off" if not VI.ON else "on"], 0.85)
			c.queue_free()
			if P.cam.has_method("snap"): P.cam.snap(P)
	_rel()
	var tot := 0.0
	for k in clips: tot += clips[k]
	var cl := []
	var ks := clips.keys(); ks.sort_custom(func(a, b): return clips[a] > clips[b])
	for k in ks: cl.append("%s %.0f%%" % [k, 100.0 * clips[k] / maxf(tot, 0.01)])
	var lk2 := []
	for k in looked: if k != "": lk2.append("%s %.0f%%" % [k, 100.0 * looked[k] / maxf(n, 1)])
	gap_max = maxf(gap_max, t - last_var)
	var ex := "vars %d, longest still %.1f s" % [nvar, gap_max]
	if nm.begins_with("talk_"): ex += "; dodger %s, head to dodger best %.0f deg" % ["here" if dg else "none", talk_best]
	if nm.begins_with("bot_"):
		ex += "; head first on the bot at %s" % (("%.1f m" % bot_seen) if bot_seen >= 0.0 else "never")
		if bot and is_instance_valid(bot): bot.queue_free()
	if nm.begins_with("aim_"): ex += "; head-aim err %.1f deg (%d ticks)" % [aim_err / maxf(aim_n, 1), aim_n]
	_row("%s\t%s\t%s\t%.1f\t%.1f\t%.0f%%\t%s\t%.1f\t%.3f\t%.1f\t%s" % [nm, ", ".join(cl), ("%.1f" % first_var) if first_var >= 0.0 else "none", hd / maxf(n, 1), cm / maxf(n, 1),
		100.0 * turned / maxf(n, 1), ", ".join(lk2), tilt, ffl, deck, ex])

var _feet: Array = []
func _foot_float() -> float:
	if _feet.is_empty():
		for b in ["foot.L", "foot.R", "mixamorig_LeftToeBase", "mixamorig_RightToeBase"]:
			var i: int = P.skel.find_bone(b)
			if i >= 0: _feet.append(i)
	var hi := 0.0
	var lo := INF
	for i in _feet:
		var w: Vector3 = P.skel.global_transform * P.skel.get_bone_global_pose(i).origin
		var h := _floor_at(w, 0.3, 1.5)
		if h.is_empty(): continue
		var g: float = w.y - (h.position as Vector3).y
		hi = maxf(hi, g); lo = minf(lo, g)
	return hi - (lo if lo != INF else 0.0)   # one foot over the other (0 on flat ground; a float on a slope)
