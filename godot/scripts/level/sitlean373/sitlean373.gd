extends Node
## sitlean373 (2026-12-14): citizens sit on benches and lean on rails and walls.
## use371 found the citizen rigs had no sit or lean clip, so benches stayed empty. The clips now come from clips the
## project already owns (no new Meshy work): tools/retarget_cit.gd retargets the dome hero's cutscene sit clips
## (cs_sit, cs_sit_arms, cs_sit_stand) onto each citizen rig and tips the citizens' own idle / look back from the
## ankles into leans, then skins each species' mesh on the CPU and stores its body profile with the clips
## (models/citizens/sitlean_<species>.res, library "sl": sit, sit_arms, sit_down, sit_up, lean, lean_idle, lean_look).
##
## Hooked into use371's spot system (same picks, rests, staggering and yielding):
##   bench   new spots, one or two per bench (the kit bench's seat between its armrests), stood at in front of it.
##           Sit down (the stand-up played backwards) while the body moves back onto the seat, stay on one seated
##           clip (sit or sit_arms, so the body never scoots), stand up before leaving.
##   rail    (use371's rail and parapet spots) some users turn round and lean back on it instead of looking out,
##           when it comes up past their waist; the wall is found with rays at the user's own height bands.
## No sinking, floating or clipping: the body's model is offset inside its crowd holder so that the profile (lowest
## point per depth band, furthest-back point per height band, worst case over the clip) just touches the seat top,
## the backrest and the rail: the bench's surfaces come from its mesh (models/kit/bench.glb), the rail's from rays.
## The stand spot itself is checked like every use371 spot (layer, open side, room, gap).
## Yield: as use371 (Vesk close and moving, danger364 danger, panic), but off the seat with the stand-up's rise at
## 2.5x (0.6 s) instead of popping up; a person another system takes over (a scare, a wave) is set back on the
## floor over 0.25 s and counted (POP in the logger).
## Phone: off (Device tier below PC keeps benches empty, as before). Cost: one small loop over the people on seats.
## Global RNG rule (idle367): its own RandomNumberGenerator only.
## Off: `--no-sitlean373`. Logger: sitlean373_log.gd (`--sitlean373-log=<dir>/<tag>`).

const L1083 := preload("res://scripts/level/l1083/l1083.gd")
const U := preload("res://scripts/level/use371/use371.gd")
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-sitlean373")
static var inst: Node = null
static var DBG: bool = OS.get_cmdline_user_args().has("--sitlean373-debug")
const LEAN_P := 0.45            # share of rail users who lean back on it
const QUICK := 2.5              # stand-up speed when yielding
const BENCH_GLB := "res://models/kit/bench.glb"
const SEATS := { bench = ["sl/sit", "sl/sit_arms"] }
const LEANS := ["sl/lean", "sl/lean_idle", "sl/lean_look"]
const B := 0.05                 # profile band (retarget_cit.gd)
const Z0 := -1.0

var rng := RandomNumberGenerator.new()
var libs := {}                  # species -> AnimationLibrary
var geom := {}                  # bench.glb: seat_y, back_z, front_z, top_y, arm_x (local, unscaled)
var active: Array = []          # people with p.sl
var built := false
var n_bench := 0
var t := 0.0
var stats := { sit = 0, lean = 0, quick = 0, pop = 0, ups = 0 }
var pops: Array = []            # [t, state, clip, mode] of the last take-overs (logger)

func _ready() -> void:
	inst = self
	rng.seed = 373
	process_physics_priority = 6      # after use371 (5), after the crowd
	U.KINDS["bench"] = { dur = Vector2(14, 40), clips = ["idle"], every = Vector2(99, 99), rest = Vector2(6, 18) }

static func lib_for(species: String) -> AnimationLibrary:
	if inst == null: return null
	if not inst.libs.has(species):
		var path := "res://models/citizens/sitlean_%s.res" % species.trim_prefix("cit_")
		inst.libs[species] = load(path) if ResourceLoader.exists(path) else null
	return inst.libs[species]

static func _fit(p: Dictionary, clip: String) -> Dictionary:
	var lib := lib_for(p.species)
	if lib == null: return {}
	return (lib.get_meta("fit") as Dictionary).get(clip.trim_prefix("sl/"), {})

# ------------------------------------------------------------------ build: the bench spots
func _physics_process(dt: float) -> void:
	t += dt
	if not ON: return
	if not built:
		if U.inst != null and U.inst.ready_ and U.inst.crowd != null: _build()
		return
	if DBG and int(t / 10.0) != int((t - dt) / 10.0):
		print("[sitlean373-dbg] t %.0f on seats/walls %d, stats %s" % [t, active.size(), str(stats)])
	for i in range(active.size() - 1, -1, -1):
		var p: Dictionary = active[i]
		if not p.has("sl"): active.remove_at(i); continue
		_step(p, dt)

func _bench_geom() -> void:
	geom = { seat_y = 0.47, back_z = -0.28, front_z = 0.14, top_y = 0.96, arm_x = 0.85, cz = -0.0435 }
	var sc: PackedScene = load(BENCH_GLB) if ResourceLoader.exists(BENCH_GLB) else null
	if sc == null: return
	var s := sc.instantiate()
	var seat := -1.0; var back := -9.0; var front := -9.0; var top := 0.0; var arm := 9.0; var zmin := 9.0; var zmax := -9.0
	var faces: Array = []
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf := Transform3D()
		var n: Node = m
		while n != null and n != s: xf = (n as Node3D).transform * xf; n = n.get_parent()
		for si in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in vs.size():
				var p: Vector3 = xf * vs[i]; var nn: Vector3 = (xf.basis * ns[i]).normalized()
				faces.append([p, nn])
				top = maxf(top, p.y); zmin = minf(zmin, p.z); zmax = maxf(zmax, p.z)
	# the seat: the highest upward face 0.3-0.6 m up within the middle of the bench
	for f in faces:
		var p: Vector3 = f[0]; var nn: Vector3 = f[1]
		if nn.y > 0.9 and p.y > 0.3 and p.y < 0.6 and absf(p.x) < 0.7: seat = maxf(seat, p.y)
	for f in faces:
		var p: Vector3 = f[0]; var nn: Vector3 = f[1]
		if nn.y > 0.9 and absf(p.y - seat) < 0.015: front = maxf(front, p.z)
		# the backrest's face: forward-facing faces above the seat
		if nn.z > 0.7 and p.y > seat + 0.15: back = maxf(back, p.z)
		# armrests: upward faces above the seat at the ends
		if nn.y > 0.9 and p.y > seat + 0.08 and p.y < seat + 0.4: arm = minf(arm, absf(p.x))
	if seat > 0.0:
		geom = { seat_y = seat, back_z = back, front_z = front, top_y = top, arm_x = minf(arm, 0.98), cz = (zmin + zmax) * 0.5 }
	s.free()

func _build() -> void:
	built = true
	if Device.tier() != "pc": return       # phone / browser: benches stay empty, as before
	_bench_geom()
	var u: Node = U.inst
	var space := get_viewport().get_world_3d().direct_space_state
	var g := geom
	for pr in u.props:
		if pr.kind != "bench": continue
		var k: float = float(pr.hx) / 0.98
		var ax: Vector3 = pr.ax; var az: Vector3 = pr.az
		var o: Vector3 = (pr.c as Vector3) - az * (float(g.cz) * k)
		o.y = float(pr.base_y)
		var inner: float = float(g.arm_x) * k
		var xs: Array = [-inner * 0.47, inner * 0.47] if inner * 2.0 >= 1.4 else [0.0]
		var made := 0
		for x in xs:
			# stood at a little in front of the knees (further out if the floor there is tight)
			var ck: Dictionary = {}
			var whys: Array = []
			for ahead in [0.5, 0.65, 0.8, 0.95]:
				var pos: Vector3 = o + ax * float(x) + az * ((float(g.front_z) + ahead) * k)
				ck = u.check_stand(pos, -az, float(pr.base_y), space, 0.8, true)
				if not ck.is_empty(): break
				whys.append(u.why)
			if ck.is_empty():
				if DBG: print("[sitlean373-dbg]   seat %.2f: no stand spot %s" % [float(x), str(whys)])
				continue
			var sp := { kind = "bench", prop = pr, pos = ck.pos, face = az, layer = ck.layer, cell = ck.cell, who = null,
				rest_until = 0.0, q = 0, head = -1,
				sl = { o = o, ax = ax, az = az, x = float(x), back0 = float(g.back_z) * k, seat_h = o.y + float(g.seat_y) * k - float((ck.pos as Vector3).y), back_d = (ck.pos as Vector3 - o).dot(az) - float(g.back_z) * k,
					depth = (float(g.front_z) - float(g.back_z)) * k, hb = o.y + float(g.top_y) * k - float((ck.pos as Vector3).y) } }
			u.spots.append(sp); made += 1
		n_bench += 1 if made > 0 else 0
		if DBG: print("[sitlean373-dbg] bench at %s: %d seats" % [str((pr.c as Vector3).snapped(Vector3.ONE * 0.1)), made])
	var nb := 0
	for sp in u.spots: nb += 1 if sp.kind == "bench" else 0
	print("[sitlean373] bench geometry %s; %d of %d benches with seats, %d seats" % [str(g), n_bench, u.props.filter(func(x): return x.kind == "bench").size(), nb])

# ------------------------------------------------------------------ placement
## a seated body's offset (world metres: up from the stand spot's floor, back toward the bench from the stand spot)
static func solve_seat(fit: Dictionary, k: float, sl: Dictionary) -> Vector2:
	var under: PackedFloat32Array = fit.under
	var behind: PackedFloat32Array = fit.behind
	var seat_h: float = sl.seat_h
	var yb: float = seat_h - k * float(fit.get("seat", 0.3))
	var zb := 0.0                     # body origin's distance in front of the backrest
	for it in 3:
		# backrest: every height band between the seat and the backrest top stays in front of it
		zb = -99.0
		for i in behind.size():
			var y := yb + k * (i + 0.5) * B
			if y < seat_h + 0.02 or y > float(sl.hb): continue
			if behind[i] > 90.0: continue
			zb = maxf(zb, 0.01 - k * behind[i])
		if zb < -90.0: zb = 0.1
		# seat: every depth band over the seat stays on top of it
		yb = -99.0
		for i in under.size():
			var z := zb + k * (Z0 + (i + 0.5) * B)
			if z < 0.0 or z > float(sl.depth): continue
			if under[i] > 90.0: continue
			yb = maxf(yb, seat_h - k * under[i])
		if yb < -90.0: yb = seat_h - k * float(fit.get("seat", 0.3))
	return Vector2(yb, float(sl.back_d) - zb)

## where they sit on the bench of spot `s`, as solve_seat says it (l1083: with the bench's real front edge)
static func seat_for(p: Dictionary, clip: String, k: float, s: Dictionary) -> Vector2:
	return preload("res://scripts/level/l1083/l1083.gd").seat(solve_seat(_fit(p, clip), k, s.sl), p.species, clip, k, s.sl, float(inst.geom.back_z), float(s.prop.hx) / 0.98)

## a leaning body's distance toward the wall from the stand spot (world metres), or NAN when this wall won't do.
## `walls`: [height, distance to the wall from the spot] pairs (rays at the person's height bands)
static func solve_lean(fit: Dictionary, k: float, walls: Array) -> float:
	var behind: PackedFloat32Array = fit.behind
	var u := 99.0
	var top := 0.0
	for w in walls:
		var y: float = w[0]
		var i := int(y / k / B)
		if i < 0 or i >= behind.size() or behind[i] > 90.0: continue
		u = minf(u, float(w[1]) - 0.01 + k * behind[i])
		top = maxf(top, y)
	if u > 90.0: return NAN
	# the wall must come up past the waist, and the lean must not carry the body far off its spot
	if top < 0.5 * k * float(fit.top) or u > 0.3 or u < -0.35: return NAN
	return u

# ------------------------------------------------------------------ hooks from use371
## use371.arrive, at the spot: sit / lean (true), or leave it to use371 (false)
static func arrive(c: Node, p: Dictionary, s: Dictionary) -> bool:
	if inst == null or p.ap == null: return false
	var lib := lib_for(p.species)
	if lib == null: return false
	var k: float = (p.node as Node3D).scale.y
	if s.kind == "bench":
		var clip: String = SEATS.bench[inst.rng.randi() % SEATS.bench.size()]
		var off := seat_for(p, clip, k, s)
		# where the body goes, in the world: on the seat (so it's right wherever exactly they stopped)
		var sl: Dictionary = s.sl
		var zb: float = float(sl.back_d) - off.y
		var tw: Vector3 = (sl.o as Vector3) + (sl.ax as Vector3) * float(sl.x) + (sl.az as Vector3) * (float(sl.back0) + zb)
		tw.y = float((s.pos as Vector3).y) + off.x
		inst._start(c, p, s, "sit", clip, tw)
		inst.stats.sit += 1
		return true
	if s.kind == "rail" and inst.rng.randf() < LEAN_P:
		var clip2: String = LEANS[inst.rng.randi() % LEANS.size()]
		var fit := _fit(p, clip2)
		if fit.is_empty(): return false
		var walls: Array = inst._walls(s, k * float(fit.top))
		var u := solve_lean(fit, k, walls)
		if is_nan(u): return false
		p.sl_face = -(s.face as Vector3)
		inst._start(c, p, s, "lean", clip2, (s.pos as Vector3) + (s.face as Vector3) * u)
		inst.stats.lean += 1
		return true
	return false

## rays from the spot toward the wall at 5 cm bands up to the body's height: [height, distance]
func _walls(s: Dictionary, h: float) -> Array:
	var out: Array = []
	var space := get_viewport().get_world_3d().direct_space_state
	var f: Vector3 = s.face
	var y := 0.075
	while y < h + 0.05:
		var a: Vector3 = (s.pos as Vector3) + Vector3(0, y, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + f * 1.2, 1))
		if not hit.is_empty(): out.append([y, ((hit.position as Vector3) - a).dot(f)])
		y += B
	return out

func _start(c: Node, p: Dictionary, s: Dictionary, mode: String, clip: String, tw: Vector3) -> void:
	var ap: AnimationPlayer = p.ap
	if not ap.has_animation_library(&"sl"): ap.add_animation_library(&"sl", lib_for(p.species))
	var kd: Dictionary = U.KINDS.get(s.kind)
	var dur: float = rng.randf_range(kd.dur.x, kd.dur.y)
	var m: Node3D = (p.node as Node3D).get_child(0) as Node3D
	# first turn round (back to the bench / the rail), on idle; then the way in
	p.sl = { mode = mode, clip = clip, tw = tw, ph = "turn", pt = 0.0, m = m, sp = 1.0, cur = Vector3.ZERO,
		face = p.get("sl_face", s.face) }
	if mode == "sit":
		var f := _fit(p, "sl/sit_down")
		p.sl.rise = f.get("rise", Vector2(0.4, 1.9))
		p.sl.len_in = ap.get_animation("sl/sit_down").length
	else:
		p.sl.rise = Vector2(0.25, 0.9)
		p.sl.len_in = 0.9
	c._react(p, "idle", dur)
	p.anim = "sl/turn"          # (ours: idle plays while they turn)
	p.u371_on = true; p.u371_t = 99.0
	active.append(p)

func _in(p: Dictionary) -> void:
	var sl: Dictionary = p.sl
	var ap: AnimationPlayer = p.ap
	sl.ph = "in"; sl.pt = 0.0; sl.stand = p.pos; sl.on_layer = p.layer
	if sl.mode == "sit":
		ap.play("sl/sit_down", 0.3); p.anim = "sl/sit_down"
	else:
		ap.play(sl.clip, 0.45); p.anim = sl.clip
		ap.seek(rng.randf_range(0.0, ap.get_animation(sl.clip).length), false)

## crowd._play: true while a passing reaction (a bark, a wave, a look) should leave a settled body where it is
static func keep(p: Dictionary) -> bool:
	return inst != null and p.has("sl") and (p.sl.ph == "in" or p.sl.ph == "on")

## use371's yield: start getting up quickly. True while getting up (use371 waits), false when nothing to do.
static func stand(p: Dictionary, quick: bool) -> bool:
	if inst == null or not p.has("sl"): return false
	var sl: Dictionary = p.sl
	if sl.ph == "out": return true
	if sl.ph == "pop" and preload("res://scripts/level/sitfight493/sitfight493.gd").ON: return false   # sitfight493: let the 0.25 s slide finish (clearing it here dropped the body back in one frame, up to 0.85 m)
	if sl.ph == "turn" or sl.ph == "pop": clear(p); return false      # still on their feet
	inst._out(p, quick)
	return true

func _out(p: Dictionary, quick: bool) -> void:
	var sl: Dictionary = p.sl
	L1083.stay(p)
	sl.ph = "out"; sl.sp = QUICK if quick else 1.0
	sl.from = sl.cur
	p.u371_on = false if quick else p.get("u371_on", false)
	if quick: stats.quick += 1
	else: stats.ups += 1
	if sl.mode == "sit":
		var f := _fit(p, "sl/sit_up")
		sl.rise = f.get("rise", Vector2(0.6, 2.1))
		var ap: AnimationPlayer = p.ap
		ap.play("sl/sit_up", 0.25 if not quick else 0.15, sl.sp); p.anim = "sl/sit_up"
		sl.pt = float(sl.rise.x) * 0.8 if quick else 0.0
		ap.seek(sl.pt, false)
		sl.len_out = ap.get_animation("sl/sit_up").length
	else:
		sl.rise = Vector2(0.0, 0.5)
		sl.pt = 0.0
		sl.len_out = 0.55
		var ap2: AnimationPlayer = p.ap
		ap2.play("idle", 0.4 / sl.sp); p.anim = "idle"
	p.t = maxf(float(p.t), (float(sl.len_out) - float(sl.pt)) / float(sl.sp) + 0.05)

## off the seat / wall at once (released, scared off, spot lost): the body back on its holder
static func clear(p: Dictionary) -> void:
	if p.has("sl"):
		var m: Node3D = p.sl.m
		if is_instance_valid(m): m.position = Vector3.ZERO
	p.erase("sl"); p.erase("sl_face")

func _step(p: Dictionary, dt: float) -> void:
	var sl: Dictionary = p.sl
	var m: Node3D = sl.m
	if not is_instance_valid(m) or p.state == "gone": clear(p); return
	L1083.stay(p)
	# someone else took them over (a scare, a wave, a hop out of Vesk's way): back on the floor quickly
	if sl.ph != "pop" and (p.state != "react" or not (String(p.anim).begins_with("sl/") or (sl.ph == "out" and p.anim == "idle"))):
		if sl.ph == "turn":         # still on their feet: just let go
			clear(p)
			if U.inst != null: U._release(p)
			return
		sl.ph = "pop"; sl.pt = 0.0; sl.sp = 1.0; sl.from = sl.cur; stats.pop += 1
		pops.append([t, p.state, String(p.anim), sl.mode])
		if pops.size() > 50: pops.pop_front()
	sl.pt = float(sl.pt) + dt * float(sl.sp)
	var w := 0.0
	match sl.ph:
		"turn":
			var f: Vector3 = sl.face
			# (out of the crowd's active range nobody turns: wait for that)
			if p.get("active", true) and (absf(angle_difference(float(p.yaw), atan2(f.x, f.z))) < 0.3 or float(sl.pt) > 1.8): _in(p)
			return
		"in":
			p.yaw = atan2((sl.face as Vector3).x, (sl.face as Vector3).z)       # square to the seat / wall from here on
			w = smoothstep(float(sl.rise.x), float(sl.rise.y), float(sl.pt))
			if float(sl.pt) >= float(sl.len_in):
				sl.ph = "on"; w = 1.0
				if sl.mode == "sit":
					var ap: AnimationPlayer = p.ap
					ap.play(sl.clip, 0.4); p.anim = sl.clip
					ap.seek(rng.randf_range(0.0, ap.get_animation(sl.clip).length * 0.6), false)
		"on":
			w = 1.0
			p.yaw = atan2((sl.face as Vector3).x, (sl.face as Vector3).z)
			if not p.get("active", true): (p.node as Node3D).rotation.y = p.yaw     # (the crowd leaves far people alone)
			var up_t: float = 0.0
			if sl.mode == "sit": up_t = (p.ap as AnimationPlayer).get_animation("sl/sit_up").length + 0.15
			else: up_t = 0.6
			if float(p.t) <= up_t: _out(p, false)
		"out":
			w = 1.0 - smoothstep(float(sl.rise.x), float(sl.rise.y), float(sl.pt))
			if float(sl.pt) >= float(sl.len_out):
				m.position = Vector3.ZERO
				var was_quick: bool = float(sl.sp) > 1.5
				clear(p)
				if was_quick and U.inst != null:
					U._release(p)
					U.inst.crowd._react(p, "look", rng.randf_range(0.3, 0.6))
				return
		"pop":
			w = (1.0 - clampf(float(sl.pt) / 0.25, 0.0, 1.0))
			m.position = (sl.from as Vector3) * w
			sl.cur = m.position
			if float(sl.pt) >= 0.25:
				clear(p)
				if U.inst != null: U._release(p)
			return
	# the target, from the world into the holder (it may have stopped a little off the spot, or not quite turned)
	var off: Vector3 = (p.node as Node3D).global_transform.affine_inverse() * (sl.tw as Vector3)
	if sl.ph == "out" and sl.has("from"): off = sl.from
	m.position = off * w
	sl.cur = m.position
