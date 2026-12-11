extends Node
## swing232 probe (`--swing232-probe`, headless, --no-title --no-bots --no-cutscenes --no-capture --save=<x>;
## `--swing232-hooks=0,3` limits the hooks, `--swing232-quick` = fewer spots). For EVERY hook in level 1 it takes the real
## ledges within reach (floor spots, 8 directions) and, from each, fires the swing from: foot (standing), run (8 m/s), jump
## (mid-jump, rising), dash (dash_t live, 16 m/s) and, for rails, a jump-off at speed from points along each rail near the hook.
## The camera is aligned with the way Vesk moves (what the game camera does). Each shot is logged:
##   HIT  = hook acquired, press attached, swing ran and Vesk came down on a floor (landing xyz printed in verbose)
##   MISS = why: range / too_close / too_low / camera (behind the cone) / hidden / other, plus line_blocked (the line
##          from his hand to the hook crosses solid) and arc_blocked (the swing's arc sweeps through solid)
##   FALL = attached but he did not land on floor (fell below the launch spot)
## Prints one line per hook and a table; `[swing232] TOTAL` at the end.
var L
var verbose := false
var trace := false
var only_case := ""
var only_var := ""

func _ready() -> void:
	L = get_parent()
	verbose = OS.get_cmdline_user_args().has("--swing232-verbose")
	trace = OS.get_cmdline_user_args().has("--swing232-trace")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--swing232-only="): only_case = a.substr(16).get_slice(":", 0); only_var = a.substr(16).get_slice(":", 1)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _floor(x: float, z: float, top: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - 70.0, z)); q.collision_mask = 1
	var h: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or h.normal.y < 0.9: return Vector3.INF
	return h.position

func _ledges(hp: Vector3) -> Array:
	var best := {}
	var gx := -18.0
	while gx <= 18.0:
		var gz := -18.0
		while gz <= 18.0:
			var f := _floor(hp.x + gx, hp.z + gz, hp.y - 1.0)
			gz += 1.5
			if f == Vector3.INF: continue
			var d := f.distance_to(hp)
			if d < 3.0 or d > 17.5 or hp.y - f.y < 1.2: continue
			var q := PhysicsRayQueryParameters3D.create(f + Vector3(0, 0.1, 0), f + Vector3(0, 2.0, 0)); q.collision_mask = 1
			if not L.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): continue
			var ring := 0
			for o in [Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
				var g := _floor(f.x + o.x, f.z + o.y, f.y + 0.6)
				if g != Vector3.INF and absf(g.y - f.y) < 0.15: ring += 1
			if ring < 4: continue
			var sec := int(floor((atan2(f.z - hp.z, f.x - hp.x) + PI) / (TAU / 8.0))) % 8
			if not best.has(sec) or d < (best[sec] as Vector3).distance_to(hp): best[sec] = f
		gx += 1.5
	return best.values()

func _ray(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1
	return not L.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## the swing's arc as player.gd flies it (position set straight, no collision): does it pass through solid?
func _arc_blocked(pl, h: Node3D, from: Vector3) -> bool:
	var d := h.global_position - from
	var dirv := Vector3(d.x, 0, d.z).normalized()
	var Lh := d.length(); var A := atan2(Vector2(d.x, d.z).length(), d.y)
	var prev := from + Vector3(0, 0.9, 0)
	var k := 0.0
	while k <= 0.8:
		var th := -A * cos(PI * k)
		var p := h.global_position + dirv * Lh * sin(th) + Vector3(0, -Lh * cos(th), 0) + Vector3(0, 0.9, 0)
		if k > 0.05 and _ray(prev, p): return true
		prev = p; k += 0.04
	return false

func _why(pl, h: Node3D) -> String:
	var hp := h.global_position
	if not h.is_visible_in_tree(): return "hidden"
	var d: Vector3 = hp - pl.global_position
	var dist: float = d.length()
	if dist > 17.5: return "range"
	if dist < 3.0: return "too_close"
	if d.y < 1.2: return "too_low"
	var flat := Vector3(d.x, 0, d.z).normalized()
	var best := -1.0
	var cam_look: Vector3 = pl.cam.aim_dir(); cam_look.y = 0
	for v in [cam_look.normalized(), Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw)), Vector3(pl.velocity.x, 0, pl.velocity.z).normalized()]:
		best = maxf(best, flat.dot(v))
	if best < -0.17: return "camera"
	if pl.hook_target != null and pl.hook_target != h: return "other_hook"
	return "other"

func _spots(hp: Vector3) -> Array:
	var out := []
	for fl in _ledges(hp):
		out.append({kind = "ledge", pos = fl, vel_dir = Vector3(hp.x - fl.x, 0, hp.z - fl.z).normalized()})
	if OS.get_cmdline_user_args().has("--swing232-quick"): return out
	for r in L.rails:
		var c: Curve3D = r.curve
		var u := 0.0
		var best = null; var bd := 1e9
		while u < c.get_baked_length():
			var p: Vector3 = r.path.to_global(c.sample_baked(u))
			var d := p.distance_to(hp)
			var dy := hp.y - p.y
			if d >= 4.0 and d <= 17.0 and dy >= 1.6 and d < bd:
				var p2: Vector3 = r.path.to_global(c.sample_baked(minf(u + 1.0, c.get_baked_length())))
				var tan := (p2 - p); tan.y = 0
				if tan.length() > 0.1: best = {kind = "rail", pos = p, vel_dir = tan.normalized()}; bd = d
			u += 2.0
		if best != null: out.append(best)
	return out

func _modes(sp: Dictionary) -> Array:
	if sp.kind == "rail": return ["rail"]
	return ["foot", "run", "jump", "dash"]

func _setup(pl, sp: Dictionary, mode: String, hp: Vector3) -> void:
	var dir: Vector3 = sp.vel_dir
	var yaw := atan2(dir.x, dir.z)
	pl.riding = false; pl.swing_hook = null; pl.rope.visible = false; pl.h81 = {}
	pl.vault_dur = 0.0; pl.dash_cd = 0.0; pl.dash_t = 0.0; pl.slam = 0
	var pos: Vector3 = sp.pos + Vector3(0, 0.05, 0)
	var vel := Vector3.ZERO
	match mode:
		"run": vel = dir * 8.0
		"jump": pos += Vector3(0, 1.5, 0); vel = dir * 8.0 + Vector3(0, 4.0, 0); pl.jumps = 1
		"dash": vel = dir * 16.0; pl.dash_t = 0.16
		"rail": vel = dir * 16.0 + Vector3(0, 6.0, 0); pos += Vector3(0, 1.0, 0); pl.jumps = 1
	pl.global_position = pos; pl.velocity = vel; pl.face_yaw = yaw; Game.cam.yaw = yaw

func _shoot(pl, h: Node3D, sp: Dictionary, mode: String) -> Dictionary:
	var hp := h.global_position
	_setup(pl, sp, mode, hp)
	var dir: Vector3 = sp.vel_dir
	var yaw := atan2(dir.x, dir.z)
	var start: Vector3 = pl.global_position
	var vel0: Vector3 = pl.velocity
	# a few frames of approach with the game running (position held for foot/run, free for air modes)
	for i in 3:
		await get_tree().physics_frame
		Game.cam.yaw = yaw
		if mode == "foot" or mode == "run" or mode == "dash":
			pl.global_position = start; pl.velocity = vel0 if mode != "foot" else Vector3.ZERO
			if mode == "dash": pl.dash_t = 0.16
	var res := {mode = mode, hit = false, fired = false, why = "", fell = false, land = Vector3.ZERO, target_ok = pl.hook_target == h, other = pl.hook_target != null and pl.hook_target != h}
	if pl.hook_target == null:
		# the press is buffered 0.25 s: give the game that long (airborne modes keep moving)
		Input.action_press("hook"); await _frames(2); Input.action_release("hook")
		await _frames(2)
	else:
		Input.action_press("hook"); await _frames(2); Input.action_release("hook"); await get_tree().physics_frame
	if pl.swing_hook == null:
		res.why = _why(pl, h)
		res.line_blocked = _ray(pl.global_position + Vector3(0, 1.2, 0), hp)
		return res
	var att: Node3D = pl.swing_hook
	res.attached = att == h
	res.fired = true
	res.arc_blocked = _arc_blocked(pl, att, start)
	res.line_blocked = _ray(pl.global_position + Vector3(0, 1.2, 0), att.global_position)
	# fly it out, natural release, holding forward; then wait for a landing
	Input.action_press("move_forward")
	var t := 0.0; var grounded_n := 0
	var floor_y: float = sp.pos.y
	while t < 6.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		Game.cam.yaw = atan2(att.global_position.x - start.x, att.global_position.z - start.z)
		if pl.swing_hook == null and pl.grounded:
			grounded_n += 1
			if grounded_n > 6: break
		else: grounded_n = 0
		if pl.global_position.y < floor_y - 14.0:
			res.fell = true; break
	Input.action_release("move_forward")
	if pl.swing_hook == null and not pl.grounded and not res.fell: res.fell = true
	res.land = pl.global_position
	res.fired = true
	res.hit = not res.fell
	pl.swing_hook = null; pl.rope.visible = false
	return res

func _run_sectors() -> void:
	await _frames(200)
	var pl = Game.player
	Game.input_locked = false
	pl.set_physics_process(true)
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--swing232-hooks="): for s in a.substr(17).split(","): only.append(int(s))
	var T := {}   # mode -> [n, hit]
	var tot := 0; var tot_hit := 0
	var out := []
	for hi in L.hooks.size():
		if not only.is_empty() and not only.has(hi): continue
		var h: Node3D = L.hooks[hi]
		if not is_instance_valid(h): continue
		var hp := h.global_position
		var n := 0; var hit := 0; var whys := {}; var lb := 0; var ab := 0; var fell_at := []; var wrong := 0; var landed := 0; var landed_sp := {}; var landed_sec := {}
		var spots := _spots(hp)
		for sp in spots:
			for mode in _modes(sp):
				var r: Dictionary = await _shoot(pl, h, sp, mode)
				n += 1
				if not T.has(mode): T[mode] = [0, 0]
				T[mode][0] += 1
				if r.fired:
					hit += 1; T[mode][1] += 1
					if not r.get("attached", false): wrong += 1
					if r.hit: landed += 1
					else: fell_at.append("(%.0f,%.0f,%.0f)%s" % [sp.pos.x, sp.pos.y, sp.pos.z, mode]); if not landed_sec.has(sp.pos): pass
					if r.hit: landed_sp[sp.pos] = true
					if r.get("arc_blocked", false): ab += 1
				else:
					var w: String = r.why if r.why != "" else "other"
					whys[w] = whys.get(w, 0) + 1
					if r.get("line_blocked", false): lb += 1
				if verbose: print("   [swing232-shot] hook %d %s %s from (%.1f,%.1f,%.1f): %s land=(%.1f,%.1f,%.1f) arc_blocked=%s line_blocked=%s" % [hi, sp.kind, mode, sp.pos.x, sp.pos.y, sp.pos.z, ("FIRED" if r.fired else "MISS " + r.why) + (" landed" if r.hit else ""), r.land.x, r.land.y, r.land.z, r.get("arc_blocked", false), r.get("line_blocked", false)])
				pl.global_position = sp.pos + Vector3(0, 0.05, 0); pl.velocity = Vector3.ZERO
				await _frames(2)
		tot += n; tot_hit += hit
		print("[swing232] hook %d (%.1f,%.1f,%.1f): fired %d/%d (%.0f%%) wrong_hook=%d landed %d/%d misses=%s arc_blocked=%d line_blocked_on_miss=%d spots_that_land=%d/%d" % [hi, hp.x, hp.y, hp.z, hit, n, 100.0 * hit / maxf(1, n), wrong, landed, hit, str(whys), ab, lb, landed_sp.size(), spots.size()])
	print("[swing232] BY MODE (shots, fired): ", T)
	print("[swing232] TOTAL fired %d/%d (%.1f%%)" % [tot_hit, tot, 100.0 * tot_hit / maxf(1, tot)])
	get_tree().quit()

const CHAINS := ["hooks_gd_grove", "hooks_mast", "hooks_gardens", "hooks_docks"]

## the traversal table's four hook chains with their real start ledge and landing rect, in final world coordinates
func _cases() -> Dictionary:
	var S := preload("res://scripts/level/layout/spread.gd")
	var mv := {}
	for k in ["dj", "dj_short", "glide", "sj", "hooks2", "run", "vault"]: mv[k] = []
	var cases := {}
	for f in preload("res://scripts/level/areas.gd").files():
		var sc: Script = load(f)
		if sc.has_method("traversal_cases"): cases.merge(sc.traversal_cases(mv), true)
	var out := {}
	for k in CHAINS:
		if not cases.has(k): continue
		var c: Array = cases[k].duplicate()
		if not (c.size() > 5 and c[5]):
			var o: Vector3 = S.at(c[0]) - c[0]
			c[0] = c[0] + o; c[4] = S.shift_rect(c[4], o)
		out[k] = c
	return out

func _held(on: bool, acts: Array) -> void:
	for a in acts:
		if on: Input.action_press(a)
		else: Input.action_release(a)

## one realistic attempt at a chain. variant: foot / run / jump / dash / late / cam70 / camlag / air2 (second hook only, from a release)
func _attempt(pl, c: Array, variant: String) -> Dictionary:
	var start: Vector3 = c[0]
	var yaw: float = c[1]
	var rect: Rect2 = c[4]
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var back := 0.0
	match variant:
		"run", "jump", "dash", "late", "cam70", "camlag", "chain", "single": back = 5.0
	var sp: Vector3 = start - dir * back
	# floor under the back-step (stay on the same level)
	var fl := _floor(sp.x, sp.z, start.y + 1.0)
	if fl != Vector3.INF and absf(fl.y - start.y) < 0.6: sp = fl + Vector3(0, 0.05, 0)
	else: sp = start
	pl.riding = false; pl.swing_hook = null; pl.rope.visible = false; pl.h81 = {}
	pl.vault_dur = 0.0; pl.dash_cd = 0.0; pl.dash_t = 0.0; pl.slam = 0; pl.jumps = 0
	pl.global_position = sp; pl.velocity = Vector3.ZERO; pl.respawn_pos = start
	pl.face_yaw = yaw
	var cam_off := 0.0
	if variant == "cam70": cam_off = deg_to_rad(70.0)
	Game.cam.yaw = yaw + cam_off
	await _frames(3)
	var res := {variant = variant, swings = 0, first_why = "", end = Vector3.ZERO, ok = false, fired1 = false, fired2 = false}
	var t := 0.0; var last_press := -1.0
	var swings := 0; var jumped := false; var dashed := false; var fall_y: float = start.y - 25.0
	var ever_target := false
	var rel_t := -1.0
	Input.action_release("hook")
	Input.action_press("move_forward")   # (every variant holds forward, as the traversal bot and a player steering in the air do)
	while t < 9.0:
		var dt := get_physics_process_delta_time()
		await get_tree().physics_frame
		t += dt
		if trace and int(t * 10) != int((t - dt) * 10): print("   t=%.1f pos=(%.1f,%.1f,%.1f) v=(%.1f,%.1f,%.1f) gr=%s tgt=%s swing=%s" % [t, pl.global_position.x, pl.global_position.y, pl.global_position.z, pl.velocity.x, pl.velocity.y, pl.velocity.z, pl.grounded, L.hooks.find(pl.hook_target) if pl.hook_target else -1, L.hooks.find(pl.swing_hook) if pl.swing_hook else -1])
		var flat := Vector3(pl.global_position.x - sp.x, 0, pl.global_position.z - sp.z)
		# camera: aligned to the heading (cam70 pinned 70 deg off; camlag turns the camera 60 deg off the moment the press is due)
		if swings == 0: Game.cam.yaw = yaw + cam_off + (deg_to_rad(60.0) if variant == "camlag" and pl.hook_target != null else 0.0)
		elif pl.swing_hook != null: Game.cam.yaw = yaw
		if variant == "cam70" and swings == 0 and pl.swing_hook == null and pl.grounded:
			pl.velocity.x = dir.x * 8.0; pl.velocity.z = dir.z * 8.0   # (the stick is camera-relative: hold his run on the heading)
		if variant == "jump" and not jumped and pl.grounded and flat.length() > 3.5:
			Input.action_press("jump"); jumped = true
		elif jumped and Input.is_action_pressed("jump") and not pl.grounded and t > 0.0: pass
		if Input.is_action_pressed("jump") and pl.swing_hook == null and jumped and not pl.grounded: Input.action_release("jump")
		if variant == "dash" and not dashed and flat.length() > 1.0:
			Input.action_press("dash"); dashed = true
		elif dashed and Input.is_action_pressed("dash"): Input.action_release("dash")
		if swings == 0 and pl.hook_target != null: ever_target = true
		# press as soon as the prompt shows (late: only once within 6 m of the first hook on the ground)
		var h0: Node3D = L.hooks[int(c[7])] if c.size() > 7 else null
		var near_ok := true
		if variant == "late" and swings == 0: near_ok = Vector2(pl.global_position.x - h0.global_position.x, pl.global_position.z - h0.global_position.z).length() < 6.5
		# chain: a player who presses again during the first swing, a little before letting go
		if variant == "chain" and swings == 1 and pl.swing_hook != null and pl.swing_t - pl.swing_t0 > 0.5 and not Input.is_action_pressed("hook") and last_press < t - 0.3:
			Input.action_press("hook"); last_press = t
		elif variant == "chain" and swings == 1 and pl.swing_hook != null: pass
		elif swings < (1 if variant == "single" else 2) and pl.swing_hook == null and pl.hook_target != null and near_ok and t > last_press + 0.12 and (swings == 0 or t > rel_t + 0.1):
			Input.action_press("hook"); last_press = t
			# did the press attach? (judged next frame)
		elif Input.is_action_pressed("hook") and t > last_press + 0.05: Input.action_release("hook")
		if pl.swing_hook != null and swings == swings and not res.get("in_swing", false):
			swings += 1; res.in_swing = true
			var hv0 := Vector2(pl.velocity.x, pl.velocity.z).length()
			print("   [attach] %s swing %d on hook %d A=%.0fdeg L=%.1f t=%.2f pos=(%.1f,%.1f,%.1f)" % [variant, swings, L.hooks.find(pl.swing_hook), rad_to_deg(pl.swing_A), pl.swing_L, t, pl.global_position.x, pl.global_position.y, pl.global_position.z]) if trace else null
			if swings == 1: res.fired1 = true
			else: res.fired2 = true
			Input.action_release("hook")
		if pl.swing_hook == null and res.get("in_swing", false):
			res.in_swing = false; rel_t = t
			if swings == 1 and variant != "air2": pass
		# a press that has gone unanswered for 0.4 s with no hook in reach is a miss
		if swings < 2 and pl.swing_hook == null and t > 4.0 and not ever_target and swings == 0: break
		if pl.global_position.y < fall_y: break
		if swings >= 1 and pl.swing_hook == null and pl.grounded and t > rel_t + 0.3: break
	_held(false, ["move_forward", "jump", "dash", "hook"])
	res.swings = swings
	res.end = pl.global_position
	var pos: Vector3 = pl.global_position
	res.ok = rect.grow(0.3).has_point(Vector2(pos.x, pos.z)) and pos.y > float(c[3]) - 0.5 and pos.y < float(c[3]) + 2.0
	if not res.ok:
		if swings == 0:
			res.why = "never_acquired" if not ever_target else "pressed_no_attach"
			res.first_why = _why(pl, L.hooks[int(c[7])]) if c.size() > 7 else ""
		elif swings == 1: res.why = "second_hook_missed"
		else: res.why = "landed_off"
	return res

func _run() -> void:
	if OS.get_cmdline_user_args().has("--swing232-sectors"):
		await _run_sectors(); return
	await _frames(200)
	var pl = Game.player
	Game.input_locked = false
	pl.set_physics_process(true)
	var cases := _cases()
	# which hook index is the first of each chain: nearest hook to the start ledge
	for k in cases.keys():
		var c: Array = cases[k]
		var bi := 0; var bd := 1e9
		for hi in L.hooks.size():
			var d: float = (L.hooks[hi].global_position as Vector3).distance_to(c[0])
			if d < bd: bd = d; bi = hi
		c.resize(8); c[5] = true; c[6] = 8.0; c[7] = bi
		if k == "hooks_gardens": c[4] = Rect2(-33, -47, 12, 12); c[3] = 6.8   # (the traversal rect is past the cableway; the swing itself lands on the cable car station)
		cases[k] = c
	var variants := ["foot", "run", "jump", "dash", "late", "cam70", "camlag", "chain", "single"]
	var tot := 0; var tot_ok := 0
	for k in cases.keys():
		if only_case != "" and k != only_case: continue
		var c: Array = cases[k]
		var line := ""
		var n := 0; var ok := 0
		for v in variants:
			if only_var != "" and v != only_var.trim_suffix("+20"): continue
			for rep in 2:
				if only_var.ends_with("+20") and rep == 0: continue
				# second pass: start 1.5 m to the side / 20 deg off the heading
				var cc: Array = c.duplicate()
				if rep == 1: cc[1] = float(c[1]) + deg_to_rad(20.0)
				var r: Dictionary = await _attempt(pl, cc, v)
				n += 1
				if r.ok: ok += 1
				line += "%s%s:%s " % [v, "+20" if rep == 1 else "", "ok" if r.ok else (str(r.get("why", "?")) + "@(%.0f,%.0f,%.0f)" % [r.end.x, r.end.y, r.end.z])]
		tot += n; tot_ok += ok
		print("[swing232] %s (first hook %d): %d/%d (%.0f%%)  %s" % [k, c[7], ok, n, 100.0 * ok / maxf(1, n), line])
	print("[swing232] CHAIN TOTAL %d/%d (%.1f%%)" % [tot_ok, tot, 100.0 * tot_ok / maxf(1, tot)])
	get_tree().quit()
