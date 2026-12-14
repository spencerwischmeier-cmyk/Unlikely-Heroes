extends Node
## talk399 logger (`--talk399-log=<file.tsv>`): how the level's chatting groups look from 2-15 m.
## Groups: every townsperson meant to be chatting, found by where they were made (life43's "Life_chat" spots, the life48
## family's kind "chat" people: the terrace pair, the crews that step out after a zone is cleared), clustered by distance
## (2.6 m). Each group is visited in turn: Vesk stands to one side of it at 2.5, 6 and 12 m for HOLD s each (the camera
## on the group). Per visit, sampled every frame:
##   face     mean angle (deg) between each member's body forward (holder +Z) and the direction to the group's middle
##   gap      the members' nearest / farthest spacing (m)
##   lock     share of the time two members play the same clip within 0.08 s of each other (lockstep)
##   l107     how many members carry life107's chat flag (nods and hand gestures only come with it) / have a pose layer
##   gest     hand gestures started per member-minute; both = share of gesture time with two or more gesturing at once
##   nod      nods started per member-minute
##   look     share of member-time the head is on: a partner / Vesk / looking about / straight ahead (life107 gaze)
##   clips    the clip mix (share of member-time per clip)
##   murmur   snd114's chat murmurs started during the visit: count, and the median distance from where each one played
##            to the nearest chat group's middle
## `--talk399-secs=S` hold per distance (8). `--talk399-complete` marks the crews' zones done (they show only then). `--talk399-tag=` labels the run. Rows are written as it goes; quits at the end.

const L107 := preload("res://scripts/level/life107/life107.gd")
const DISTS := [2.5, 6.0, 12.0]

var out := "/tmp/talk399.tsv"
var hold := 8.0
var tag := "run"
var rows: PackedStringArray = []
var groups: Array = []        # {id, kind, members: [rig], mid}
var skipped := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--talk399-log="): out = a.substr(14)
		elif a.begins_with("--talk399-secs="): hold = float(a.substr(15))
		elif a.begins_with("--talk399-tag="): tag = a.substr(14)
	rows.append("tag\tgroup\tkind\tarea\tn\tdist\tface\tgap_min\tgap_max\tlock\tl107chat\tmods\tgest_pm\tgest_both\tnod_pm\tlook_partner\tlook_vesk\tlook_about\tlook_ahead\tclips\tmurmur_n\tmurmur_off\tmid")
	_run.call_deferred()

func _wait(s: float) -> bool:
	var t := 0.0
	while t < s:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
		t += get_process_delta_time()
		preload("res://scripts/level/afk301/afk301.gd").last_input = preload("res://scripts/level/afk301/afk301.gd").now()   # a moving player
	return true

func _l107() -> Node:
	return Game.level.get_node_or_null("Life107") if Game.level else null

func _run() -> void:
	if not await _wait(40.0): return
	# `--talk399-complete` (freed runs): the cleared-zone crews (life70 / life102) only show once their zone is done, which
	# `--liberate=all` does not mark: mark those zones done so they can be visited
	if OS.get_cmdline_user_args().has("--talk399-complete"):
		for nm in ["Life70", "Life102"]:
			var lv = Game.level.get_node_or_null(nm)
			if lv == null or not "gated" in lv: continue
			for it in lv.gated: Game.data.completed["%s:%s" % [Game.data.level, it.zone]] = true
	if not await _wait(5.0): return
	_collect()
	print("[talk399] %d groups" % groups.size())
	for g in groups: print("[talk399] group %d %s n%d at %s" % [g.id, g.kind, g.members.size(), g.mid])
	var pl = Game.player
	var lib = Game.main.get_node_or_null("Liberation") if Game.main else null
	for g in groups:
		if g.members.is_empty() or not _alive(g):        # (built only near Vesk: go there first)
			pl.global_position = (g.mid as Vector3) + Vector3(0, 0.1, 6.0); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
			if not await _wait(2.5): return
			_resolve(g)
			if g.members.is_empty():
				skipped["none at %s" % g.kind] = int(skipped.get("none at %s" % g.kind, 0)) + 1; continue
		var mid: Vector3 = g.mid
		# a side to stand on: square to the line through the members (or any side for one)
		var ax := Vector3(1, 0, 0)
		var m0 = g.members[0]; var m1 = g.members[-1]
		if is_instance_valid(m0.n) and is_instance_valid(m1.n) and m0 != m1:
			var d: Vector3 = (m1.n as Node3D).global_position - (m0.n as Node3D).global_position; d.y = 0
			if d.length() > 0.1: ax = d.normalized().cross(Vector3.UP)
		for dist in DISTS:
			var at: Vector3 = mid + ax * dist
			pl.global_position = at + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
			var to := mid - at
			Game.cam.yaw = atan2(to.x, to.z); pl.face_yaw = Game.cam.yaw
			if not await _wait(1.5): return
			if not _alive(g): _resolve(g)
			if g.members.is_empty() or not _alive(g):
				skipped["gone %s" % g.kind] = int(skipped.get("gone %s" % g.kind, 0)) + 1; break
			var wt := 0
			while not _shown(g) and wt < 6:       # (crowd123 hides people near the lens for a moment)
				if not await _wait(0.5): return
				wt += 1
			if not _shown(g):
				skipped["hidden %s %s at %.0f m by %s" % [g.kind, g.id, dist, _hider(g)]] = 1; break
			var s := _sample_start(g)
			var t := 0.0
			while t < hold:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				var dt := get_process_delta_time(); t += dt
				preload("res://scripts/level/afk301/afk301.gd").last_input = preload("res://scripts/level/afk301/afk301.gd").now()
				if not _alive(g): break
				_sample(g, s, dt)
			var area: String = lib.area_at(mid) if lib and lib.has_method("area_at") else ""
			rows.append(_row(g, s, dist, area))
			_write()
	_write()
	print("[talk399] done, %d rows -> %s" % [rows.size() - 1, out])
	get_tree().quit()

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n#skipped\t" + str(skipped) + "\n")

func _alive(g: Dictionary) -> bool:
	for r in g.members:
		if not is_instance_valid(r.n) or not (r.n as Node3D).is_inside_tree(): return false
	return true

func _hider(g: Dictionary) -> String:
	for r in g.members:
		var x: Node = r.n
		while x != null and x is Node3D:
			if not (x as Node3D).visible: return str(x.name) + "@" + str(x.get_parent().name)
			x = x.get_parent()
	return "?"

func _shown(g: Dictionary) -> bool:
	for r in g.members:
		if not (r.n as Node3D).is_visible_in_tree(): return false
	return true

# ---------------------------------------------------------------- the groups
## who is meant to be chatting: life43's chat spots and the life48 family's kind "chat" people
static func chatters(tree: SceneTree) -> Array:
	var list: Array = []
	for n in tree.get_nodes_in_group("ambient_citizens"):
		if not n is Node3D: continue
		var c: Dictionary = n.get_meta("c77", {})
		var src := String(c.get("src", ""))
		var k := ""
		if src == "l48" and c.get("it") is Dictionary: k = String((c.it as Dictionary).get("kind", ""))
		var par: Node = n.get_parent()
		var l43chat := par != null and String(par.name).begins_with("Life_chat")
		if k == "chat": list.append([n, "l48fam:" + String((n as Node).get_parent().name)])
		elif l43chat: list.append([n, "l43"])
	return list

func _collect() -> void:
	var l107 := _l107()
	var rig_of := {}
	if l107: for r in l107.rigs: if is_instance_valid(r.n): rig_of[r.n.get_instance_id()] = r
	var ch := chatters(get_tree())
	var used := {}
	for i in ch.size():
		if used.has(i): continue
		var mem: Array = [i]; used[i] = true
		var k := 0
		while k < mem.size():
			var a: Node3D = ch[mem[k]][0]
			for j in ch.size():
				if used.has(j): continue
				if (ch[j][0] as Node3D).global_position.distance_to(a.global_position) < 2.6: mem.append(j); used[j] = true
			k += 1
		var rs: Array = []
		var mid := Vector3.ZERO
		for j in mem:
			var n: Node3D = ch[j][0]
			mid += n.global_position
			rs.append(rig_of.get(n.get_instance_id(), {n = n, ap = n.find_child("AnimationPlayer", true, false), mod = null, chat = false, gv = false, gn = false, gw = Vector3.ZERO, clip = "", nod = 0.0, gest = 0.0, norig = true}))
		mid /= mem.size()
		groups.append({id = groups.size(), kind = ch[mem[0]][1], members = rs, mid = mid})
	# life43's chat spots are built only while Vesk is within 48 m (and freed past 70): add the ones not built now by place
	var l43 = Game.level.get_node_or_null("Life43")
	if l43 and "groups" in l43:
		for sg in l43.groups:
			if String(sg.d.k) != "chat": continue
			var at: Vector3 = sg.at
			var have := false
			for g in groups: if (g.mid as Vector3).distance_to(at) < 3.0: have = true
			if not have: groups.append({id = groups.size(), kind = "l43", members = [], mid = at})

## (re)find a group's members by place: the chatters within 2 m of its middle (life43 builds and frees its spots by distance)
func _resolve(g: Dictionary) -> void:
	var l107 := _l107()
	var rig_of := {}
	if l107: for r in l107.rigs: if is_instance_valid(r.n): rig_of[r.n.get_instance_id()] = r
	g.members = []
	var mid := Vector3.ZERO
	for c in chatters(get_tree()):
		var n: Node3D = c[0]
		if n.global_position.distance_to(g.mid) < 4.0:
			g.members.append(rig_of.get(n.get_instance_id(), {n = n, ap = n.find_child("AnimationPlayer", true, false), mod = null, chat = false, gv = false, gn = false, gw = Vector3.ZERO, clip = "", nod = 0.0, gest = 0.0, norig = true}))
			mid += n.global_position
	if not g.members.is_empty(): g.mid = mid / g.members.size()

# ---------------------------------------------------------------- sampling
func _sample_start(g: Dictionary) -> Dictionary:
	var s := {t = 0.0, face = 0.0, fn = 0, gmin = 99.0, gmax = 0.0, lock = 0.0, gest = 0, both = 0.0, gtime = 0.0, nod = 0,
		look = {partner = 0.0, vesk = 0.0, about = 0.0, ahead = 0.0}, clips = {}, mods = 0, chat = 0, mur = [], prev = {}}
	for r in g.members:
		if r.get("chat", false): s.chat += 1
	s.seen = {}
	return s

func _sample(g: Dictionary, s: Dictionary, dt: float) -> void:
	s.t += dt
	var mem: Array = g.members
	var mid := Vector3.ZERO
	for r in mem: mid += (r.n as Node3D).global_position
	mid /= mem.size()
	var mods := 0
	var gesturing := 0
	var pp: Vector3 = Game.player.global_position
	for i in mem.size():
		var r = mem[i]
		var n: Node3D = r.n
		var key := n.get_instance_id()
		var p := n.global_position
		# facing the middle (or for one person, nothing to face)
		if mem.size() > 1:
			var f := n.global_transform.basis.z; f.y = 0
			var to := mid - p; to.y = 0
			if f.length() > 0.01 and to.length() > 0.05:
				s.face += rad_to_deg(f.normalized().angle_to(to.normalized())) * dt; s.fn += 1
		for j in range(i + 1, mem.size()):
			var dd := Vector2(p.x - (mem[j].n as Node3D).global_position.x, p.z - (mem[j].n as Node3D).global_position.z).length()
			s.gmin = minf(s.gmin, dd); s.gmax = maxf(s.gmax, dd)
		var m = r.get("mod")
		if m != null and is_instance_valid(m) and m.active: mods += 1
		# gestures / nods: rising edges of life107's own timers
		var pv: Dictionary = s.prev.get(key, {g = 0.0, n = 0.0})
		var gv: float = float(r.get("gest_v", 0.0)); var nv: float = float(r.get("nod", 0.0))
		if gv > 0.0 and float(pv.g) <= 0.0: s.gest += 1
		if nv > 0.9 and float(pv.n) <= 0.9: s.nod += 1
		s.prev[key] = {g = gv, n = nv}
		if float(r.get("gest", 0.0)) > 0.3: gesturing += 1
		# where the head is
		var look := "ahead"
		if r.get("gv", false):
			var gw: Vector3 = r.gw
			if gw.distance_to(pp + Vector3(0, 1.2, 0)) < 1.5: look = "vesk"
			else:
				look = "about"
				for q in mem:
					if q != r and gw.distance_to((q.n as Node3D).global_position + Vector3(0, 1.3, 0)) < 0.8: look = "partner"
		elif r.get("gn", false): look = "about"
		s.look[look] += dt
		var ap: AnimationPlayer = r.get("ap")
		var clip := String(ap.current_animation) if ap else "-"
		s.clips[clip] = float(s.clips.get(clip, 0.0)) + dt
	if gesturing > 0: s.gtime += dt
	if gesturing > 1: s.both += dt
	s.mods = maxi(s.mods, mods)
	# lockstep: two members on the same clip within 0.08 s
	for i in mem.size():
		for j in range(i + 1, mem.size()):
			var a: AnimationPlayer = mem[i].get("ap"); var b: AnimationPlayer = mem[j].get("ap")
			if a and b and a.current_animation != "" and a.current_animation == b.current_animation:
				if absf(a.current_animation_position - b.current_animation_position) < 0.08: s.lock += dt
	# chat sounds started since last frame (Snd's 3D pool: a player whose key is a murmur, newly playing)
	for pl in Snd.pool3:
		if not is_instance_valid(pl): continue
		var id := (pl as Node).get_instance_id()
		var on: bool = (pl as AudioStreamPlayer3D).playing and String((pl as Node).get_meta("n", "")).contains("murmur")
		if not on: s.seen.erase(id); continue
		if s.seen.has(id): continue
		s.seen[id] = true
		var best := 1e9
		for q in groups: best = minf(best, (pl as Node3D).global_position.distance_to(q.mid + Vector3(0, 1.4, 0)))
		s.mur.append(best)

func _row(g: Dictionary, s: Dictionary, dist: float, area: String) -> String:
	var n: int = g.members.size()
	var mt: float = maxf(s.t * n, 0.001)
	var mins: float = maxf(s.t / 60.0 * n, 0.001)
	var clips := []
	var keys: Array = s.clips.keys(); keys.sort_custom(func(a, b): return s.clips[a] > s.clips[b])
	for k in keys: clips.append("%s %.0f%%" % [k, 100.0 * float(s.clips[k]) / mt])
	var mur: Array = s.mur; mur.sort()
	var mo: float = mur[mur.size() / 2] if not mur.is_empty() else -1.0
	return "%s\t%d\t%s\t%s\t%d\t%.1f\t%.0f\t%.2f\t%.2f\t%.2f\t%d\t%d\t%.1f\t%.2f\t%.1f\t%.2f\t%.2f\t%.2f\t%.2f\t%s\t%d\t%.1f\t%.1f,%.1f,%.1f" % [
		tag, g.id, g.kind, area, n, dist, (s.face / maxf(s.t * maxi(n, 1), 0.001)) if n > 1 else -1.0,
		s.gmin if n > 1 else -1.0, s.gmax if n > 1 else -1.0, s.lock / maxf(s.t, 0.001), s.chat, s.mods,
		s.gest / mins, s.both / maxf(s.gtime, 0.001), s.nod / mins,
		s.look.partner / mt, s.look.vesk / mt, s.look.about / mt, s.look.ahead / mt, ",".join(clips), mur.size(), mo,
		g.mid.x, g.mid.y, g.mid.z]
