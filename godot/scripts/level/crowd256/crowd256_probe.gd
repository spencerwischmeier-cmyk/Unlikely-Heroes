extends Node
## crowd256 probe (`--crowd256-probe=<out.json>`, dev tool): measures the feet of the panic crowd's people (crowd.gd) while Vesk
## stands in each area for DWELL s, in three situations (`--c256-scn=calm,panic,notice`, default all three):
##   calm    crowd.calm = true: people stroll about (free roam)
##   panic   a fake threat circles Vesk at ~9 m (written straight into crowd.bots), so people duck and run, evacuees carry
##           luggage to the Pier A queue and shuffle up it (panic209 only steers in real fights, the walking is the same)
##   notice  calm, plus a wrench swing next to a nearby person every 2.5 s (notice195's flinch and half step back)
## Per person within 28 m (and in view), every frame:
##   slide    the planted foot (the lower of the two, in the low 15 % of its own clip's height range) moves over the ground:
##            metres of slide per minute of walking (ground speed over 0.4 m/s); `skate` = metres moved while a clip that is
##            not a walk clip plays (a sidestep in a hop clip), per minute of walking
##   moonwalk seconds the body faces more than 90 degrees (and 45) off the direction it travels, while moving over 0.6 m/s
##   inplace  seconds a walk clip plays while the person is hardly moving (< 0.25 m/s)
##   ground   lowest foot bone vs the floor (a ray down, probe only) minus that species' idle standing height: sink (< -4 cm),
##            hover (> +8 cm), on flat and on slopes / steps
##   pops     a foot bone jumping over 0.6 m in one frame while the person moved less than 0.3 m (a pose snap)
##   flicker  clip changes between standing and walking clips that undo themselves within 0.7 s
const WARM := 2.0
const DWELL := 12.0
const RANGE := 28.0
const WALKS := ["run", "run2", "carry", "sneak", "carrywalk"]
const BONES := ["LeftFoot", "LeftToeBase", "RightFoot", "RightToeBase"]
var AREAS := ["plaza", "terrace", "pier_a", "berth", "gardens"]
var out := ""
var scns: Array = ["calm", "panic", "notice"]
var crowd: Node
var t := 0.0
var stage := -1
var si := 0
var ai := 0
var st := 0.0
var recs := {}
var rng := RandomNumberGenerator.new()
var ranges := {}
var agg := {}
var cur := {}
var swing_t := 0.0
var fake := Vector3.ZERO
var ang := 0.0
var log_rows: Array = []
var strides := {}

func _ready() -> void:
	rng.seed = 256
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crowd256-probe="): out = a.substr(17)
		if a.begins_with("--c256-scn="): scns = a.substr(11).split(",")
		if a.begins_with("--c256-areas="): AREAS = a.substr(13).split(",")
	set_process_priority_late()

func set_process_priority_late() -> void: process_priority = 300

func _new_agg() -> Dictionary:
	return {walk_s = 0.0, slide_m = 0.0, slide_pt = 0.0, skate_m = 0.0, moon90 = 0.0, moon45 = 0.0, inplace = 0.0, n = 0, gap_n = 0, sink = 0, hover = 0,
		slope_n = 0, slope_bad = 0, flat_n = 0, flat_bad = 0, gap_sum = 0.0, pops = 0, flicker = 0, secs = 0.0, people_s = 0.0, turn_s = 0.0}

func _skel(p: Dictionary) -> Dictionary:
	var id: int = (p.node as Node).get_instance_id()
	if recs.has(id): return recs[id]
	var sk: Skeleton3D = null
	for c in (p.node as Node).find_children("*", "Skeleton3D", true, false): sk = c; break
	var r := {sk = sk, bi = [], last = [Vector3.ZERO, Vector3.ZERO], have = false, lpos = Vector3.ZERO, lclip = "", clip_t = 0.0, prev_clip = "", prev_t = -9.0,
		vel = 0.0, yaw_v = Vector3.ZERO, gap_t = 0.0}
	if sk != null:
		for b in BONES: r.bi.append(sk.find_bone(b))
	recs[id] = r
	return r

func _floor_ok() -> bool:
	return crowd != null and crowd.get("ready_") == true and Game.player != null and not Game.input_locked

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if dt <= 0.0: return
	t += dt
	if crowd == null or not is_instance_valid(crowd):
		var lv := get_parent()
		crowd = lv.get_node_or_null("Panic/Crowd") if lv else null
		return
	if stage < 0:
		if crowd.get("ready_") == true and Game.player != null and t > 6.0:
			Game.input_locked = false
			Game.player.set_physics_process(false)
			stage = 0; _begin()
		return
	st += dt
	_drive(dt)
	if st > WARM: _sample(dt)
	if st > WARM + DWELL: _next()

func _zone_pos(name_: String) -> Vector3:
	var best := Vector3.INF
	for z in crowd.zones:
		if z.name == name_ or z.name == name_ + "_evac":
			var ly: Dictionary = crowd.layers[z.layer]
			var c: Vector2i = crowd._random_cell(ly, z.rect, 80)
			if c.x >= 0: return crowd._world(ly, c)
	return best

func _begin() -> void:
	var scn: String = scns[si]
	crowd.calm = scn != "panic"
	cur = _new_agg()
	st = 0.0
	var a: String = AREAS[ai]
	var p := _zone_pos(a)
	if p == Vector3.INF:
		cur.skipped = true
		return
	Game.player.global_position = p + Vector3(0, 0.3, 0)
	Game.player.velocity = Vector3.ZERO
	fake = p
	print("[crowd256] %s @ %s %s" % [scn, a, p.snapped(Vector3.ONE * 0.1)])

func _next() -> void:
	var key: String = String(scns[si])
	if not agg.has(key): agg[key] = _new_agg()
	var A: Dictionary = agg[key]
	if not cur.get("skipped", false):
		for k in cur: if k != "skipped" and A.has(k): A[k] += cur[k]
		log_rows.append("%s %s walk_s %.0f slide %.1f m/min" % [key, AREAS[ai], cur.walk_s, cur.slide_m / maxf(cur.walk_s / 60.0, 0.01)])
	ai += 1
	if ai >= AREAS.size():
		ai = 0; si += 1
		crowd.bots.clear()
		if si >= scns.size(): _finish(); return
	_begin()

func _drive(dt: float) -> void:
	var scn: String = scns[si]
	var pl: Node3D = Game.player
	if scn == "panic":
		ang += dt * 0.5
		var c: Vector3 = pl.global_position
		var f := c + Vector3(cos(ang), 0, sin(ang)) * 9.0
		crowd.bots.clear(); crowd.bots.append(f)
		crowd.bot_t = 0.3          # (crowd refreshes the list from the 'bots' group when this runs out: keep ours)
	elif scn == "notice" and st > WARM:
		swing_t -= dt
		if swing_t <= 0.0:
			swing_t = 2.5
			pl.set("melee_t", 0.3)
			get_tree().create_timer(0.1).timeout.connect(func(): pl.set("melee_t", 0.0))
			# stand next to a person who is standing about
			var best: Dictionary = {}
			var bd := 1e9
			for p in crowd.people:
				if p.state != "react" or not p.active or p.pos.y > pl.global_position.y + 3.0: continue
				var d: float = p.pos.distance_to(pl.global_position)
				if d < bd and d > 1.0: bd = d; best = p
			if not best.is_empty() and bd < 14.0:
				pl.global_position = best.pos + Vector3(2.0, 0.1, 0)

func _sample(dt: float) -> void:
	var pl: Node3D = Game.player
	var pp: Vector3 = pl.global_position
	var space := get_viewport().world_3d.direct_space_state
	for p in crowd.people:
		if p.state == "gone" or not p.active: continue
		var n: Node3D = p.node
		if not is_instance_valid(n) or not n.visible: continue
		var dx: float = p.pos.x - pp.x; var dz: float = p.pos.z - pp.z
		if dx * dx + dz * dz > RANGE * RANGE: continue
		var r := _skel(p)
		var sk: Skeleton3D = r.sk
		if sk == null: continue
		var npos := n.global_position
		var vel := Vector3(npos.x - r.lpos.x, 0, npos.z - r.lpos.z)
		var moved := vel.length()
		var v := moved / dt
		var clip: String = String(p.ap.current_animation) if p.ap != null else ""
		var tele: bool = moved > 1.0 or not r.have
		r.lpos = npos
		# foot positions
		var gx := sk.global_transform
		var fp := [Vector3.ZERO, Vector3.ZERO]
		var fh := [0.0, 0.0]
		var pts: Array = []; var low_i := [0, 0]
		for f in 2:
			var a: Vector3 = gx * sk.get_bone_global_pose(r.bi[f * 2]).origin
			var b: Vector3 = gx * sk.get_bone_global_pose(r.bi[f * 2 + 1]).origin
			fp[f] = a if a.y < b.y else b
			pts.append(a); pts.append(b); low_i[f] = f * 2 + (0 if a.y < b.y else 1)
			fh[f] = (fp[f] as Vector3).y - npos.y
		var key := String(p.species) + ":" + clip
		var rg: Array = ranges.get(key, [9.0, -9.0])
		for f in 2:
			rg[0] = minf(rg[0], fh[f]); rg[1] = maxf(rg[1], fh[f])
		ranges[key] = rg
		cur.people_s += dt
		var walking: bool = v > 0.4 and not tele
		if r.have and not tele:
			# pops
			var pop := false
			for f in 2:
				if Vector2(fp[f].x - r.last[f].x, fp[f].z - r.last[f].z).length() > 0.6 and moved < 0.3: pop = true
			if pop: cur.pops += 1
			if walking:
				cur.walk_s += dt
				var sl := 0.0; var ns := 0; var sp := 0.0
				for f in 2:
					if fh[f] < rg[0] + 0.15 * maxf(rg[1] - rg[0], 0.02):
						sl += Vector2(fp[f].x - r.last[f].x, fp[f].z - r.last[f].z).length(); ns += 1
						# citlook496: the same bone as last frame (the line above also counts the lowest point passing from heel to toe)
						var q0: Vector3 = r.pts[low_i[f]]; var q1: Vector3 = pts[low_i[f]]
						sp += Vector2(q1.x - q0.x, q1.z - q0.z).length()
				if ns > 0 and WALKS.has(clip): cur.slide_m += sl / ns; cur.slide_pt += sp / ns
				if WALKS.has(clip) and v > 0.8 and p.ap != null and p.ap.speed_scale > 0.2:
					# stride calibration: the planted foot moves back over the body at (ground speed - its own ground speed)
					var hd := Vector2(sin(n.rotation.y), cos(n.rotation.y))
					for f in 2:
						if fh[f] < rg[0] + 0.15 * maxf(rg[1] - rg[0], 0.02):
							var vf := Vector2(fp[f].x - r.last[f].x, fp[f].z - r.last[f].z).dot(hd) / dt
							var vb := Vector2(vel.x, vel.z).dot(hd) / dt
							var est: float = (vb - vf) / (p.ap.speed_scale * maxf(n.scale.x, 0.5))
							var arr: Array = strides.get_or_add(key, [])
							if arr.size() < 4000: arr.append(est)
				if not WALKS.has(clip): cur.skate_m += moved
				# facing vs travel
				var fwd := Vector2(sin(n.rotation.y), cos(n.rotation.y))
				var dirv := Vector2(vel.x, vel.z).normalized()
				var dotv := fwd.dot(dirv)
				if v > 0.6:
					if dotv < 0.0: cur.moon90 += dt
					if dotv < 0.707: cur.moon45 += dt
			elif v < 0.25 and WALKS.has(clip) and (p.state == "walk" or p.state == "queue" or p.state == "board"):
				cur.inplace += dt
		r.last = fp; r.pts = pts; r.have = true
		# flicker: standing <-> walking clip changes that undo themselves
		if clip != r.lclip:
			var walk_now := WALKS.has(clip)
			var walk_prev := WALKS.has(r.lclip)
			if r.lclip != "" and walk_now != walk_prev:
				if r.prev_clip != "" and WALKS.has(r.prev_clip) == walk_now and t - r.prev_t < 0.7: cur.flicker += 1
				r.prev_clip = r.lclip; r.prev_t = t
			r.lclip = clip
		# ground (probe ray, a few people a frame at most)
		r.gap_t -= dt
		if r.gap_t <= 0.0 and not tele:
			r.gap_t = 0.25
			var low: Vector3 = fp[0] if fh[0] < fh[1] else fp[1]
			var q := PhysicsRayQueryParameters3D.create(low + Vector3(0, 0.8, 0), low + Vector3(0, -1.5, 0))
			q.collision_mask = 1
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var idle_low: float = _idle_low(String(p.species)) * n.scale.y
				var gap: float = low.y - float(hit.position.y) - idle_low
				cur.gap_n += 1; cur.gap_sum += gap
				var bad := gap < -0.04 or gap > 0.08
				if gap < -0.04: cur.sink += 1
				if gap > 0.08: cur.hover += 1
				if hit.normal.y < 0.985: cur.slope_n += 1; cur.slope_bad += int(bad)
				else: cur.flat_n += 1; cur.flat_bad += int(bad)

## the lowest foot bone of the idle clip above the model's origin (bones, not soles): the "feet on the floor" height
static func _idle_low(species: String) -> float:
	match species:
		"cit_frog": return 0.047
		"cit_bird": return 0.034
		"cit_mole": return 0.031
	return 0.061

func _finish() -> void:
	var res := {}
	for k in agg:
		var A: Dictionary = agg[k]
		var wm: float = maxf(A.walk_s / 60.0, 0.01)
		res[k] = {
			walk_person_s = snappedf(A.walk_s, 0.1),
			slide_m_per_min = snappedf(A.slide_m / wm, 0.1),
			slide_foot_m_per_min = snappedf(A.slide_pt / wm, 0.1),
			skate_m_per_min = snappedf(A.skate_m / wm, 0.1),
			moonwalk90_s_per_min = snappedf(A.moon90 / wm, 0.1),
			moonwalk45_s_per_min = snappedf(A.moon45 / wm, 0.1),
			inplace_s_per_min = snappedf(A.inplace / wm, 0.1),
			sink_pct = snappedf(100.0 * A.sink / maxf(A.gap_n, 1), 0.1),
			hover_pct = snappedf(100.0 * A.hover / maxf(A.gap_n, 1), 0.1),
			slope_bad_pct = snappedf(100.0 * A.slope_bad / maxf(A.slope_n, 1), 0.1),
			slope_samples = A.slope_n,
			flat_bad_pct = snappedf(100.0 * A.flat_bad / maxf(A.flat_n, 1), 0.1),
			mean_gap_cm = snappedf(100.0 * A.gap_sum / maxf(A.gap_n, 1), 0.1),
			pops_per_person_min = snappedf(A.pops / maxf(A.people_s / 60.0, 0.01), 0.01),
			flicker_per_person_min = snappedf(A.flicker / maxf(A.people_s / 60.0, 0.01), 0.01)}
	for k in strides:
		var arr: Array = strides[k]
		arr.sort()
		if arr.size() > 20: print("[crowd256] stride %s n %d p25 %.2f med %.2f p75 %.2f" % [k, arr.size(), arr[arr.size() / 4], arr[arr.size() / 2], arr[arr.size() * 3 / 4]])
	for r in log_rows: print("[crowd256] ", r)
	for k in res: print("[crowd256] ", k, " ", JSON.stringify(res[k]))
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string(JSON.stringify(res, "  ")); f.close()
	get_tree().quit()
