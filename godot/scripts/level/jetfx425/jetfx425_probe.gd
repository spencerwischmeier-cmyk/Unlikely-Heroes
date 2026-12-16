extends Node
## jetfx425 probe (`--jetfx425-probe[=<tsv>]`, with `--no-title --no-cutscenes --no-bots --fixed-fps 60`; quits at the end).
## Puts Vesk through every move that should (or should not) light his back jets, with synthetic input, and logs per
## physics tick what the jets and their lights do:
##   power / width   jet_power and the drawn flame width (pivot scale x); a width jump > 0.25 in one tick is a POP
##   light           the nozzle lights' energy (a jump > 1.5 in one tick is a light pop)
##   drift           cm the nozzle opening (suit vertices around each flame root at idle) moved against the flame
##                   root, in the chest's frame (flames floating off the nozzles in a pose)
##   reticle/target  px (at 1080p) from the drawn flame to the screen centre and to the aim point, while lit
## and one EVENT row per move start (jump, double jump, glide, dash, long jump, landing, swing release, wall kick, slam):
## how long until the jets lit (power > 0.3) and their peak in the next 0.6 s.
## `--jf425-only=a,b`, `--jf425-shots=<dir>` (xvfb) with `--jf425-nomeasure`.

const MOVES := ["move_forward", "move_back", "move_left", "move_right", "jump", "dash", "melee", "fire"]
const STRIDE := 3
const PARTS := {}

var out := "user://jetfx425.tsv"
var f: FileAccess
var shots := ""
var spot := Vector3.INF
var yaw := 0.0
var hook: Node3D = null
var rail_at := Vector3.INF
var rail_dir := Vector3.ZERO
var cases: Array = []
var ci := -1
var t := 0.0
var steps: Array = []
var si := 0
var _settle := 0.0
var shot_at: Array = []
var mi: MeshInstance3D
var sk: Skeleton3D
var verts := PackedVector3Array()
var norms := PackedVector3Array()
var vb: Array = []
var vpart := PackedStringArray()
var bind_bone := PackedInt32Array()
var binds: Array = []
var no_measure := OS.get_cmdline_user_args().has("--jf425-nomeasure")
var noz_idx: Array = []      # per flame: suit vertex indices around its root at idle
var noz_ref: Array = []      # per flame: their centroid in the chest frame at idle
var root_gap: Array = []     # per flame: cm from the flame root to the nearest suit vertex at idle
var prev_w := [0.0, 0.0]
var prev_light := -1.0
var st := {}                 # last tick's player state for event detection
var events: Array = []       # [case, name, t0, lit_t, peak]
var sample_t := 0.0
var pitch_force := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jetfx425-probe="): out = a.substr(17)
		elif a.begins_with("--jf425-shots="): shots = a.substr(14)
	f = FileAccess.open(out, FileAccess.WRITE)
	f.store_line("case\tt\tkind\tstate\tpower\twidth\tsparks\tlight\tpop\tdrift_cm\treticle_px\ttarget_px\tlen_px\tnote\tlens_m\tdim")
	if shots != "": DirAccess.make_dir_recursive_absolute(shots)
	await get_tree().create_timer(12.0).timeout
	_skin_setup()
	_find_spot(); _find_hook(); _find_rail()
	var tap := func(a: String, at: float) -> Array: return [[at, "press", a, 1.0], [at + 0.05, "release", a, 0.0]]
	var C := {}
	C["idle"] = [[0.0, "anchor", "", 0.0], [2.5, "end", "", 0.0]]
	C["walk"] = [[0.0, "press", "move_forward", 0.45], [2.5, "release", "move_forward", 0.0], [3.0, "end", "", 0.0]]
	C["run"] = [[0.0, "press", "move_forward", 1.0], [2.5, "release", "move_forward", 0.0], [3.0, "end", "", 0.0]]
	C["fire_run"] = [[0.0, "press", "move_forward", 1.0], [0.2, "press", "fire", 1.0], [2.4, "release", "fire", 0.0], [2.5, "release", "move_forward", 0.0], [3.0, "end", "", 0.0]]
	C["jump"] = tap.call("jump", 0.2) + [[1.8, "end", "", 0.0]]
	C["double_jump"] = tap.call("jump", 0.2) + tap.call("jump", 0.6) + [[2.4, "end", "", 0.0]]
	C["glide"] = tap.call("jump", 0.2) + [[0.6, "press", "jump", 1.0], [2.6, "release", "jump", 0.0], [3.6, "end", "", 0.0]]
	C["glide_fire"] = tap.call("jump", 0.2) + [[0.6, "press", "jump", 1.0], [0.8, "press", "fire", 1.0], [2.6, "release", "jump", 0.0], [2.7, "release", "fire", 0.0], [3.6, "end", "", 0.0]]
	C["air_steer"] = tap.call("jump", 0.2) + [[0.3, "press", "move_left", 1.0], [0.7, "release", "move_left", 0.0], [0.7, "press", "move_right", 1.0], [1.2, "release", "move_right", 0.0], [2.0, "end", "", 0.0]]
	C["dash"] = tap.call("dash", 0.2) + [[1.4, "end", "", 0.0]]
	C["air_dash"] = tap.call("jump", 0.2) + tap.call("dash", 0.5) + [[2.0, "end", "", 0.0]]
	C["long_jump"] = [[0.0, "press", "move_forward", 1.0], [0.5, "press", "dash", 1.0], [0.55, "release", "dash", 0.0], [0.65, "press", "jump", 1.0], [0.7, "release", "jump", 0.0], [1.9, "release", "move_forward", 0.0], [2.6, "end", "", 0.0]]
	C["fall_land"] = [[0.0, "lift", "", 4.0], [2.2, "end", "", 0.0]]
	C["high_land"] = [[0.0, "lift", "", 12.0], [3.2, "end", "", 0.0]]
	C["slam"] = tap.call("jump", 0.2) + tap.call("melee", 0.6) + [[2.4, "end", "", 0.0]]
	C["hurt"] = [[0.3, "hurt", "", 0.0], [1.6, "end", "", 0.0]]
	if hook: C["swing_release"] = [[0.0, "swing", "", 0.0], [1.3, "press", "jump", 1.0], [1.35, "release", "jump", 0.0], [3.0, "end", "", 0.0]]
	if rail_at != Vector3.INF: C["grind"] = [[0.0, "rail", "", 0.0], [2.0, "end", "", 0.0]]
	if rail_at != Vector3.INF: C["grind_jump"] = [[0.0, "rail", "", 0.0], [1.0, "press", "jump", 1.0], [1.05, "release", "jump", 0.0], [2.6, "end", "", 0.0]]
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--jf425-only="): only = a.substr(13)
	for k in C: if only == "" or (only.split(",") as Array).has(k): cases.append([k, C[k]])
	print("[jf425] spot %s hook %s rail %s, %d cases, %d skin verts" % [spot, hook != null, rail_at != Vector3.INF, cases.size(), verts.size()])
	_next()

# ---------------------------------------------------------------- CPU skinning of the suit
func _skin_setup() -> void:
	var p = Game.player
	sk = p.skel
	for m in p.find_children("*", "MeshInstance3D", true, false):
		if m.skin != null and m.mesh and (mi == null or m.mesh.get_aabb().size.y > mi.mesh.get_aabb().size.y): mi = m
	if mi == null: push_error("[jf425] no skinned mesh"); return
	var skin: Skin = mi.skin
	for i in skin.get_bind_count():
		var b := skin.get_bind_bone(i)
		if b < 0: b = sk.find_bone(skin.get_bind_name(i))
		bind_bone.append(b); binds.append(skin.get_bind_pose(i))
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var B = arr[Mesh.ARRAY_BONES]
		var W = arr[Mesh.ARRAY_WEIGHTS]
		var per := (B as Array).size() / V.size() if V.size() > 0 else 4
		for i in range(0, V.size(), STRIDE):
			verts.append(V[i]); norms.append(N[i])
			var e := []
			var bw := -1.0
			var bb := -1
			for k in per:
				var w: float = W[i * per + k]
				if w <= 0.001: continue
				var bi: int = B[i * per + k]
				e.append(bi); e.append(w)
				if w > bw: bw = w; bb = bi
			vb.append(e)
			var sb: int = bind_bone[bb] if bb >= 0 and bb < bind_bone.size() else -1
			vpart.append(str(sb))

func _skinned() -> Array:
	var mats: Array = []
	for i in binds.size():
		mats.append(sk.global_transform * sk.get_bone_global_pose(bind_bone[i]) * (binds[i] as Transform3D))
	var P := PackedVector3Array(); P.resize(verts.size())
	var Nn := PackedVector3Array(); Nn.resize(verts.size())
	for i in verts.size():
		var e: Array = vb[i]
		var v := Vector3.ZERO
		var n := Vector3.ZERO
		for k in range(0, e.size(), 2):
			var m: Transform3D = mats[e[k]]
			v += (m * verts[i]) * float(e[k + 1])
			n += (m.basis * norms[i]) * float(e[k + 1])
		P[i] = v; Nn[i] = n.normalized()
	return [P, Nn]

# ---------------------------------------------------------------- spots (vesk278's finders)
func _floor(p: Vector3, up := 1.0, down := 3.0) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, up, 0), p - Vector3(0, down, 0)); q.collision_mask = 1
	var hh := get_viewport().world_3d.direct_space_state.intersect_ray(q)
	if hh.is_empty() or (hh.normal as Vector3).y < 0.97: return Vector3.INF
	return hh.position

func _clear_len(c: Vector3, dir: Vector3) -> float:
	var ss := get_viewport().world_3d.direct_space_state
	var n := 0.0
	while n < 30.0:
		var fl := _floor(c + dir * (n + 2.0))
		if fl == Vector3.INF or absf(fl.y - c.y) > 0.15: break
		var blocked := false
		for hgt in [0.5, 1.3]:
			var q := PhysicsRayQueryParameters3D.create(c + dir * n + Vector3(0, hgt, 0), c + dir * (n + 2.0) + Vector3(0, hgt, 0)); q.collision_mask = 1
			if not ss.intersect_ray(q).is_empty(): blocked = true
		if blocked: break
		n += 2.0
	return n

func _find_spot() -> void:
	var best := 0.0
	var zs: Array = Game.level.get("zones") if Game.level.get("zones") != null else []
	for z in zs:
		if not (z is Dictionary and z.has("rect")): continue
		var c0: Vector2 = (z.rect as Rect2).get_center()
		var c := _floor(Vector3(c0.x, float(z.get("y", 0.0)), c0.y), 2.0, 4.0)
		if c == Vector3.INF: continue
		for k in 8:
			var a := TAU * k / 8.0
			var l1 := _clear_len(c, Vector3(sin(a), 0, cos(a)))
			if l1 > best: best = l1; spot = c; yaw = a

func _find_hook() -> void:
	var hs: Array = Game.level.get("hooks") if Game.level.get("hooks") != null else []
	var bd := INF
	for hk in hs:
		if not (hk is Node3D): continue
		if _floor((hk as Node3D).global_position + Vector3(0, -3.0, 0), 0.5, 14.0) == Vector3.INF: continue
		var d: float = (hk as Node3D).global_position.distance_to(spot)
		if d < bd: bd = d; hook = hk

func _find_rail() -> void:
	var rs: Array = Game.level.get("rails") if Game.level.get("rails") != null else []
	var best := 0.0
	for r in rs:
		if not (r is Dictionary) or r.get("locked", false): continue
		if float(r.length) > best:
			best = float(r.length)
			var a: Vector3 = r.path.to_global(r.curve.sample_baked(2.0))
			var b: Vector3 = r.path.to_global(r.curve.sample_baked(3.0))
			rail_at = a + Vector3(0, 0.35, 0); rail_dir = (b - a).normalized()


# ---------------------------------------------------------------- nozzles
func _chest() -> Transform3D:
	var p = Game.player
	return sk.global_transform * sk.get_bone_global_pose(p.chest_bone)

## at idle: the suit vertices around each flame root are "its nozzle"
func _anchor() -> void:
	var p = Game.player
	var P: PackedVector3Array = _skinned()[0]
	var ch := _chest().affine_inverse()
	noz_idx.clear(); noz_ref.clear(); root_gap.clear()
	for fl in p.flames:
		var o: Vector3 = (fl.pivot as Node3D).global_position
		var idx := []
		var c := Vector3.ZERO
		var dmin := INF
		for i in P.size():
			var d := P[i].distance_to(o)
			dmin = minf(dmin, d)
			if d < 0.14: idx.append(i); c += P[i]
		if idx.is_empty(): noz_ref.append(Vector3.INF)
		else: noz_ref.append(ch * (c / idx.size()))
		noz_idx.append(idx); root_gap.append(dmin * 100.0)
	print("[jf425] nozzle anchor: %s verts, root gap cm %s" % [str(noz_idx.map(func(a): return a.size())), str(root_gap)])

func _drift() -> float:
	if noz_idx.is_empty(): return -1.0
	var p = Game.player
	var P: PackedVector3Array = _skinned()[0]
	var chw := _chest()   # the chest frame carries the rig's scale: measure back in world metres
	var worst := 0.0
	for k in noz_idx.size():
		var idx: Array = noz_idx[k]
		if idx.is_empty() or noz_ref[k] == Vector3.INF: continue
		var c := Vector3.ZERO
		for i in idx: c += P[i]
		worst = maxf(worst, (chw * (noz_ref[k] as Vector3)).distance_to(c / idx.size()) * 100.0)
	return worst

# ---------------------------------------------------------------- screen
func _seg_px(a: Vector2, b: Vector2, q: Vector2) -> float:
	var ab := b - a
	var u := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return (a + ab * u).distance_to(q)

func _screen() -> Array:   # [reticle px, target px, flame len px] at 1080p, worst of the two flames
	var p = Game.player
	var cam := get_viewport().get_camera_3d()
	if cam == null: return [-1.0, -1.0, 0.0, -1.0]
	var vs := get_viewport().get_visible_rect().size
	var k := 1080.0 / vs.y
	var mid := vs * 0.5
	var tgt := Vector2.INF
	if not cam.is_position_behind(p.aim_point): tgt = cam.unproject_position(p.aim_point)
	var r := INF
	var tg := INF
	var ln := 0.0
	var lens := -1.0
	for fl in p.flames:
		var pv: Node3D = fl.pivot
		if pv.scale.x < 0.05: continue
		var a3 := pv.global_position
		var b3: Vector3 = pv.global_transform * Vector3(0, -0.75, 0)
		if cam.is_position_behind(a3) or cam.is_position_behind(b3): continue
		var a := cam.unproject_position(a3)
		var b := cam.unproject_position(b3)
		var rc := Rect2(Vector2.ZERO, vs)
		if not rc.has_point(a) and not rc.has_point(b): continue   # off screen (the swing flips him: flames above the frame)
		ln = maxf(ln, a.distance_to(b) * k)
		var c3 := cam.global_position
		var ab3 := b3 - a3
		var u3 := clampf((c3 - a3).dot(ab3) / maxf(ab3.length_squared(), 1e-6), 0.0, 1.0)
		var dl := (a3 + ab3 * u3).distance_to(c3)
		lens = dl if lens < 0.0 else minf(lens, dl)
		r = minf(r, _seg_px(a, b, mid) * k)
		if tgt != Vector2.INF: tg = minf(tg, _seg_px(a, b, tgt) * k)
	return [r if r < INF else -1.0, tg if tg < INF else -1.0, ln, lens]

# ---------------------------------------------------------------- per tick
func _state(p) -> String:
	if p.swing_hook: return "swing"
	if p.riding: return "grind"
	if p.slam > 0: return "slam"
	if p.dash_t > 0.0: return "dash"
	if p.grounded: return "ground_move" if Vector2(p.velocity.x, p.velocity.z).length() > 1.0 else "stand"
	if p.jumps == 2 and p.velocity.y < 0.0 and Input.is_action_pressed("jump"): return "glide"
	return "air_up" if p.velocity.y > 0.0 else "air_down"

func _tick(dt: float) -> void:
	var p = Game.player
	var name := str(cases[ci][0])
	# events
	var ev := []
	if not st.is_empty():
		if p.jumps >= 1 and st.jumps == 0 and not p.grounded: ev.append("long_jump" if p.long_jump else "jump")
		if p.jumps == 2 and st.jumps < 2: ev.append("double_jump")
		if p.dash_t > st.dash_t + 0.05: ev.append("dash")
		if _state(p) == "glide" and st.state != "glide": ev.append("glide")
		if p.grounded and not st.grounded and st.vy < -6.0: ev.append("land_hard" if st.vy < -12.0 else "land")
		if st.swing and p.swing_hook == null: ev.append("swing_release")
		if p.slam > 0 and st.slam == 0: ev.append("slam")
		if st.riding and not p.riding: ev.append("rail_exit")
	for e in ev: events.append([name, e, t, -1.0, 0.0])
	for e in events:
		if e[0] != name or t - float(e[2]) > 0.6: continue
		if float(e[3]) < 0.0 and p.jet_power > 0.3: e[3] = t
		e[4] = maxf(float(e[4]), p.jet_power)
	st = { jumps = p.jumps, dash_t = p.dash_t, grounded = p.grounded, vy = p.velocity.y, swing = p.swing_hook != null,
		slam = p.slam, riding = p.riding, state = _state(p) }
	# pops
	var pop := ""
	for k in p.flames.size():
		var w: float = (p.flames[k].pivot as Node3D).scale.x
		if w < 0.05: w = 0.0
		if absf(w - float(prev_w[k])) > 0.25: pop = "flame %.2f->%.2f" % [prev_w[k], w]
		prev_w[k] = w
	var le := 0.0
	for j in p.jets: le = maxf(le, float(j.light_energy) if j.visible else 0.0)
	if prev_light >= 0.0 and absf(le - prev_light) > 1.5 and pop == "": pop = "light %.1f->%.1f" % [prev_light, le]
	prev_light = le
	sample_t -= dt
	if pop == "" and sample_t > 0.0: return
	if sample_t <= 0.0: sample_t = 0.1
	var sc := _screen()
	var dr := _drift() if p.jet_power > 0.04 or sample_t == 0.1 else -1.0
	var w0: float = (p.flames[0].pivot as Node3D).scale.x if p.flames.size() > 0 else 0.0
	f.store_line("%s\t%.2f\t%s\t%s\t%.2f\t%.2f\t%d\t%.2f\t%s\t%.1f\t%.0f\t%.0f\t%.0f\t\t%.2f\t%.2f" % [name, t, "pop" if pop != "" else "s", _state(p),
		p.jet_power, w0 if w0 >= 0.05 else 0.0, int((p.flames[0].sparks as CPUParticles3D).emitting) if p.flames.size() > 0 else 0, le, pop, dr, sc[0], sc[1], sc[2], sc[3],
		float(preload("res://scripts/level/jetfx425/jetfx425.gd")._ret_k) if preload("res://scripts/level/jetfx425/jetfx425.gd").ON else 1.0])

# ---------------------------------------------------------------- the cases
func _release_all() -> void:
	for a in MOVES:
		if InputMap.has_action(a): Input.action_release(a)

func _next() -> void:
	_release_all()
	ci += 1; t = 0.0; si = 0; sample_t = 0.0; st = {}; pitch_force = 0.0
	if ci >= cases.size():
		_report(); get_tree().quit(); return
	steps = cases[ci][1]
	var p = Game.player
	p.velocity = Vector3.ZERO
	p.global_position = spot + Vector3(0, 0.1, 0)
	p.melee_cd = 0.0
	shot_at = _shot_times(str(cases[ci][0]))

func _shot_times(k: String) -> Array:
	match k:
		"idle", "walk", "run", "fire_run", "grind": return [1.0]
		"jump": return [0.25, 0.5]
		"double_jump": return [0.65, 0.8]
		"glide", "glide_fire": return [1.2, 2.0]
		"dash": return [0.25, 0.4]
		"air_dash": return [0.55, 0.7]
		"long_jump": return [0.7, 0.9]
		"high_land": return [1.4]
		"swing_release": return [1.4, 1.6]
		"grind_jump": return [1.05, 1.2]
		"slam": return [0.7]
	return [0.6]

func _physics_process(dt: float) -> void:
	if ci < 0 or ci >= cases.size(): return
	var p = Game.player
	if Game.cam and Game.cam.get("yaw") != null:
		Game.cam.yaw = yaw
		Game.cam.pitch = pitch_force
	if _settle < 1.2:
		_settle += dt
		if _settle < 1.2: return
	t += dt
	if not no_measure: _tick(dt)
	while si < steps.size() and t >= float(steps[si][0]):
		var s: Array = steps[si]
		match s[1]:
			"press": Input.action_press(s[2], s[3])
			"release": Input.action_release(s[2])
			"anchor": if not no_measure: _anchor()
			"lift": p.global_position += Vector3(0, s[3], 0); p.velocity.y = 0.0
			"hurt": if Game.combat: Game.combat.hurt_player(1, p.global_position + Vector3(sin(yaw), 0, cos(yaw)) * 3.0, true)
			"swing":
				p.global_position = hook.global_position + Vector3(0, -3.5, 0) - Vector3(sin(yaw), 0, cos(yaw)) * 2.5
				p.velocity = Vector3(sin(yaw), 0, cos(yaw)) * 6.0
				p._start_swing(hook)
			"rail":
				p.global_position = rail_at; p.velocity = rail_dir * 12.0 + Vector3(0, -2.0, 0)
			"end":
				_settle = 0.0
				_next(); return
		si += 1
	if shots != "" and not shot_at.is_empty() and t >= float(shot_at[0]):
		shot_at.pop_front()
		_shot.call_deferred("%s_%02d" % [cases[ci][0], int(t * 100)])

var _orbit: Camera3D
func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_cam.jpg" % [shots, tag], 0.85)
	var p = Game.player
	var game_cam := get_viewport().get_camera_3d()
	if _orbit == null:
		_orbit = Camera3D.new(); _orbit.fov = 40.0; add_child(_orbit)
	var fy: float = p.face_yaw
	var c: Vector3 = p.global_position + Vector3(0, 1.2, 0)
	_orbit.global_position = c + Vector3(sin(fy + 1.0), 0.25, cos(fy + 1.0)) * 2.6
	_orbit.look_at(c, Vector3.UP)
	_orbit.current = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_orbit.jpg" % [shots, tag], 0.85)
	_orbit.current = false
	if game_cam: game_cam.current = true

func _report() -> void:
	for e in events:
		f.store_line("%s\t%.2f\tevent\t%s\t%.2f\t\t\t\t\t\t\t\t\t%s" % [e[0], e[2], e[1], e[4], ("lit +%.2f s" % (float(e[3]) - float(e[2]))) if float(e[3]) >= 0.0 else "never lit"])
		print("[jf425] event %-14s %-14s t=%.2f %s peak %.2f" % [e[0], e[1], e[2], ("lit +%.2f s" % (float(e[3]) - float(e[2]))) if float(e[3]) >= 0.0 else "never lit", e[4]])
	f.flush()
