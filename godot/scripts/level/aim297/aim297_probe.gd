extends Node
## aim297 probe (`--aim297-probe`; `--fixed-fps N` before `--` simulates an N Hz display; `--aim297-off` measures
## the old behaviour only; `--aim297-n=<anchors>`). Added to the level, it walks the player to checkpoints and sample
## spots, aims the REAL third-person camera at a chosen point, lets the shoulder camera and Vesk's aim settle, then
## compares for the same frame the old and the new shot: the reticle's world point P (camera ray), where the bolt from
## the muzzle actually ends (S), the perpendicular miss of the bolt line from P, whether the bolt stops short of P
## (blocked by something the reticle ray passed: "early"), and whether a reticle on a bot keeps its hit. In the
## new column it also fires the real blaster and checks the first bolt flies the predicted way.
## Categories: open (walls near and far), hug (shoulder against a wall, aiming along / off it, corners), cover (behind
## low cover or a rail, aiming over it), up, down (from ledges), bot (bots 1.5 / 4 / 10 / 25 m away), air (mid-jump).
## HOW TO RUN (cam325, beta pass 46): it is a whole-level walk, not a fight probe. It moves Vesk to the level's checkpoints
## and spawns its own five frozen test bots, so run it on a quiet level:
##   godot --headless --path . -- --no-title --no-cutscenes --no-bots --save=aim --aim297-probe [--aim297-n=3]
## (18 anchors ~180 cases, about 3 min headless; --aim297-n=3 ~60 cases in about 1 min). It ends with a table and "[aim297] done".
## Do NOT add --enemy-test / --story-from / --et-bot: the fight driver quits at its own time cap long before the cases
## are done (the probe then prints the case count and nothing else), and live bots shove Vesk off the case spots.
const A297 := preload("res://scripts/level/aim297/aim297.gd")
var rng := RandomNumberGenerator.new()
var cases: Array = []
var cur := {}
var f := 0
var started := false
var built := false
var n_anchor := 18
var rows := {}      # cat -> Array of [old miss, old early, old kept, new miss, new early, new kept, shift, fire_ok]
var wait := 0.0
var stills := ""      # --aim297-stills=<dir>: save 1280x720 stills of shifted cases (old shot, then new shot) and stop after 5 pairs
var st := 0
var stage := 0
var st_t := 0.0
var ct := 0.0      # seconds into the case (frames differ with the display rate)
const T_AIM := 0.33
const T_FIRE := 0.38
const T_EVAL := 0.45

func _ready() -> void:
	rng.seed = 297
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--enemy-test") or a.begins_with("--story-auto"):
			push_warning("aim297 probe: %s ends the run at its own cap before the cases finish; run with --no-bots and no fight driver (see the header)" % a)
			print("[aim297] WARNING: %s quits the run before the cases finish. Run: --no-title --no-cutscenes --no-bots --save=aim --aim297-probe" % a)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--aim297-stills="): stills = a.get_slice("=", 1)
		if a.begins_with("--aim297-n="): n_anchor = int(a.get_slice("=", 1))

func _space() -> PhysicsDirectSpaceState3D: return Game.player.get_world_3d().direct_space_state

func _ray(a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = mask; q.exclude = [Game.player.get_rid()]
	return _space().intersect_ray(q)

## test targets only: three rollers and two hornets on the plaza, frozen where they stand (the probe measures aim, not AI)
func _spawn_bots() -> void:
	var A: Vector3 = get_parent().checkpoints[1].pos
	var spots := [["roller", Vector3(6, 0.9, 4)], ["roller", Vector3(-9, 0.9, 8)], ["roller", Vector3(14, 0.9, -6)], ["hornet", Vector3(5, 4, -3)], ["hornet", Vector3(-6, 6.5, 6)]]
	for sp in spots:
		var b = Game.main.spawn_bot(sp[0], A + sp[1])
		if b == null: continue
		b.global_position = A + sp[1]
		if "velocity" in b: b.velocity = Vector3.ZERO
		b.set_physics_process(false); b.set_process(false)
		b.set_meta("aim297_bot", true)

func _build_cases() -> void:
	var L = get_parent()
	var anchors: Array = []
	for c in L.checkpoints: anchors.append(c.pos)
	cases = []
	var picks: Array = []
	var step := maxf(1.0, float(anchors.size()) / n_anchor)
	var i := 0.0
	while int(i) < anchors.size() and picks.size() < n_anchor: picks.append(anchors[int(i)]); i += step
	for g in picks:
		var eye: Vector3 = g + Vector3(0, 1.4, 0)
		# open: a random far or near wall / floor point
		for k in 3:
			var yaw := rng.randf() * TAU
			var d := Vector3(sin(yaw), rng.randf_range(-0.25, 0.15), cos(yaw)).normalized()
			var h := _ray(eye, eye + d * 80.0, 1)
			if h: cases.append({ cat = "open", pos = g, T = h.position })
			else: cases.append({ cat = "open", pos = g, T = eye + d * 80.0 })
		# air: mid-jump at an open point
		var ya := rng.randf() * TAU
		cases.append({ cat = "air", pos = g, T = eye + Vector3(sin(ya), -0.1, cos(ya)).normalized() * 30.0, air = true })
		# hug: nearest wall within 3 m, aim along it / off it
		var best := {}
		var bd := 3.0
		for k in 8:
			var a := TAU * k / 8.0
			var h2 := _ray(g + Vector3(0, 1.0, 0), g + Vector3(0, 1.0, 0) + Vector3(sin(a), 0, cos(a)) * 3.0, 1)
			if h2 and (h2.position as Vector3).distance_to(g + Vector3(0, 1.0, 0)) < bd and absf((h2.normal as Vector3).y) < 0.3:
				bd = (h2.position as Vector3).distance_to(g + Vector3(0, 1.0, 0)); best = h2
		if not best.is_empty():
			var n: Vector3 = best.normal; n.y = 0; n = n.normalized()
			var wp: Vector3 = best.position - Vector3(0, 1.0, 0) + n * 0.5
			var tang := Vector3(-n.z, 0, n.x)
			for s in [-1.0, 1.0]:
				for off in [0.15, 0.5, 0.9]:
					var dd: Vector3 = (tang * s * cos(off) + n * sin(off)).normalized()
					dd.y = rng.randf_range(-0.1, 0.1)
					var e2: Vector3 = wp + Vector3(0, 1.4, 0)
					var h3 := _ray(e2, e2 + dd.normalized() * 60.0, 1)
					cases.append({ cat = "hug", pos = wp, T = h3.position if h3 else e2 + dd.normalized() * 60.0 })
		# flat: pressed against a wall (facing it, along it, back to it), 0.4 m off; thin walls (< 0.6 m) are used first.
		# Spots: the anchor and 7 random floor spots within 7 m of it.
		for si in 8:
			var sp: Vector3 = g
			if si > 0:
				var q0: Vector3 = g + Vector3(rng.randf_range(-7, 7), 3.0, rng.randf_range(-7, 7))
				var fl := _ray(q0, q0 + Vector3(0, -6, 0), 1)
				if not fl or absf((fl.normal as Vector3).y) < 0.9: continue
				sp = (fl.position as Vector3) + Vector3(0, 0.05, 0)
			for k in 8:
				var a := TAU * k / 8.0
				var o1: Vector3 = sp + Vector3(0, 1.0, 0)
				var hf := _ray(o1, o1 + Vector3(sin(a), 0, cos(a)) * 1.6, 1)
				if not hf or absf((hf.normal as Vector3).y) > 0.3: continue
				var nf: Vector3 = hf.normal; nf.y = 0; nf = nf.normalized()
				var wpf: Vector3 = (hf.position as Vector3) - Vector3(0, 1.0, 0) + nf * 0.4
				var far := _ray((hf.position as Vector3) - nf * 0.8, (hf.position as Vector3) + nf * 0.05, 1)
				var thin: bool = not far.is_empty() and (far.position as Vector3).distance_to(hf.position) < 0.6
				var tf := Vector3(-nf.z, 0, nf.x)
				for mode in 3:
					var dd: Vector3 = [(-nf + tf * 0.5), tf, nf][mode]
					dd = dd.normalized(); dd.y = rng.randf_range(-0.1, 0.1)
					var e3: Vector3 = wpf + Vector3(0, 1.4, 0)
					var h4 := _ray(e3, e3 + dd.normalized() * 60.0, 1)
					flats.append({ cat = "flat", pos = wpf, T = h4.position if h4 else e3 + dd.normalized() * 60.0, thin = thin })
		# cover: a ray at knee height hits within 4 m, at head height it does not
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			var dv := Vector3(sin(a), 0, cos(a))
			var lo := _ray(g + Vector3(0, 0.7, 0), g + Vector3(0, 0.7, 0) + dv * 4.0, 1)
			var hi := _ray(g + Vector3(0, 1.7, 0), g + Vector3(0, 1.7, 0) + dv * 12.0, 1)
			if lo and not hi and (lo.position as Vector3).distance_to(g + Vector3(0, 0.7, 0)) > 0.8:
				var bp: Vector3 = (lo.position as Vector3) - dv * 0.9; bp.y = g.y
				var tgt := _ray(bp + Vector3(0, 1.7, 0) + dv * 3.0, bp + Vector3(0, -3, 0) + dv * 14.0, 1)
				cases.append({ cat = "cover", pos = bp, T = tgt.position if tgt else bp + dv * 14.0 })
				break
		# up (hornets) and down (from ledges)
		var yu := rng.randf() * TAU
		cases.append({ cat = "up", pos = g, T = eye + Vector3(sin(yu) * 0.5, 0.9, cos(yu) * 0.5).normalized() * 25.0 })
		if g.y > 2.5:
			for k in 2:
				var yd := rng.randf() * TAU
				var dd := Vector3(sin(yd) * 0.75, -0.65, cos(yd) * 0.75).normalized()
				var hd := _ray(eye, eye + dd * 60.0, 1)
				cases.append({ cat = "down", pos = g, T = hd.position if hd else eye + dd * 60.0 })
	flats.sort_custom(func(x, y): return x.thin and not y.thin)
	var nthin := 0
	for fc in flats.slice(0, 20): cases.append(fc); if fc.thin: nthin += 1
	print("[aim297] flat cases %d of %d found (%d thin walls < 0.6 m)" % [mini(20, flats.size()), flats.size(), nthin])
	# bots at 1.5 / 4 / 10 / 25 m: stand on a clear spot at that distance
	var bots := get_tree().get_nodes_in_group("bots")
	for b in bots:
		if not is_instance_valid(b) or b.get("dead"): continue
		var bc: Vector3 = b.center()
		for dist in [1.5, 4.0, 10.0, 25.0]:
			for k in 8:
				var a := TAU * k / 8.0
				var sp: Vector3 = bc + Vector3(sin(a), 0, cos(a)) * dist
				var gh := _ray(sp + Vector3(0, 6, 0), sp + Vector3(0, -12, 0), 1)
				if not gh: continue
				var pp: Vector3 = gh.position + Vector3(0, 0.1, 0)
				var los := _ray(pp + Vector3(0, 1.4, 0), bc, 1)
				if los: continue
				cases.append({ cat = "bot %s" % ("1.5 m" if dist == 1.5 else "%d m" % int(dist)), pos = pp, T = bc, bot = b }); break
	print("[aim297] %d cases from %d anchors, %d bots" % [cases.size(), picks.size(), bots.size()])

func _process(dt: float) -> void:
	var P = Game.player
	if P == null or Game.cam == null or Game.level == null: return
	wait += dt
	_check_fire()
	if not started:
		if wait < 4.0: return
		started = true; _spawn_bots(); wait = 0.0; return
	if not built:
		if wait < 1.5: return
		built = true; _build_cases(); f = 0
		if cases.is_empty(): get_tree().quit(); return
	Game.combat.invuln = 1e9
	if cur.is_empty():
		if cases.is_empty(): _report(); get_tree().quit(); return
		cur = cases.pop_front(); f = 0; ct = 0.0
	f += 1; ct += dt
	var cam = Game.cam
	P.aim_hold = 0.9
	if f <= 3:
		P.global_position = cur.pos; P.velocity = Vector3.ZERO
		if f == 1: cam.snap(P)
	if cur.has("air") and ct >= 0.25 and not cur.has("jumped"): P.velocity.y = 10.0; cur.jumped = true
	if ct <= T_AIM:
		var tp: Vector3 = cur.T
		if cur.has("bot") and is_instance_valid(cur.bot): tp = cur.bot.center(); cur.T = tp
		var d: Vector3 = (tp - cam.camera.global_position)
		cam.yaw = atan2(d.x, d.z)
		var want := asin(clampf(d.normalized().y, -1.0, 1.0))
		cam.pitch = clampf(cam.pitch + (want - asin(clampf(cam.aim_dir().y, -1.0, 1.0))), -0.7, 0.55)
		cam.recenter = false
	if cur.has("logged") and stills != "":
		if st >= 5:
			get_tree().quit(); return
		if not cur.has("dbg"):
			cur = {}; return
		else:
			cur.sf = int(cur.get("sf", 0)) + 1
			if cur.sf == 1: _draw_dbg(cur.dbg)
			elif cur.sf == 4:
				_save("%sshot_%d_%s.png" % [stills, st, cur.cat.replace(" ", "")]); st += 1
				if dbg_node: dbg_node.queue_free(); dbg_node = null
				cur = {}
		return
	if cur.has("logged"):   # fire once, after the prediction was logged (a shot's own recoil kick moves the aim)
		if not cur.has("fired"): cur.fired = ct; Input.action_press("fire")
		elif ct > cur.fired + 0.05: Input.action_release("fire")
		if ct > cur.fired + 0.2: cur = {}

func _save(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
	print("[aim297] still ", path, " ", cur.cat, " shifted ", snappedf(A297.shifted, 0.01))

var flats: Array = []
var viol := 0
var viol_flat := 0
var checked := 0
var stills_cats := {}
var dbg_node: MeshInstance3D = null
func _draw_dbg(d: Dictionary) -> void:
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true; mat.render_priority = 100
	var seg := func(a: Vector3, b: Vector3, c: Color):
		var n: Vector3 = (b - a).normalized()
		var side: Vector3 = n.cross(Vector3.UP); if side.length() < 0.01: side = n.cross(Vector3.RIGHT)
		side = side.normalized() * 0.04
		var up: Vector3 = n.cross(side).normalized() * 0.04
		for off in [side, up]:
			im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mat)
			for v in [a - off, a + off, b - off, b + off]: im.surface_set_color(c); im.surface_add_vertex(v)
			im.surface_end()
	seg.call(d.mz, d.so, Color(1, 0.2, 0.15))     # old bolt: muzzle to where it died
	seg.call(d.o, d.pt, Color(0.2, 1, 0.3))       # new bolt: from its start to the reticle point
	for dir in [Vector3.RIGHT, Vector3.UP, Vector3.FORWARD]: seg.call(d.pt - dir * 0.25, d.pt + dir * 0.25, Color(1, 1, 1))
	dbg_node = MeshInstance3D.new(); dbg_node.mesh = im; dbg_node.top_level = true; dbg_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dbg_node)

var cases_done := 0
var pend := {}

func _physics_process(_dt: float) -> void:
	if cur.is_empty() or ct < T_EVAL or cur.has("logged"): return
	var P = Game.player; var cam = Game.cam
	var from: Vector3 = cam.camera.global_position
	var dir: Vector3 = cam.aim_dir()
	var mz: Vector3 = P._muzzle()
	var q := PhysicsRayQueryParameters3D.create(from + dir * 1.0, from + dir * 150.0)
	q.collision_mask = 5; q.exclude = [P.get_rid()]
	var h := _space().intersect_ray(q)
	var pl: Vector3 = h.position if h else from + dir * 150.0
	var dl := (pl - mz).normalized()
	if dl.dot(dir) < 0.3: dl = dir
	var old := _shot(mz, dl, pl, h.collider if h else null)
	var r: Dictionary = A297.resolve(_space(), P.get_rid(), from, dir, mz)
	var dn: Vector3 = (r.point - r.origin).normalized()
	if dn.dot(dir) < 0.3: dn = dir
	var nw := _shot(r.origin, dn, r.point, null)
	nw = _shot(r.origin, dn, r.point, h.collider if h and (r.point as Vector3).distance_to(pl) < 0.05 else null)
	# the bolt's start must not be through a wall: gun -> start crosses no layer-1 solid
	var sw := _ray(mz, r.origin, 1)
	checked += 1
	if sw:
		viol += 1
		if cur.cat == "flat": viol_flat += 1
		print("[aim297] THROUGH-WALL start %s mz %s origin %s hit %s" % [cur.cat, mz, r.origin, sw.position])
	var c: String = cur.cat
	if not rows.has(c): rows[c] = []
	var rec := [old, nw, A297.shifted, null, dn, r.origin]
	rows[c].append(rec)
	if nw[1] and OS.get_cmdline_user_args().has("--aim297-dump"):
		var hs := _ray(r.origin, r.origin + dn * 150.0, 5)
		print("[aim297] DUMP %s newstop mz %s origin %s P %s S %s dn.dot %.2f dir %s coll %s" % [c, mz, r.origin, r.point, hs.position if hs else "-", dn.dot(dir), dir, hs.collider if hs else "-"])
	pend = { rec = rec, n = Game.combat.bolts.size() }
	cur.logged = true
	if stills != "" and old[1] and cur.cat != "bot 1.5 m":
		var ho := _ray(mz, mz + dl * 150.0, 5)
		var so: Vector3 = ho.position if ho else mz + dl * 150.0
		if mz.distance_to(so) < 8.0 and not stills_cats.has(c + str(int(pl.x / 4)) + str(int(pl.z / 4))) and st + stills_cats.size() - st < 99:
			stills_cats[c + str(int(pl.x / 4)) + str(int(pl.z / 4))] = true
			cur.dbg = { mz = mz, so = so, o = r.origin, pt = r.point }

func _shot(o: Vector3, d: Vector3, p: Vector3, coll) -> Array:
	var h := _ray(o, o + d * 150.0, 5)
	var s: Vector3 = h.position if h else o + d * 150.0
	# perpendicular miss of the bolt line from the reticle point
	var t := (p - o).dot(d)
	var perp := (p - (o + d * t)).length()
	var miss: float = s.distance_to(p) if h else perp
	var early: bool = h and o.distance_to(s) < o.distance_to(p) - 0.5
	var kept: int = -1
	if coll != null and coll is Node and (coll as Node).is_in_group("bots"): kept = 1 if (h and h.collider == coll) else 0
	return [miss, early, kept]

func _physics_process_late() -> void: pass

func _stat(a: Array, i: int) -> String:
	if a.is_empty(): return "-"
	var v: Array = []
	for r in a: v.append(float(r[i][0]) if i < 2 else 0.0)
	v.sort()
	return "%.2f/%.2f" % [v[v.size() / 2], v[v.size() - 1]]

func _report() -> void:
	var fps := Engine.max_fps
	print("[aim297] ON=%s fixed-fps arg: %s" % [A297.ON, str(OS.get_cmdline_args()).contains("fixed-fps")])
	print("[aim297] cat | n | OLD miss med/max m, stops short %, bot kept % | NEW miss med/max, stops short %, bot kept % | shifted n, mean m")
	var tot := [0, 0, 0, 0]
	for c in rows:
		var a: Array = rows[c]
		var n := a.size()
		var om: Array = []; var nm: Array = []
		var oe := 0; var ne := 0; var ok := 0; var nk := 0; var ob := 0; var sh := 0; var shs := 0.0; var shmax := 0.0
		for r in a:
			om.append(float(r[0][0])); nm.append(float(r[1][0]))
			if r[0][1]: oe += 1
			if r[1][1]: ne += 1
			if r[0][2] >= 0: ob += 1; ok += r[0][2]; nk += 1 if r[1][2] == 1 else 0
			if float(r[2]) > 0.001: sh += 1; shs += float(r[2]); shmax = maxf(shmax, float(r[2]))
		om.sort(); nm.sort()
		print("[aim297] %-8s | %3d | %.2f/%.2f, %2d%%, %s | %.2f/%.2f, %2d%%, %s | %d, %.2f (max %.2f)" % [c, n, om[n / 2], om[n - 1], 100 * oe / n, ("%d/%d" % [ok, ob]) if ob else "-", nm[n / 2], nm[n - 1], 100 * ne / n, ("%d/%d" % [nk, ob]) if ob else "-", sh, shs / maxf(sh, 1), shmax])
		tot[0] += n; tot[1] += oe; tot[2] += ne; tot[3] += sh
	print("[aim297] total %d cases: old stops short %d, new stops short %d, shifted %d" % [tot[0], tot[1], tot[2], tot[3]])
	print("[aim297] real fire: bolts matched to a case %d, flew within 1 deg of predicted %d, worst %.2f deg" % [fire_n, fire_ok, fire_worst])
	print("[aim297] bolt starts through a solid (gun -> start ray hits layer 1): %d of %d cases (flat/thin-wall cases: %d of %d)" % [viol, checked, viol_flat, (rows["flat"].size() if rows.has("flat") else 0)])
	print("[aim297] done")

var fire_n := 0
var fire_ok := 0
var fire_worst := 0.0
func _check_fire() -> void:
	if pend.is_empty(): return
	var rec: Array = pend.rec
	for bo in Game.combat.bolts:
		if bo.kind != "bolt" or not bo.has("lo") or not is_instance_valid(bo.node): continue
		if (bo.lo as Vector3).distance_to(rec[5]) > 0.05: continue
		var ang := rad_to_deg((bo.vel as Vector3).normalized().angle_to(rec[4]))
		fire_n += 1
		if ang < 1.0: fire_ok += 1
		fire_worst = maxf(fire_worst, ang)
		pend = {}
		return
