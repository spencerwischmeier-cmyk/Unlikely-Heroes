extends Node
## gunpose417 probe (`--gunpose417-probe[=<tsv>]`, with `--no-title --no-cutscenes --no-bots --fixed-fps 60`; quits at the end).
## Puts Vesk through every pose that shows the held blaster (vesk278's open run and hook finder, synthetic input) and
## measures the gun against his own skinned body, which it skins on the CPU (every 3rd vertex of the suit mesh):
##   gap    cm from the gun's nearest vertex to the right gauntlet (hand bone); the grip should sit in the hand (<= ~2)
##   clip   cm the gun's deepest vertex sits inside the suit anywhere but the right hand / forearm (torso, dome, pack, legs,
##          left arm), and which part
##   aim    while firing: degrees between the gun's barrel line and the line from the muzzle to the aim point
##   pop    cm the gun jumped in the hand's own frame between two physics ticks (a socket pop), and gun swaps
## `--gp417-only=a,b` runs only those cases; `--gp417-shots=<dir>` (xvfb, not headless) saves a still per case at its
## sample moments from the game camera and from a close orbit camera; `--gp417-reps=<n>`.
## One TSV row per sample: case, t, anim, gun, gap, clip, part, aim, pop, swap.

const MOVES := ["move_forward", "move_back", "move_left", "move_right", "jump", "dash", "melee", "fire"]
const STRIDE := 3
const PARTS := { 0: "torso", 1: "torso", 2: "torso", 3: "torso", 4: "torso", 8: "torso", 5: "l_arm", 6: "l_arm", 7: "l_hand",
	9: "r_upper", 10: "r_fore", 11: "r_hand", 12: "r_hand", 13: "dome", 14: "dome", 15: "dome", 16: "dome" }

var out := "user://gunpose417.tsv"
var f: FileAccess
var shots := ""
var reps := 1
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
var sample_t := 0.0
var every := 0.1   # `--gp417-every=<s>`: time between samples
var shot_at: Array = []
# skinning
var mi: MeshInstance3D
var sk: Skeleton3D
var verts := PackedVector3Array()
var norms := PackedVector3Array()
var vb: Array = []        # per vertex: [b0,w0,b1,w1,...]
var vpart := PackedStringArray()
var bind_bone := PackedInt32Array()
var binds: Array = []
var prev_local := Transform3D()
var prev_gun := ""
var pop_max := 0.0
var swaps := 0
var pitch_force := 0.0
var yaw_off := 0.0
var rows: Array = []
var gapv := Vector3.ZERO
var offv := Vector3.ZERO
var no_measure := OS.get_cmdline_user_args().has("--gp417-nomeasure")   # stills only (xvfb runs are slow enough)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000          # after the player's step (pose is set in its _post)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gunpose417-probe="): out = a.substr(19)
		elif a.begins_with("--gp417-shots="): shots = a.substr(14)
		elif a.begins_with("--gp417-reps="): reps = int(a.substr(13))
	f = FileAccess.open(out, FileAccess.WRITE)
	f.store_line("case\tt\tanim\tgun\tgap_cm\tclip_cm\tpart\taim_deg\tpop_cm\tswaps\tgx\tgy\tgz\tox\toy\toz")
	if shots != "": DirAccess.make_dir_recursive_absolute(shots)
	await get_tree().create_timer(12.0).timeout
	_skin_setup()
	_find_spot(); _find_hook(); _find_rail()
	var tap := func(a: String, at: float) -> Array: return [[at, "press", a, 1.0], [at + 0.05, "release", a, 0.0]]
	var C := {}
	C["idle"] = [[2.5, "end", "", 0.0]]
	C["walk"] = [[0.0, "press", "move_forward", 0.45], [2.5, "release", "move_forward", 0.0], [3.0, "end", "", 0.0]]
	C["run"] = [[0.0, "press", "move_forward", 1.0], [2.5, "release", "move_forward", 0.0], [3.0, "end", "", 0.0]]
	C["jump"] = tap.call("jump", 0.2) + [[1.6, "end", "", 0.0]]
	C["double_glide"] = tap.call("jump", 0.2) + [[0.6, "press", "jump", 1.0], [2.4, "release", "jump", 0.0], [3.4, "end", "", 0.0]]
	C["fall_land"] = [[0.0, "lift", "", 6.0], [2.6, "end", "", 0.0]]
	C["dash"] = tap.call("dash", 0.2) + [[1.2, "end", "", 0.0]]
	C["dash_slide"] = [[0.0, "press", "move_forward", 1.0], [0.6, "press", "dash", 1.0], [1.6, "release", "dash", 0.0], [1.7, "release", "move_forward", 0.0], [2.4, "end", "", 0.0]]
	C["melee"] = tap.call("melee", 0.2) + tap.call("melee", 0.7) + tap.call("melee", 1.2) + [[2.4, "end", "", 0.0]]
	C["melee_fire"] = tap.call("melee", 0.2) + [[0.5, "press", "fire", 1.0], [1.6, "release", "fire", 0.0], [2.2, "end", "", 0.0]]
	C["fire_level"] = [[0.0, "pitch", "", 0.0], [0.2, "press", "fire", 1.0], [2.2, "release", "fire", 0.0], [2.6, "end", "", 0.0]]
	C["fire_up"] = [[0.0, "pitch", "", 0.6], [0.2, "press", "fire", 1.0], [2.2, "release", "fire", 0.0], [2.6, "end", "", 0.0]]
	C["fire_down"] = [[0.0, "pitch", "", -0.6], [0.2, "press", "fire", 1.0], [2.2, "release", "fire", 0.0], [2.6, "end", "", 0.0]]
	C["fire_left"] = [[0.0, "yaw", "", 1.2], [0.2, "press", "fire", 1.0], [2.2, "release", "fire", 0.0], [2.6, "end", "", 0.0]]
	C["fire_right"] = [[0.0, "yaw", "", -1.2], [0.2, "press", "fire", 1.0], [2.2, "release", "fire", 0.0], [2.6, "end", "", 0.0]]
	C["fire_run"] = [[0.0, "press", "move_forward", 1.0], [0.2, "press", "fire", 1.0], [2.4, "release", "fire", 0.0], [2.5, "release", "move_forward", 0.0], [3.0, "end", "", 0.0]]
	C["fire_strafe"] = [[0.0, "press", "move_right", 1.0], [0.2, "press", "fire", 1.0], [2.4, "release", "fire", 0.0], [2.5, "release", "move_right", 0.0], [3.0, "end", "", 0.0]]
	C["fire_air"] = tap.call("jump", 0.1) + [[0.3, "press", "fire", 1.0], [1.4, "release", "fire", 0.0], [2.2, "end", "", 0.0]]
	C["hurt"] = [[0.3, "hurt", "", 0.0], [1.6, "end", "", 0.0]]
	C["ko"] = [[0.3, "ko", "", 0.0], [4.0, "end", "", 0.0]]
	if hook: C["swing"] = [[0.0, "swing", "", 0.0], [1.3, "press", "jump", 1.0], [1.35, "release", "jump", 0.0], [2.6, "end", "", 0.0]]
	if rail_at != Vector3.INF: C["grind"] = [[0.0, "rail", "", 0.0], [2.0, "end", "", 0.0]]
	if rail_at != Vector3.INF: C["grind_fire"] = [[0.0, "rail", "", 0.0], [0.2, "press", "fire", 1.0], [1.8, "release", "fire", 0.0], [2.0, "end", "", 0.0]]
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gp417-only="): only = a.substr(13)
		elif a.begins_with("--gp417-every="): every = float(a.substr(14))
	for r in reps:
		for k in C: if only == "" or (only.split(",") as Array).has(k): cases.append([k, C[k]])
	print("[gp417] spot %s hook %s rail %s, %d cases, %d skin verts" % [spot, hook != null, rail_at != Vector3.INF, cases.size(), verts.size()])
	_next()

# ---------------------------------------------------------------- CPU skinning of the suit
func _skin_setup() -> void:
	var p = Game.player
	sk = p.skel
	for m in p.find_children("*", "MeshInstance3D", true, false):
		if m.skin != null and m.mesh and (mi == null or m.mesh.get_aabb().size.y > mi.mesh.get_aabb().size.y): mi = m
	if mi == null: push_error("[gp417] no skinned mesh"); return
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
			vpart.append(PARTS.get(sb, "legs" if sb >= 17 else "torso"))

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

func _gun_holder() -> Node3D:
	var p = Game.player
	for id in p.weapon_models:
		var h: Node3D = p.weapon_models[id]
		if h.visible: return h
	return null

func _gun_points(h: Node3D) -> PackedVector3Array:
	var out_p := PackedVector3Array()
	for m in h.find_children("*", "MeshInstance3D", true, false):
		if not (m as MeshInstance3D).is_visible_in_tree(): continue
		var xf: Transform3D = (m as Node3D).global_transform
		for s in m.mesh.get_surface_count():
			for v in (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array): out_p.append(xf * v)
	return out_p

func _measure() -> void:
	var p = Game.player
	var h := _gun_holder()
	var gid: String = str(p.held_weapon) if h else "-"
	var gap := -1.0
	var clip := 0.0
	var part := ""
	var aim := -1.0
	if h and mi:
		var sk_r := _skinned()
		var P: PackedVector3Array = sk_r[0]
		var Nn: PackedVector3Array = sk_r[1]
		var G := _gun_points(h)
		# gap to the right gauntlet
		var gmin := INF
		var ga := Vector3.ZERO
		var gg := Vector3.ZERO
		for i in P.size():
			if vpart[i] != "r_hand": continue
			for g in G:
				var d2 := (g as Vector3).distance_squared_to(P[i])
				if d2 < gmin: gmin = d2; ga = P[i]; gg = g
		gap = sqrt(gmin) * 100.0
		# the gap as a vector in the hand bone's frame (unit-length axes), so a socket offset can close it
		var hb: int = sk.get_bone_parent(p.gun_bone)
		var hx := sk.global_transform * sk.get_bone_global_pose(hb)
		var hbasis := hx.basis.orthonormalized()
		gapv = hbasis.inverse() * (gg - ga)
		offv = hbasis.inverse() * (h.global_position - hx.origin)   # where the holder sits in the hand frame
		# clip: a gun vertex behind the nearest suit surface (not the right hand / forearm); 8 cm grid around the gun only
		var gb := AABB(G[0], Vector3.ZERO)
		for g in G: gb = gb.expand(g)
		gb = gb.grow(0.1)
		var grid := {}
		for i in P.size():
			var pt: String = vpart[i]
			if pt == "r_hand" or pt == "r_fore" or not gb.has_point(P[i]): continue
			var key := Vector3i((P[i] / 0.08).floor())
			if grid.has(key): (grid[key] as Array).append(i)
			else: grid[key] = [i]
		for g in G:
			var bd := INF
			var bi := -1
			var c0 := Vector3i(((g as Vector3) / 0.08).floor())
			for dx in 3:
				for dy in 3:
					for dz in 3:
						var cell = grid.get(c0 + Vector3i(dx - 1, dy - 1, dz - 1))
						if cell == null: continue
						for i in cell:
							var d := (g as Vector3).distance_squared_to(P[i])
							if d < bd: bd = d; bi = i
			if bi >= 0 and bd < 0.0064:
				var depth := -(g - P[bi]).dot(Nn[bi])
				if depth > 0.005 and depth * 100.0 > clip: clip = depth * 100.0; part = vpart[bi]
		if Input.is_action_pressed("fire") or float(p.get("weapon_kick")) > 0.05:
			var mz: Vector3 = p._muzzle()
			var fwd: Vector3 = h.global_transform.basis.z.normalized()
			var to: Vector3 = (p.aim_point - mz)
			if to.length() > 1.0: aim = rad_to_deg(fwd.angle_to(to.normalized()))
	var row := [cases[ci][0], t, str(p.cur_anim), gid, gap, clip, part, aim, pop_max, swaps, gapv.x * 100.0, gapv.y * 100.0, gapv.z * 100.0, offv.x * 100.0, offv.y * 100.0, offv.z * 100.0]
	rows.append(row)
	f.store_line("%s\t%.2f\t%s\t%s\t%.1f\t%.1f\t%s\t%.1f\t%.1f\t%d\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f" % row)
	pop_max = 0.0

func _track_pop() -> void:
	var p = Game.player
	var h := _gun_holder()
	var gid: String = str(p.held_weapon) if h else "-"
	if gid != prev_gun:
		if prev_gun != "": swaps += 1
		prev_gun = gid; prev_local = Transform3D(); return
	if h == null: return
	var hb: int = sk.get_bone_parent(p.gun_bone) if p.gun_bone >= 0 else -1
	if hb < 0: return
	var hand := sk.global_transform * sk.get_bone_global_pose(hb)
	var loc := hand.affine_inverse() * h.global_transform
	if prev_local != Transform3D():   # where the gun would be had it kept last tick's place in the hand, in world metres
		pop_max = maxf(pop_max, (hand * prev_local).origin.distance_to(h.global_transform.origin) * 100.0)
	prev_local = loc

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

# ---------------------------------------------------------------- the cases
func _release_all() -> void:
	for a in MOVES:
		if InputMap.has_action(a): Input.action_release(a)

func _next() -> void:
	_release_all()
	ci += 1; t = 0.0; si = 0; sample_t = 0.0; pitch_force = 0.0; yaw_off = 0.0
	if ci >= cases.size():
		_report(); get_tree().quit(); return
	steps = cases[ci][1]
	var p = Game.player
	p.velocity = Vector3.ZERO
	p.global_position = spot + Vector3(0, 0.1, 0)
	p.melee_cd = 0.0
	shot_at = [0.5, 1.0, 1.6]
	prev_local = Transform3D()

func _physics_process(dt: float) -> void:
	if ci < 0 or ci >= cases.size(): return
	var p = Game.player
	if Game.cam and Game.cam.get("yaw") != null:
		Game.cam.yaw = yaw + yaw_off
		if pitch_force != 0.0 or str(cases[ci][0]).begins_with("fire"): Game.cam.pitch = pitch_force
	if _settle < 1.2:
		_settle += dt
		if _settle < 1.2: return
	t += dt
	_track_pop()
	# measure before this tick's teleports / input (the gun follows on the player's next step)
	sample_t -= dt
	if sample_t <= 0.0 and t > 0.05 and not no_measure:
		sample_t = every
		_measure()
	while si < steps.size() and t >= float(steps[si][0]):
		var s: Array = steps[si]
		match s[1]:
			"press": Input.action_press(s[2], s[3])
			"release": Input.action_release(s[2])
			"lift": p.global_position += Vector3(0, s[3], 0); p.velocity.y = 0.0
			"pitch": pitch_force = s[3]
			"yaw": yaw_off = s[3]
			"hurt": if Game.combat: Game.combat.hurt_player(1, p.global_position + Vector3(sin(yaw), 0, cos(yaw)) * 3.0, true)
			"ko": if Game.combat: Game.combat.hurt_player(99, null, true)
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
		_shot.call_deferred("%s_%02d" % [cases[ci][0], int(t * 10)])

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
	var by := {}
	for r in rows:
		var k: String = r[0]
		if not by.has(k): by[k] = { n = 0, gap = 0.0, clip = 0.0, part = "", aim = 0.0, pop = 0.0, anims = {} }
		var b: Dictionary = by[k]
		b.n += 1
		if float(r[4]) >= 0.0: b.gap = maxf(b.gap, float(r[4]))
		if float(r[5]) > b.clip: b.clip = float(r[5]); b.part = r[6]
		b.aim = maxf(b.aim, float(r[7]))
		b.pop = maxf(b.pop, float(r[8]))
		b.anims[r[2]] = true
	print("[gp417] case            max gap cm  max clip cm (part)   max aim deg  max pop cm  anims")
	for k in by:
		var b: Dictionary = by[k]
		print("[gp417] %-15s %8.1f  %8.1f %-10s  %8.1f  %8.1f  %s" % [k, b.gap, b.clip, b.part, b.aim, b.pop, ",".join(b.anims.keys())])
	print("[gp417] swaps %d" % swaps)
	f.flush()

