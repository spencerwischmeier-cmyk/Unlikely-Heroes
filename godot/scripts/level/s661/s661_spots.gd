extends "res://scripts/level/swing380/swing380_probe.gd"
## s661 (`--s661-spots`, headless, with the swing380 probe's usual flags): every spot he can stand on from which a swing hook can be
## taken toward its route's landing, not only the routes' launch ledges. A STEP grid round each hook, every floor under it; per spot a
## press from a stand and a press on the run (8.4 m/s at the hook), started by player.gd's own _start_swing (nothing is simulated).
## One `[s661]` line per press: `under` / `flat` (how far below and beside the hook the swing starts), the arc, and whether some
## release reaches the target (as swing501_audit: `first` hooks the next hook, `last` hooks the landing area against the level).
## `down` = where the automatic release comes down (`void` = no floor under it).
const A501 := preload("res://scripts/level/swing501/swing501_audit.gd")
const STEP := 1.5
const RUN := 8.4
var play := OS.get_cmdline_user_args().has("--s661-play")   # play each spot for real instead (one attempt per spot, see _play)
var part := _arg("--s661-part", "0/1").split_floats("/")   # share of the spots, for running in parallel
var _spots := []
const REACH := 17.5   # trav153_hook RANGE
var off_line := deg_to_rad(float(_arg("--s661-angle", "60")))   # only swings that head within this of the route's way on

func _run() -> void:
	await _frames(240)
	var pl = Game.player
	pl.set_physics_process(false)
	var m := _arg("--s661-map", "")   # dev, `x0,z0,x1,z1,top`: floor heights
	if m != "":
		var b := m.split_floats(",")
		for z in range(int(b[1]), int(b[3]) + 1):
			var row := "z %d:" % z
			for x in range(int(b[0]), int(b[2]) + 1):
				var f := _floor(x, z, b[4])
				row += "  --- " if f == Vector3.INF else " %5.1f" % f.y
			print("[s661] ", row)
		get_tree().quit(); return
	var S495 = load("res://scripts/level/swing495/swing495.gd"); var S463 = load("res://scripts/level/swing463/swing463.gd")
	var cases := _cases()
	for k in cases:
		if only_case != "" and not (only_case.split(",") as Array).has(k): continue
		var c: Array = cases[k]
		var rect: Rect2 = c[4]; var y: float = c[3]; var start: Vector3 = c[0]
		var near: Array = L.hooks.filter(func(h): return Vector2(h.global_position.x - start.x, h.global_position.z - start.z).length() <= 30.0)
		var ctr := rect.get_center()
		near.sort_custom(func(a, b): return Vector2(a.global_position.x, a.global_position.z).distance_to(ctr) > Vector2(b.global_position.x, b.global_position.z).distance_to(ctr))
		var last: Node3D = near[-1]
		for h in near:
			var N: Vector3 = h.global_position
			var to: Vector3 = Vector3(ctr.x, N.y, ctr.y) if h == last else last.global_position
			var way := Vector3(to.x - N.x, 0, to.z - N.z).normalized()
			var n := int(REACH / STEP)
			for ix in range(-n, n + 1):
				for iz in range(-n, n + 1):
					var x := N.x + ix * STEP; var z := N.z + iz * STEP
					var d := Vector3(-ix, 0, -iz) * STEP
					if d.length() < 0.1 or d.normalized().dot(way) < cos(off_line): continue
					var top := N.y - 1.0
					while top > N.y - REACH:
						var f := _floor(x, z, top)
						if f == Vector3.INF or f.y < N.y - REACH: break
						top = f.y - 2.0
						if play: _spots.append([k, h, last, f + Vector3(0, 0.05, 0), d.normalized(), rect, y])
						else: _spot(pl, S463, S495, k, h, last, f + Vector3(0, 0.05, 0), d.normalized(), rect, y, L.hooks.find(h))
			await get_tree().physics_frame
	var at := _arg("--s661-at", "")   # `x,z;x,z`: only these spots
	if at != "": _spots = _spots.filter(func(q): return Array(at.split(";")).any(func(w): return Vector2(q[3].x, q[3].z).distance_to(Vector2(float(w.get_slice(",", 0)), float(w.get_slice(",", 1)))) < 0.2))
	if play:
		pl.set_physics_process(true); Game.input_locked = false
		for i in _spots.size():
			if i % int(part[1]) == int(part[0]): await _play(pl, _spots[i])
	print("[s661] done")
	get_tree().quit()

func _spot(pl, S463, S495, chain: String, h: Node3D, last: Node3D, at: Vector3, dir: Vector3, rect: Rect2, y: float, hi: int) -> void:
	for v_in in [0.0, RUN]:
		pl.global_position = at; pl.face_yaw = atan2(dir.x, dir.z); Game.cam.yaw = pl.face_yaw
		pl.velocity = dir * v_in; pl.vis_off = Vector3.ZERO; pl.swing_hook = null; pl.grounded = true
		for m in [&"s380_rel", &"s495_rel"]: if pl.has_meta(m): pl.remove_meta(m)
		pl.s232 = {}
		if _body_clip(pl) or preload("res://scripts/level/trav153/trav153_hook.gd").find(pl, L) != h: return
		pl._start_swing(h)
		if pl.swing_hook != h: return
		var N := h.global_position
		var dirv: Vector3 = pl.swing_dirv; var Ln: float = pl.swing_L; var A: float = pl.swing_A
		var k0: float = pl.swing_t0 / 1.05; var rk: float = S495.rel_k(pl, 0.8)
		var ks := PackedStringArray(); var auto := false
		var kk := minf(k0 + 0.24, rk)
		while true:
			var ok := false
			if h == last: ok = S463._on(S495._flight(S463, pl, N, dirv, Ln, A, y, kk), rect, y)
			else:
				var r: Array = A501._rel(N, dirv, Ln, A, kk)
				ok = A501._takes(r[0], r[1], last.global_position, y - 3.0)
			if ok: ks.append("%.2f" % kk)
			if kk >= rk - 1e-4: auto = ok; break
			kk = minf(kk + 0.04, rk)
		var dn: Vector3 = _fall(pl, A501._rel(N, dirv, Ln, A, rk))
		print("[s661] chain=%s hook=%d kind=%s v=%.0f at=%.1f,%.1f,%.1f under=%.1f flat=%.1f A=%.0f L=%.1f any=%s auto=%s ks=%s down=%s" % [chain, hi, "last" if h == last else "first", v_in, at.x, at.y, at.z, N.y - at.y, Vector2(N.x - at.x, N.z - at.z).length(), rad_to_deg(A), Ln, ks.size() > 0, auto, (ks[0] + ".." + ks[-1]) if ks.size() > 0 else "-", ("%.1f,%.1f,%.1f" % [dn.x, dn.y, dn.z]) if dn != Vector3.INF else "void"])
		pl.swing_hook = null

## where the release flight first meets a floor, walls ignored
func _fall(pl, r: Array) -> Vector3:
	var pos: Vector3 = r[0]; var v: Vector3 = r[1]
	for i in 120:
		v.y = maxf(v.y - 28.0 / 30.0, -30.0)
		var prev := pos; pos += v / 30.0
		if v.y >= 0.0: continue
		var q := PhysicsRayQueryParameters3D.create(prev + Vector3(0, 0.2, 0), pos); q.collision_mask = 1; q.exclude = [pl.get_rid()]
		var hit: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit.normal.y > 0.7: return hit.position
	return Vector3.INF

## one real try from a spot: he stands there facing the hook, runs at it and presses after `--s661-wait` s (default 0.1); the camera
## turns to the next hook, then to the landing; the next hook is pressed as soon as it is offered. `end`: route (on the route's landing),
## floor (came down somewhere else), void (fell)
func _play(pl, s: Array) -> void:
	var h: Node3D = s[1]; var last: Node3D = s[2]; var at: Vector3 = s[3]; var dir: Vector3 = s[4]; var rect: Rect2 = s[5]; var y: float = s[6]
	var yaw := atan2(dir.x, dir.z)
	for a in ["move_forward", "hook"]: Input.action_release(a)
	pl.riding = false; pl.swing_hook = null; pl.rope.visible = false; pl.h81 = {}; pl.vault_dur = 0.0; pl.slam = 0; pl.jumps = 0; pl.s232 = {}
	pl.respawn_pos = at
	pl.global_position = at; if _body_clip(pl): return
	for i in 30:
		pl.global_position = at; pl.velocity = Vector3.ZERO; pl.face_yaw = yaw; pl.vis_off = Vector3.ZERO; Game.cam.yaw = yaw
		await get_tree().physics_frame
	if pl.hook_target != h: return
	var wait := float(_arg("--s661-wait", "0.1"))
	Input.action_press("move_forward")
	var t := 0.0; var used := []; var was: Node3D = null; var press_t := -1.0; var gr := 0; var air := false; var end := "timeout"; var arcs := ""; var jump := 0.0; var lens := 0.0; var pb: Vector3 = at; var pl0 := Vector3.INF
	while t < 9.0:
		var vb: Vector3 = pl.velocity
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time(); t += dt
		var p: Vector3 = pl.global_position
		if pl.swing_hook != null and pl.swing_hook != was:
			used.append(L.hooks.find(pl.swing_hook)); arcs += " h%d:u%.1f,A%.0f,L%.1f" % [used[-1], pl.swing_hook.global_position.y - p.y, rad_to_deg(pl.swing_A), pl.swing_L]
			if trace: print("   [att] at=%s v_before=%s rel=%s" % [p, vb, pl.global_position - pl.swing_hook.global_position])
			air = true
		# the drawn body's and the lens's biggest one-tick step beyond his own speed, from the second swing on
		var body: Vector3 = p + (pl.vis_off as Vector3); var ln: Vector3 = (Game.cam.camera as Node3D).global_position
		if used.size() == 2: jump = maxf(jump, (body - pb).length() - maxf(vb.length(), pl.velocity.length()) * dt); lens = maxf(lens, ((ln - pl0) - (body - pb)).length())
		pb = body; pl0 = ln
		if trace and was != null and pl.swing_hook == null: print("   [rel] at=%s v=%s" % [p, pl.velocity])
		if OS.get_cmdline_user_args().has("--s661-path") and used.size() == 2: print("   [p] %s v=%s gr=%s wall=%s h81=%s" % [p.snapped(Vector3.ONE * 0.01), pl.velocity.snapped(Vector3.ONE * 0.1), pl.grounded, pl.is_on_wall(), str(pl.h81.keys())])
		was = pl.swing_hook
		if not used.is_empty():
			var goal: Vector3 = Vector3(rect.get_center().x, 0, rect.get_center().y) if used.has(L.hooks.find(last)) else last.global_position
			yaw = atan2(goal.x - p.x, goal.z - p.z)
			Game.cam.yaw += clampf(angle_difference(Game.cam.yaw, yaw), -6.0 * dt, 6.0 * dt)
		if Input.is_action_pressed("hook"):
			if t > press_t + 0.05: Input.action_release("hook")
		elif pl.swing_hook == null and pl.hook_target != null and not used.has(L.hooks.find(pl.hook_target)) and t > wait and t > press_t + 0.12 and used.size() < 2:
			Input.action_press("hook"); press_t = t
		if p.y < minf(at.y, y) - 14.0 or (air and p.distance_to(at) < 0.5 and pl.swing_hook == null and t > 1.5): end = "void"; break
		gr = gr + 1 if pl.grounded and pl.swing_hook == null else 0
		if air and gr >= 4: end = "route" if rect.grow(0.3).has_point(Vector2(p.x, p.z)) and absf(p.y - y) < 2.0 else "floor"; break
		if not air and p.distance_to(at) > 20.0: end = "none"; break
	for a in ["move_forward", "hook"]: Input.action_release(a)
	var q: Vector3 = pl.global_position
	print("[s661] PLAY chain=%s hook=%d at=%.1f,%.1f,%.1f under=%.1f flat=%.1f end=%s land=%.1f,%.1f,%.1f used=%s%s body_jump=%.2f lens_jump=%.2f" % [s[0], L.hooks.find(h), at.x, at.y, at.z, h.global_position.y - at.y, Vector2(h.global_position.x - at.x, h.global_position.z - at.z).length(), end, q.x, q.y, q.z, str(used).replace(" ", ""), arcs, jump, lens])
	pl.swing_hook = null; pl.rope.visible = false
