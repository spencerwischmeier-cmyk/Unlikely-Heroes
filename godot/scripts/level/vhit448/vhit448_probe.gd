extends Node
## vhit448 probe (`--vhit448-probe=<tsv>`, with --no-title --no-cutscenes --no-bots --no-capture --save=<x> --fixed-fps 60):
## Vesk takes hits (combat.hurt_player(n, from, force)) from his front / back / left / right in each state and tier, and his
## body is watched for 0.6 s. States: stand, run, air (jump), aim (fire held), wrench (a swing), rail (grinding),
## locked (input locked, as in a cutscene). Tiers (impact267's names): light (1 from 9 m: a shot), medium (1 from 2 m: a
## bump), heavy (2 from 2 m: a slam). Per hit: the clip after, the velocity change the hit made (must match on and off),
## body tilt peak (deg) and its settle time (s, back under 10% of peak), chest shift away from the hit (cm, + = away),
## head jolt (deg), and while aiming the gun's aim error peak over its pre-hit value (deg).
## `--vh448-only=<state,...>`  `--vh448-shots=<dir>` (xvfb: a side still at the peak)
var out := "user://vhit448.tsv"
var rows: PackedStringArray = []
var P: CharacterBody3D
var only: Array = []
var shots := ""
var spot := Vector3.INF
var rail_at := Vector3.INF
var rail_dir := Vector3.ZERO
const VH := preload("res://scripts/level/vhit448/vhit448.gd")
const DIRS := { front = 0.0, left = PI * 0.5, back = PI, right = -PI * 0.5 }
const TIERS := { light = [1, 9.0], medium = [1, 2.0], heavy = [2, 2.0] }
const STATES := ["stand", "run", "air", "aim", "wrench", "rail", "locked"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 300
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vhit448-probe="): out = a.substr(16)
		if a.begins_with("--vh448-only="): only = Array(a.substr(13).split(","))
		if a.begins_with("--vh448-shots="): shots = a.substr(14)
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[vhit448] ", s)

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _rel() -> void:
	for a in ["move_forward", "jump", "move_left", "move_right", "move_back", "dash", "fire", "melee"]: if InputMap.has_action(a): Input.action_release(a)

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _frames(240)
	P = Game.player
	Game.input_locked = false
	for g in Game.level.gates.keys(): Game.level.open_gate(g)
	# an open, flat stretch: the plaza middle (run 12 m forward without a wall)
	spot = _open_spot()
	var rs: Array = Game.level.get("rails") if Game.level.get("rails") != null else []
	var best := 0.0
	for i in rs.size(): Game.level.set_rail_locked(i, false)
	for r in rs:
		if float(r.length) > best:
			best = float(r.length)
			var a: Vector3 = r.path.to_global(r.curve.sample_baked(2.0)); var b: Vector3 = r.path.to_global(r.curve.sample_baked(3.0))
			rail_at = a + Vector3(0, 0.3, 0); rail_dir = (b - a).normalized()
	await _frames(30)
	_row("# vhit448 %s spot %s" % ["OFF" if not VH.ON else "on", spot])
	_row("state\ttier\tdir\tclip\tdv\ttilt_deg\tsettle_s\taway_cm\thead_deg\taim_deg\tback_deg\troll_deg\tvh_tier\tvh_twist")
	for st in STATES:
		if not only.is_empty() and not only.has(st): continue
		for tn in TIERS:
			for dn in DIRS:
				await _hit(st, tn, dn)
	_row("done")
	var fo := FileAccess.open(out, FileAccess.WRITE)
	if fo: fo.store_string("\n".join(rows) + "\n")
	get_tree().quit()

func _open_spot() -> Vector3:
	var ss := P.get_world_3d().direct_space_state
	for z in Game.level.zones:
		if String(z.id) != "plaza": continue
		var c := Vector3((z.rect as Rect2).get_center().x, 4.0, (z.rect as Rect2).get_center().y)
		for r in [0.0, 3.0, 6.0, 9.0]:
			for k in 8:
				var p := c + Vector3(sin(TAU * k / 8.0) * r, 0, cos(TAU * k / 8.0) * r)
				var q := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 8, 0)); q.collision_mask = 1; q.exclude = [P.get_rid()]
				var h := ss.intersect_ray(q)
				if h.is_empty() or (h.normal as Vector3).y < 0.97: continue
				var fp: Vector3 = h.position
				var ok := true
				for yaw in [0.0, PI * 0.5, PI, -PI * 0.5]:
					var q2 := PhysicsRayQueryParameters3D.create(fp + Vector3(0, 1.0, 0), fp + Vector3(0, 1.0, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 12.0); q2.collision_mask = 1; q2.exclude = [P.get_rid()]
					if not ss.intersect_ray(q2).is_empty(): ok = false
				if ok: return fp
	return P.global_position

func _gun() -> Node3D:
	for id in P.weapon_models:
		var h: Node3D = P.weapon_models[id]
		if h.visible: return h
	return null

func _aim_deg() -> float:
	var h := _gun()
	if h == null: return -1.0
	var mz: Vector3 = P._muzzle()
	var to: Vector3 = P.aim_point - mz
	if to.length() < 1.0: return -1.0
	return rad_to_deg(h.global_transform.basis.z.normalized().angle_to(to.normalized()))

func _hit(st: String, tn: String, dn: String) -> void:
	_rel()
	Game.input_locked = false
	P.riding = false; P.swing_hook = null; P.velocity = Vector3.ZERO; P.dash_t = 0.0; P.aim_hold = 0.0
	P.global_position = spot + Vector3(0, 0.05, 0)
	P.face_yaw = PI if shots != "" else 0.0   # stills: face away from the plaza fountain so the side camera sees him
	if P.cam.get("yaw") != null: P.cam.yaw = 0.0; P.cam.pitch = 0.0
	if P.cam.has_method("snap"): P.cam.snap(P)
	Game.combat.hull = Game.combat.max_hull; Game.combat.invuln = 0.0
	await _frames(30)
	var t := 0.0
	var pre_t := 0.6
	match st:
		"run": Input.action_press("move_forward")
		"aim": Input.action_press("fire")
		"rail":
			if rail_at == Vector3.INF: _row("%s\t%s\t%s\tn/a (no rail)" % [st, tn, dn]); return
			P.global_position = rail_at; P.velocity = rail_dir * 10.0 + Vector3(0, -2, 0); pre_t = 0.4
		"locked": Game.input_locked = true
	while t < pre_t:
		await get_tree().physics_frame; t += get_physics_process_delta_time()
		if P.cam.get("yaw") != null and st != "rail": P.cam.yaw = P.face_yaw
		if st == "air" and t > 0.25 and t < 0.3: Input.action_press("jump")
		if st == "air" and t > 0.35: Input.action_release("jump")
		if st == "wrench" and t > 0.45 and t < 0.5: Input.action_press("melee")
		if st == "wrench" and t > 0.55: Input.action_release("melee")
	var fy: float = P.face_yaw
	var a: float = fy + DIRS[dn]
	var from: Vector3 = P.global_position + Vector3(sin(a), 0.9, cos(a)) * float(TIERS[tn][1])
	var away := Vector3(-sin(a), 0, -cos(a))
	var chest_i: int = P.skel.find_bone("chest"); var head_i: int = P.skel.find_bone("head")
	var c0: Vector3 = (P.skel.global_transform * P.skel.get_bone_global_pose(chest_i)).origin - P.global_position
	var h0: Basis = P.skel.get_bone_global_pose(head_i).basis.orthonormalized()
	var r0: Vector3 = P.body.rotation
	var aim0 := _aim_deg()
	var v0: Vector3 = P.velocity
	Game.combat.hurt_player(int(TIERS[tn][0]), from, true)
	var dv := (P.velocity - v0).length()
	var tilt := 0.0; var tilt_t := 0.0; var settle := 0.0; var aw := 0.0; var hd := 0.0; var aimx := 0.0
	var clip := ""
	var bk := 0.0; var rl := 0.0; var tw := 0.0
	var tt := 0.0
	var shot_done := false
	while tt < 0.6:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time(); tt += dt
		if clip == "" and tt > 0.05: clip = str(P.cur_anim)
		var dr: Vector3 = P.body.rotation - r0
		var tl := rad_to_deg(Vector2(dr.x, dr.z).length())
		if tl > tilt: tilt = tl; tilt_t = tt
		if absf(dr.x) > absf(bk): bk = dr.x
		if absf(dr.z) > absf(rl): rl = dr.z
		if VH.ON and absf(VH.applied.z) > absf(tw): tw = VH.applied.z
		if tl > tilt * 0.1: settle = tt
		var c1: Vector3 = (P.skel.global_transform * P.skel.get_bone_global_pose(chest_i)).origin - P.global_position
		var d := c1 - c0; d.y = 0
		var w := d.dot(away) * 100.0
		if absf(w) > absf(aw): aw = w
		var hb: Basis = P.skel.get_bone_global_pose(head_i).basis.orthonormalized()
		hd = maxf(hd, rad_to_deg((h0.inverse() * hb).get_rotation_quaternion().get_angle()))
		if st == "aim" and aim0 >= 0.0:
			var ad := _aim_deg()
			if ad >= 0.0: aimx = maxf(aimx, ad - aim0)
		if shots != "" and not shot_done and tt >= 0.1 and tn == "heavy" and dn in ["front", "left"] and st in ["stand", "aim"]:
			shot_done = true
			await _still("%s_%s_%s_%s" % [st, tn, dn, "on" if VH.ON else "off"])
	_rel()
	Game.input_locked = false
	_row("%s\t%s\t%s\t%s\t%.2f\t%.1f\t%.2f\t%.1f\t%.1f\t%s\t%.1f\t%.1f\t%s\t%.1f" % [st, tn, dn, clip, dv, tilt, settle, aw, hd, ("%.1f" % aimx) if st == "aim" else "-",
		-rad_to_deg(bk), rad_to_deg(rl), VH.tier_name() if VH.ON else "-", tw])

func _still(tag: String) -> void:
	var c := Camera3D.new(); c.fov = 40.0
	P.get_parent().add_child(c)
	var fw: Vector3 = Vector3(sin(P.face_yaw), 0, cos(P.face_yaw))
	var rt := fw.cross(Vector3.UP)
	# the first of front-right / front-left / front / back-right with a clear view of his chest (the plaza fountain sits on one side)
	var look := P.global_position + Vector3(0, 1.1, 0)
	var space: PhysicsDirectSpaceState3D = P.get_world_3d().direct_space_state
	c.global_position = look + fw * 3.6 + Vector3(0, 0.3, 0)
	for o in [rt * 2.6 + fw * 2.6, -rt * 2.6 + fw * 2.6, fw * 3.6, rt * 2.6 - fw * 2.6]:
		var at: Vector3 = look + o + Vector3(0, 0.3, 0)
		var q := PhysicsRayQueryParameters3D.create(look, at); q.exclude = [P.get_rid()]
		if space.intersect_ray(q).is_empty(): c.global_position = at; break
	c.look_at(P.global_position + Vector3(0, 1.1, 0), Vector3.UP)
	var game_cam := get_viewport().get_camera_3d()
	var xf := c.global_transform
	# the camera rig and the lens scripts move whatever camera is current, so pin ours just before each draw
	var pin := func():
		c.current = true; c.global_transform = xf
	RenderingServer.frame_pre_draw.connect(pin)
	pin.call()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var cur := c.get_viewport().get_camera_3d()
	print("[vhit448] still %s cam %s at %s (wanted %s)" % [tag, cur.name if cur else "-", cur.global_position if cur else Vector3.ZERO, xf.origin])
	c.get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [shots, tag], 0.85)
	RenderingServer.frame_pre_draw.disconnect(pin)
	c.current = false
	if game_cam: game_cam.current = true
	c.queue_free()
