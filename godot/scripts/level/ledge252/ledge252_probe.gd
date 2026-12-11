extends Node
## ledge252 probe (`--ledge252-probe`, headless: --no-title --no-bots --no-cutscenes --no-capture --save=<x>).
## Takes every climb of level 1's traversal cases (the story route's climbs and the finds' ledges: a case that ends
## 0.8 m or more above where it starts, not a rail / hook / plain run), and tries each from the case's spot and from
## 1 m further back with five approaches, the camera on the case's heading and the stick held at the ledge:
##   foot  = standing jump, double jump at 0.36 s          run  = run-up from 2.5 m back, jump, double jump
##   dash  = dash from 3 m back, long jump, double jump    dj   = jump, late double jump near the top (0.55 s)
##   glide = jump, double jump, jump held (glide)
## Each try: OK (stood on the ledge's top: case rect + y), the assist's grab (fired / not), where Vesk ended up, and on
## a miss why: short (never at the face), high (at the face, the lip always above the assist's reach), the assist's
## own reason when it was within reach (ledge252.why), or after_grab (it fired but he did not end up on top).
## `--ledge252-only=a,b` limits the cases; `--ledge252-shard=i/n` takes every n-th case.
const L252 := preload("res://scripts/level/ledge252/ledge252.gd")
var L
var tt: Node
var climbs: Array = []
var only: PackedStringArray = []
var shard := Vector2i(0, 1)
var verbose := false
var trace := ""   # --ledge252-trace=<mode>: per-frame lines for that approach

func _ready() -> void:
	L = get_parent()
	process_physics_priority = 100
	verbose = OS.get_cmdline_user_args().has("--ledge252-verbose")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ledge252-trace="): trace = a.substr(17)
		if a.begins_with("--ledge252-only="): only = a.substr(16).split(",")
		if a.begins_with("--ledge252-shard="):
			var v := a.substr(17).split("/"); shard = Vector2i(int(v[0]), int(v[1]))
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _floor(p: Vector3, up := 0.6, down := 1.5) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, up, 0), p - Vector3(0, down, 0)); q.collision_mask = 1
	var h: Dictionary = L.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or h.normal.y < 0.8: return Vector3.INF
	return h.position

func _release() -> void:
	for a in ["move_forward", "jump", "hook", "move_left", "move_right", "dash", "move_back"]: Input.action_release(a)

func _run() -> void:
	while Game.player == null or Game.cam == null or not L.is_inside_tree():
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await _frames(30)
	tt = load("res://scripts/level/traversal_test.gd").new()
	L.add_child(tt); tt.set_physics_process(false)
	var names: Array = []
	for kk in tt.cases.keys(): names.append(String(kk))
	names.sort()
	var idx := 0
	for k in names:
		var c: Array = tt.cases[k]
		if k.begins_with("rail") or k.begins_with("hook") or k.begins_with("vault"): continue
		if (c[3] as float) - (c[0] as Vector3).y < 0.8: continue
		var stp: Array = c[2]
		var has_jump := false
		for s in stp: if s[1] == "jump": has_jump = true
		var has_hook := false
		for s in stp: if s[1] == "hook": has_hook = true
		if not has_jump or has_hook: continue
		if not only.is_empty() and not only.has(k): continue
		if idx % shard.y == shard.x: climbs.append(k)
		idx += 1
	if OS.get_cmdline_user_args().has("--ledge252-curbs"):
		await _curbs(); _release(); get_tree().quit(); return
	print("[ledge252] %d climbs: %s" % [climbs.size(), ", ".join(climbs)])
	var pl: CharacterBody3D = Game.player
	if pl.get("combat") and pl.combat: pl.combat.set("invuln", 99999.0)
	var tot := {}
	var grand := [0, 0, 0]
	for k in climbs:
		var c: Array = tt.cases[k]
		var row := []
		var oks := 0; var n := 0; var grabs := 0
		for back in [0.0, 1.0]:
			for mode in (["case", "foot", "run", "dash", "dj", "glide"] if back == 0.0 else ["foot", "run", "dash", "dj", "glide"]):
				var r: Dictionary = await _try(pl, k, c, mode, back)
				if r.is_empty(): continue
				n += 1
				if r.ok: oks += 1
				if r.grab: grabs += 1
				row.append("%s%s:%s%s" % [mode, "" if back == 0.0 else "-1", "OK" if r.ok else r.why, "+g" if r.grab else ""])
				if not r.ok: tot[r.why] = int(tot.get(r.why, 0)) + 1
				if verbose or not r.ok:
					print("[ledge252]   %s %s back=%.0f %s grab=%s end=%s floor_y=%.2f%s" % [k, mode, back, "OK" if r.ok else "MISS " + r.why, r.grab, r.end.snapped(Vector3.ONE * 0.1), r.fy, ("  seen=" + r.seen) if r.seen != "" else ""])
		grand[0] += oks; grand[1] += n; grand[2] += grabs
		print("[ledge252] CASE %s %d/%d grabs=%d  %s" % [k, oks, n, grabs, " ".join(row)])
	print("[ledge252] MISS REASONS %s" % [tot])
	print("[ledge252] TOTAL %d/%d ok, %d assist grabs" % [grand[0], grand[1], grand[2]])
	_release()
	get_tree().quit()

## one approach; {} if the start spot has no floor
func _try(pl: CharacterBody3D, k: String, c: Array, mode: String, back: float) -> Dictionary:
	var yaw: float = c[1]
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var s0: Vector3 = c[0]
	var f0 := _floor(s0, 0.6, 3.0)
	if f0 == Vector3.INF: f0 = s0
	var run_back := {"case": 0.0, "foot": 0.0, "run": 2.5, "dash": 3.0, "dj": 0.0, "glide": 0.0}[mode] as float
	var p0 := f0 - fwd * (back + run_back)
	var fp := _floor(p0)
	if fp == Vector3.INF or absf(fp.y - f0.y) > 0.35: return {}
	var steps: Array
	match mode:
		"case": steps = c[2]
		"foot": steps = [[0.0, "move_forward", true], [0.04, "jump", true], [0.3, "jump", false], [0.36, "jump", true], [0.5, "jump", false]]
		"run": steps = [[0.0, "move_forward", true], [0.3, "jump", true], [0.56, "jump", false], [0.62, "jump", true], [0.76, "jump", false]]
		"dash": steps = [[0.0, "move_forward", true], [0.02, "dash", true], [0.1, "dash", false], [0.14, "jump", true], [0.3, "jump", false], [0.5, "jump", true], [0.64, "jump", false]]
		"dj": steps = [[0.0, "move_forward", true], [0.04, "jump", true], [0.34, "jump", false], [0.55, "jump", true], [0.7, "jump", false]]
		"glide": steps = [[0.0, "move_forward", true], [0.04, "jump", true], [0.3, "jump", false], [0.36, "jump", true]]
	_release()
	pl.riding = false; pl.swing_hook = null; pl.vault_dur = 0.0; pl.dash_cd = 0.0; pl.dash_t = 0.0; pl.slam = 0; pl.h81 = {}
	pl.velocity = Vector3(0, 1.0, 0); pl.move_and_slide()
	pl.global_position = fp + Vector3(0, 0.05, 0); pl.velocity = Vector3.ZERO; pl.respawn_pos = pl.global_position
	pl.face_yaw = yaw; Game.cam.yaw = yaw
	pl.air_hs = 0.0; pl.land_hs = 0.0; pl.land_age = 9.4; pl.since_dash = 9.4; pl.coyote = 0.0; pl.jumps = 0
	pl.jump_cut = false; pl.jump_buf = -0.4; pl.ledge_used = false; pl.ledge_t = 0.0
	# settle on the floor (gravity on, no sideways drift) until he stands on it
	for i in 40:
		await get_tree().physics_frame
		pl.velocity.x = 0.0; pl.velocity.z = 0.0; Game.cam.yaw = yaw; Game.cam.look_idle = 0.0
		if pl.grounded and i >= 6: break
	pl.jumps = 0; pl.coyote = 0.0; pl.ledge_used = false
	var r := {ok = false, grab = false, why = "short", end = Vector3.ZERO, fy = 0.0, seen = ""}
	var rect: Rect2 = (c[4] as Rect2).grow(0.3)
	var want_y: float = c[3]
	var t := 0.0; var si := 0
	var at_face := false; var reach := false; var last_why := ""
	var whys := {}
	var lt_prev := 0.0
	var over_top := false; var fwd_off := false
	var start_y := pl.global_position.y
	while t < 3.2:
		while si < steps.size() and t >= steps[si][0]:
			if steps[si][2]:
				if not (fwd_off and steps[si][1] == "move_forward"): Input.action_press(steps[si][1])
			else: Input.action_release(steps[si][1])
			si += 1
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		Game.cam.yaw = yaw; Game.cam.look_idle = 0.0
		var gp := pl.global_position
		if pl.ledge_t > lt_prev + 0.01:
			r.grab = true
			if trace != "": print("      GRAB %s%d at %s vy=%.2f lip_y=%.2f" % [mode, int(back), gp.snapped(Vector3.ONE * 0.01), pl.velocity.y, want_y])
		if trace == mode + str(int(back)):
			var col := pl.get_last_slide_collision()
			var on := "-"
			if col:
				for ci in col.get_collision_count():
					var o = col.get_collider(ci)
					on += " %s%s" % [o.name if o is Node else "?", col.get_normal(ci).snapped(Vector3.ONE * 0.01)]
			print("      t=%.2f p=%s v=%s gr=%s wall=%s j=%d why=%s on=%s" % [t, gp.snapped(Vector3.ONE * 0.01), pl.velocity.snapped(Vector3.ONE * 0.1), pl.grounded, pl.is_on_wall(), pl.jumps, L252.why(pl, pl.wish_dir()), on])
		lt_prev = pl.ledge_t
		var lip := want_y - gp.y
		if not pl.grounded and pl.is_on_wall() and lip > 0.0 and lip < 3.0:
			var n: Vector3 = pl.get_wall_normal(); n.y = 0
			var probe_pt := gp - n.normalized() * 0.62
			if n.length() > 0.5 and (-n.normalized()).dot(fwd) > 0.3 and (c[4] as Rect2).grow(0.8).has_point(Vector2(probe_pt.x, probe_pt.z)):
				at_face = true
				if lip <= L252.LEDGE_MAX + 0.05 and lip >= 0.15:
					reach = true
					var w := L252.why(pl, pl.wish_dir())
					if w != "" and w != "used":
						last_why = w; whys[w] = int(whys.get(w, 0)) + 1
		var over := (c[4] as Rect2).has_point(Vector2(gp.x, gp.z)) and gp.y > want_y - 0.25
		if over:
			if not pl.grounded: over_top = true
			if si >= steps.size() or t > 0.25:
				Input.action_release("move_forward")
				fwd_off = true
		if fwd_off:
			if Input.is_action_pressed("move_forward"): Input.action_release("move_forward")
			# a player over a small top pulls back until the drift has gone
			if Vector3(pl.velocity.x, 0, pl.velocity.z).dot(fwd) > 1.0: Input.action_press("move_back")
			else: Input.action_release("move_back")
		if pl.grounded and absf(gp.y - want_y) < 0.4 and rect.has_point(Vector2(gp.x, gp.z)):
			r.ok = true; break
		if pl.grounded and t > 0.9 and gp.y < want_y - 0.5: break
		if gp.y < start_y - 6.0: break
	_release()
	r.end = pl.global_position
	var fl := _floor(r.end, 0.3, 30.0)
	r.fy = fl.y if fl != Vector3.INF else -99.0
	var parts := []
	for w in whys: parts.append("%s x%d" % [w, whys[w]])
	r.seen = ",".join(parts)
	if not r.ok:
		if over_top: r.why = "over_top"
		elif r.grab: r.why = "after_grab"
		elif reach: r.why = last_why if last_why != "" else "reach_no_fire"
		elif at_face: r.why = "high"
		else:
			r.why = "short"
			if absf(r.end.y - want_y) < 0.4: r.why = "on_top_off_rect"
	return r

## `--ledge252-curbs`: every low invisible guard (a curb or kerb up to 1.25 m on rails31's zone layer, from late197 /
## falls192 / rails31) at 3 points along it: Vesk just outside the deck's face, 0.55 m under its top, falling with his
## double jump spent and the stick held at the deck (a swing or a jump that came up just short). OK = he stands on the deck.
func _curbs() -> void:
	var pl: CharacterBody3D = Game.player
	var ss: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	var bodies := []
	for b in get_tree().root.find_children("*", "CollisionObject3D", true, false):
		if not (b is StaticBody3D or b is AnimatableBody3D): continue
		if (b.collision_layer & L252.ZONE_LAYER) == 0: continue
		bodies.append(b)
	var n := 0; var ok := 0; var grabs := 0; var skipped := 0
	for b in bodies:
		var cs: CollisionShape3D = null
		for c in b.get_children(): if c is CollisionShape3D and c.shape is BoxShape3D: cs = c
		if cs == null or b is AnimatableBody3D: continue
		var bx: BoxShape3D = cs.shape
		var tr: Transform3D = cs.global_transform
		if bx.size.y > 1.25: continue
		var ax := tr.basis.x.normalized() * bx.size.x; var az := tr.basis.z.normalized() * bx.size.z
		var along := ax if bx.size.x > bx.size.z else az
		var nrm := (az if bx.size.x > bx.size.z else ax); nrm.y = 0; nrm = nrm.normalized()
		var base := tr.origin.y - bx.size.y * 0.5
		for u in [-0.3, 0.0, 0.3]:
			var p: Vector3 = tr.origin + along * u; p.y = base
			var inward := Vector3.ZERO
			for sd in [nrm, -nrm]:
				var f := _floor(p + sd * 0.7, 0.4, 0.4)
				if f != Vector3.INF and absf(f.y - base) < 0.25: inward = sd as Vector3
			if inward == Vector3.ZERO: skipped += 1; continue
			var out: Vector3 = p - inward * 0.75
			var q := PhysicsRayQueryParameters3D.create(out + Vector3(0, -0.3, 0), p + Vector3(0, -0.3, 0) + inward * 0.4); q.collision_mask = 1
			if ss.intersect_ray(q).is_empty(): skipped += 1; continue
			var yaw := atan2(inward.x, inward.z)
			_release()
			pl.riding = false; pl.swing_hook = null; pl.vault_dur = 0.0; pl.dash_t = 0.0; pl.slam = 0; pl.h81 = {}
			pl.global_position = out + Vector3(0, -0.55, 0); pl.velocity = Vector3(0, -1.0, 0) + inward * 2.0
			pl.jumps = 2; pl.ledge_used = false; pl.ledge_t = 0.0; pl.grounded = false; pl.coyote = 0.0; pl.jump_buf = -1.0
			pl.face_yaw = yaw; Game.cam.yaw = yaw
			Input.action_press("move_forward")
			var t := 0.0; var g := false; var lt := 0.0; var good := false; var lastw := ""
			while t < 1.4:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
				t += get_physics_process_delta_time(); Game.cam.yaw = yaw; Game.cam.look_idle = 0.0
				if pl.ledge_t > lt + 0.01: g = true
				lt = pl.ledge_t
				if pl.is_on_wall() and not g:
					var w := L252.why(pl, pl.wish_dir())
					if w != "": lastw = w
				if pl.grounded and pl.global_position.y > base - 0.15 and (pl.global_position - p).dot(inward) > 0.0: good = true; break
			_release()
			n += 1; ok += int(good); grabs += int(g)
			print("[ledge252] CURB %s %s at %s in=%s top=%.2f %s grab=%s end=%s" % [b.name, "OK" if good else "MISS", p.snapped(Vector3.ONE * 0.1), inward.snapped(Vector3.ONE * 0.01), bx.size.y, "" if good else lastw, g, pl.global_position.snapped(Vector3.ONE * 0.1)])
	print("[ledge252] CURBS %d/%d ok, %d grabs (%d spots skipped: no deck or no face)" % [ok, n, grabs, skipped])
