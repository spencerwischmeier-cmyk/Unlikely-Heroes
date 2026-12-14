extends Node
## use371 logger (`--use371-log=<dir>/<tag>`, `--use371-secs=N` quits after N s). On the root so it outlives reloads.
## Watches the crowd people (crowd.gd) and the ambient citizens (life77's group) within 50 m of Vesk at 5 Hz, against
## every prop a citizen could use (use371.find_props: railings, parapets, stalls, kiosks, handcarts, the fountain,
## vending machines, benches):
##   USE         a person standing (under 0.15 m/s) within 0.9 m of a prop's footprint and facing it (within 70 deg):
##               seconds per prop and kind; props used 5 s or more; the share of all use in the 3 busiest props
##   CLIP        a person's body (a 0.18 m ball at hip height) overlapping a solid body inside a found prop's box
##   FLOAT/SINK  a standing person's feet more than 0.1 m above / below the floor under them (ray)
##   LEAVE_ALL   3+ users within 8 m of each other end uses of 3 s or more within the same 0.6 s, with no danger near
##   ENDLESS     one person using the same prop for over 60 s
##   VESK_STAY   a user still using after Vesk came within 1.5 m on the move (over 2 m/s) a second ago
##   DANGER_USE  seconds of use with danger (danger364: a bot, a blast, a fight) within its range
const U := preload("res://scripts/level/use371/use371.gd")
const D364 := preload("res://scripts/level/danger364/danger364.gd")
var out := ""
var secs_cap := 0.0
var t := 0.0
var tick := 0.0
var sum_t := 30.0
var f_ev: FileAccess
var crowd: Node = null
var props: Array = []
var use_s := {}                  # prop index -> seconds
var last := {}                   # person key -> { pos, prop, since, vesk_t }
var ended: Array = []            # [t, pos] of recent use ends with no danger near
var k := { USE_S = 0.0, CLIP = 0, CLIP_S = 0.0, FLOAT = 0, SINK = 0, LEAVE_ALL = 0, ENDLESS = 0, VESK_STAY = 0, DANGER_USE_S = 0.0, USES = 0, PEOPLE_S = 0.0 }
var clip_on := {}
var _ball := SphereShape3D.new()

## the name of the prop a collider belongs to (a body within 2.5 m of a found prop), or "" (walls, floors, buildings)
func _prop_of(col: Object, pos: Vector3) -> String:
	if not (col is Node3D): return ""
	var best := ""; var bd := 2.5
	for pr in props:
		var d: float = (pr.c as Vector3).distance_to(pos)
		if d < bd and U.inside(pr, pos, 0.3) > 0.0: bd = d; best = "%s %s" % [pr.kind, pr.name]
	return best
var flt_on := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--use371-log="): out = a.substr(13)
		if a.begins_with("--use371-secs="): secs_cap = a.substr(14).to_float()
	if out == "": queue_free(); return
	_ball.radius = 0.18
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	f_ev = FileAccess.open(out + ".events.tsv", FileAccess.WRITE)
	f_ev.store_line("t\tevent\twho\tdetail\tx\tz")
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ev(e: String, who: String, detail: String, p: Vector3) -> void:
	f_ev.store_line("%.2f\t%s\t%s\t%s\t%.1f\t%.1f" % [t, e, who, detail, p.x, p.z])

func _process(dt: float) -> void:
	if f_ev == null or get_tree().paused: return
	t += dt
	if secs_cap > 0.0 and t > secs_cap: _summary(); f_ev.flush(); get_tree().quit(); return
	if crowd == null or not is_instance_valid(crowd):
		crowd = U.find_crowd(get_tree())
		return
	if props.is_empty():
		if t < 10.0: return
		props = U.find_props(get_tree())
		var kinds := {}
		for p in props: kinds[p.kind] = int(kinds.get(p.kind, 0)) + 1
		_ev("PROPS", "-", str(kinds), Vector3.ZERO)
		return
	sum_t -= dt
	if sum_t <= 0.0: sum_t = 30.0; _summary(); f_ev.flush()
	tick -= dt
	if tick > 0.0: return
	tick = 0.2
	_sample(0.2)

func _sample(dt: float) -> void:
	var v: Node3D = Game.player if Game.player and is_instance_valid(Game.player) else null
	if v == null: return
	var vp := v.global_position
	var vv: float = (v.get("velocity") as Vector3).length() if v.get("velocity") != null else 0.0
	var who: Array = []          # [key, pos, yaw or NAN, standing-known]
	for p in crowd.people:
		if p.state == "gone" or not p.node.visible: continue
		if (p.pos as Vector3).distance_to(vp) > 50.0: continue
		who.append([str(p.node.get_instance_id()), p.pos, float(p.yaw), p])
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		var n3 := n as Node3D
		if n3 == null or not n3.is_visible_in_tree() or n3.global_position.distance_to(vp) > 50.0: continue
		who.append(["a" + str(n3.get_instance_id()), n3.global_position, n3.global_rotation.y, null])
	var sp := get_viewport().get_world_3d().direct_space_state if get_viewport() else null
	var seen := {}
	for w in who:
		var key: String = w[0]; var pos: Vector3 = w[1]
		seen[key] = true
		k.PEOPLE_S += dt
		var L: Dictionary = last.get(key, { pos = pos, prop = -1, since = 0.0, vesk_t = -9.0 })
		var moved: float = Vector2(pos.x - L.pos.x, pos.z - L.pos.z).length() / dt
		var standing := moved < 0.15
		# the nearest prop: use and clip
		var use_i := -1
		for i in props.size():
			var pr: Dictionary = props[i]
			if absf(float(pr.base_y) - pos.y) > 1.2: continue
			if (pr.c as Vector3).distance_squared_to(pos) > 400.0: continue
			if pr.kind == "bench" or not standing or use_i >= 0: continue
			if U.inside(pr, pos, 0.9) <= 0.0: continue
			var to: Vector3 = U.nearest_on(pr, pos) - pos; to.y = 0
			var yaw: float = w[2]
			var fw := Vector3(sin(yaw), 0, cos(yaw))
			if to.length() < 0.05 or fw.dot(to.normalized()) > cos(deg_to_rad(70.0)): use_i = i
		# clipping: the body (a 0.18 m ball at hip height) overlaps a solid prop (benches too); props only, not walls
		if sp and pos.distance_to(vp) < 35.0:
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = _ball; q.collision_mask = 1
			q.transform = Transform3D(Basis(), pos + Vector3(0, 0.6, 0))
			var hits := sp.intersect_shape(q, 4)
			var hit_prop := ""
			for h in hits:
				var col: Object = h.collider
				var pr2 := _prop_of(col, pos)
				if pr2 != "": hit_prop = pr2; break
			if hit_prop != "":
				k.CLIP_S += dt
				if not clip_on.has(key):
					clip_on[key] = true; k.CLIP += 1
					var pw = w[3]
					var tag: String = "" if pw == null else (" user" if (pw as Dictionary).has("u371") else " " + String(pw.state))
					_ev("CLIP", key, hit_prop + tag, pos)
			else: clip_on.erase(key)
		# a use counts once it has held 0.6 s, and ends after 0.8 s without it (no flicker from a turning vendor)
		if use_i >= 0: L.qual = float(L.get("qual", 0.0)) + dt; L.miss = 0.0
		else: L.miss = float(L.get("miss", 0.0)) + dt
		if use_i < 0 and L.prop >= 0 and float(L.miss) < 0.8: use_i = L.prop
		if use_i >= 0 and L.prop < 0 and float(L.qual) < 0.6: use_i = -1
		if use_i < 0 and float(L.miss) >= 0.8: L.qual = 0.0
		if use_i >= 0:
			k.USE_S += dt
			use_s[use_i] = float(use_s.get(use_i, 0.0)) + dt
			var dz: bool = D364.ON and D364.danger_at(crowd, pos) != Vector3.INF
			if dz: k.DANGER_USE_S += dt
			if L.prop != use_i:
				L.since = t; k.USES += 1
				_ev("USE", key, "%s %s" % [props[use_i].kind, props[use_i].name], pos)
			elif t - float(L.since) > 60.0 and not L.get("endless", false):
				L.endless = true; k.ENDLESS += 1; _ev("ENDLESS", key, props[use_i].kind, pos)
			var dv := Vector2(vp.x - pos.x, vp.z - pos.z).length()
			if dv < 1.5 and vv > 2.0: L.vesk_t = t if t - float(L.vesk_t) > 3.0 else L.vesk_t
			if float(L.vesk_t) > 0.0 and t - float(L.vesk_t) > 1.0 and t - float(L.vesk_t) < 1.25:
				k.VESK_STAY += 1; _ev("VESK_STAY", key, props[use_i].kind, pos)
		elif L.prop >= 0:
			L.endless = false
			var dz2: bool = D364.ON and D364.danger_at(crowd, pos) != Vector3.INF
			_ev("END", key, "%s after %.1f s%s" % [props[L.prop].kind, t - float(L.since), " (danger)" if dz2 else ""], pos)
			if not dz2 and t - float(L.since) >= 3.0: ended.append([t, pos])
		L.prop = use_i
		# feet on the floor (standing crowd people near Vesk)
		if standing and sp and pos.distance_to(vp) < 30.0:
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.6, 0), pos + Vector3(0, -1.0, 0), 1))
			if not h.is_empty():
				var gap: float = pos.y - float(h.position.y)
				var fk := key
				if gap > 0.1 or gap < -0.1:
					if not flt_on.has(fk):
						flt_on[fk] = true
						if gap > 0.1: k.FLOAT += 1
						else: k.SINK += 1
						_ev("FLOAT" if gap > 0.1 else "SINK", key, "%.2f m" % gap, pos)
				else: flt_on.erase(fk)
		L.pos = pos
		last[key] = L
	# everyone leaving at once
	while not ended.is_empty() and t - float(ended[0][0]) > 0.6: ended.pop_front()
	if ended.size() >= 3:
		for e in ended:
			var near := 0
			for o in ended: if (o[1] as Vector3).distance_to(e[1]) < 8.0: near += 1
			if near >= 3:
				k.LEAVE_ALL += 1; _ev("LEAVE_ALL", "-", "%d users" % near, e[1]); ended.clear(); break
	for key in last.keys():
		if not seen.has(key): last.erase(key)

func _summary() -> void:
	if out == "": return
	var f := FileAccess.open(out + ".summary.txt", FileAccess.WRITE)
	var counts := {}
	for p in props: counts[p.kind] = int(counts.get(p.kind, 0)) + 1
	var bk := {}
	for kk in counts: bk[kk] = { n = counts[kk], used = 0, s = 0.0 }
	var vals: Array = []
	for i in use_s:
		var pr: Dictionary = props[i]
		bk[pr.kind].s += float(use_s[i])
		if float(use_s[i]) >= 5.0: bk[pr.kind].used += 1
		vals.append(float(use_s[i]))
	vals.sort(); vals.reverse()
	var top3 := 0.0
	for i in mini(3, vals.size()): top3 += vals[i]
	f.store_line("measure\tvalue")
	f.store_line("secs\t%.0f" % t)
	f.store_line("people_s\t%.0f" % k.PEOPLE_S)
	for kk in bk: f.store_line("%s_props\t%d\n%s_used\t%d\n%s_use_s\t%.0f" % [kk, bk[kk].n, kk, bk[kk].used, kk, bk[kk].s])
	f.store_line("use_s\t%.0f" % k.USE_S)
	f.store_line("uses\t%d" % k.USES)
	f.store_line("props_used\t%d" % vals.filter(func(x): return x >= 5.0).size())
	f.store_line("top3_share\t%.2f" % (top3 / maxf(k.USE_S, 0.001)))
	for e in ["CLIP", "CLIP_S", "FLOAT", "SINK", "LEAVE_ALL", "ENDLESS", "VESK_STAY", "DANGER_USE_S"]:
		f.store_line("%s\t%s" % [e, ("%.1f" % k[e]) if e.ends_with("_S") else str(k[e])])
