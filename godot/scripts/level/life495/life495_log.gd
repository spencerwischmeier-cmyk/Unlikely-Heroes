extends Node
## life495 survey logger (`--life495-log=<file.tsv>`): what the townsfolk near Vesk are doing, area by area.
## Vesk is put at each tour spot in turn (`--life495-tour=pz_busker,tp_steamer,...`, debug spots), waits WARM s, then for
## `--life495-secs=S` (default 90) every 0.5 s each visible person within R m of him is put in one class:
##   social   with someone else: a chat group (life43 chat spots, life48-family chatters, life495 meetings), a vendor
##            serving or waving at a passer-by, a greeting under way (life495)
##   prop     using a prop (use371: rail, stall, fountain, vending + its queue; sitlean373 seated / leaning)
##   work     ambient people at a job (vendors at the counter, sweepers, ladder, gardeners, keepers), kids playing
##   walk     walking alone
##   stand    standing alone (idle / look / wave / hop by themselves)
##   scared   cowering or fleeing
## Rows: tag, spot, area (liberation.area_at of the person), person-samples per class, the social share, and the life495
## counters (meetings, greetings, serves) over the visit. `--life495-calm` puts the city in its after-the-boss calm first
## (panic._calm(), what boss_defeated does), for the free-roam survey. Quits at the end.

const U371 := preload("res://scripts/level/use371/use371.gd")
const TLOG := preload("res://scripts/level/talk399/talk399_log.gd")
const CLASSES := ["social", "prop", "work", "walk", "stand", "scared"]
const R := 40.0
const WARM := 12.0

var out := "/tmp/life495.tsv"
var secs := 90.0
var tag := "run"
var tour: Array = ["pz_busker", "tp_steamer", "docks_plaza", "tp_koi"]
var rows: PackedStringArray = []
var roles := {}                 # life495 role -> samples / samples touching a collider (knee or chest ball)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life495-log="): out = a.substr(14)
		elif a.begins_with("--life495-secs="): secs = float(a.substr(15))
		elif a.begins_with("--life495-tag="): tag = a.substr(14)
		elif a.begins_with("--life495-tour="): tour = Array(a.substr(15).split(","))
	rows.append("tag\tspot\tarea\tsamples\t" + "\t".join(CLASSES) + "\tsocial_share\tmeets\tgreets\tserves\tjoins\tl495_n\tl495_clip\tall_n\tall_clip")
	_run.call_deferred()

func _wait(s: float) -> bool:
	var t := 0.0
	while t < s:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
		t += get_process_delta_time()
		preload("res://scripts/level/afk301/afk301.gd").last_input = preload("res://scripts/level/afk301/afk301.gd").now()
	return true

func _l495() -> Node:
	return Game.level.get_node_or_null("Life495") if Game.level else null

func _run() -> void:
	if not await _wait(30.0): return
	if OS.get_cmdline_user_args().has("--life495-calm"):
		var pn: Node = Game.level.get_node_or_null("Panic")
		if pn and pn.has_method("_calm"): pn._calm()
	var lib = Game.main.get_node_or_null("Liberation") if Game.main else null
	var pl = Game.player
	if OS.get_cmdline_user_args().has("--life495-follow"):
		# (alongside another tool that moves Vesk, e.g. clip231's tour): sample wherever he is
		var byf := {}
		var tf := 0.0
		while tf < secs:
			if not await _wait(0.5): return
			tf += 0.5
			_sample(byf, pl.global_position, lib)
			if int(tf * 2.0) % 120 == 0: print("[life495-log] follow %.0f s clip by role %s" % [tf, str(roles)])
		for a in byf: _row("follow", a, byf[a], [0, 0, 0, 0])
		_write()
		print("[life495-log] clip by role %s" % str(roles))
		return
	for sp in tour:
		if not Game.level.debug_spots.has(sp): print("[life495-log] no spot ", sp); continue
		var s: Array = Game.level.debug_spots[sp]
		pl.global_position = (s[0] as Vector3) + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		Game.cam.yaw = float(s[1]); pl.face_yaw = Game.cam.yaw
		if not await _wait(WARM): return
		var l5 := _l495()
		var st0: Dictionary = (l5.stats as Dictionary).duplicate() if l5 else {}
		var by := {}          # area -> {class: n}
		var t := 0.0
		while t < secs:
			if not await _wait(0.5): return
			t += 0.5
			pl.global_position = Vector3(pl.global_position.x, pl.global_position.y, pl.global_position.z)
			_sample(by, pl.global_position, lib)
		var st1: Dictionary = l5.stats if l5 else {}
		var dd := func(k: String) -> int: return int(st1.get(k, 0)) - int(st0.get(k, 0))
		var tot := {}
		for a in by:
			_row(sp, a, by[a], [dd.call("meets"), dd.call("greets"), dd.call("serves"), dd.call("joins")])
			for c in by[a]: tot[c] = int(tot.get(c, 0)) + int(by[a][c])
		_row(sp, "ALL", tot, [dd.call("meets"), dd.call("greets"), dd.call("serves"), dd.call("joins")])
		_write()
		print("[life495-log] %s done %s" % [sp, str(tot)])
	_write()
	print("[life495-log] clip by role %s" % str(roles))
	print("[life495-log] done, %d rows -> %s" % [rows.size() - 1, out])
	get_tree().quit()

func _row(sp: String, area: String, c: Dictionary, ev: Array) -> void:
	var n := 0
	for k in CLASSES: n += int(c.get(k, 0))
	var cols: PackedStringArray = [tag, sp, area, str(n)]
	for k in CLASSES: cols.append(str(int(c.get(k, 0))))
	cols.append("%.3f" % (float(c.get("social", 0)) / maxf(n, 1)))
	for e in ev: cols.append(str(e))
	for k in ["l495_n", "l495_clip", "all_n", "all_clip"]: cols.append(str(int(c.get(k, 0))))
	rows.append("\t".join(cols))

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")

func _add(by: Dictionary, area: String, cl: String) -> void:
	if not by.has(area): by[area] = {}
	by[area][cl] = int(by[area].get(cl, 0)) + 1

func _sample(by: Dictionary, pp: Vector3, lib) -> void:
	var crowd: Node = U371.find_crowd(get_tree())
	var l5 := _l495()
	if crowd:
		for p in crowd.people:
			if p.state == "gone" or not is_instance_valid(p.node) or not (p.node as Node3D).visible: continue
			if (p.pos as Vector3).distance_to(pp) > R: continue
			_add(by, _area(lib, p.pos), classify(p, l5))
			_add(by, _area(lib, p.pos), "all_n")
			if _clips(p): _add(by, _area(lib, p.pos), "all_clip")
			# life495's people (chatting, greeting, served, carrying): a knee and a chest ball against the level's colliders
			if l5 != null and (l5.social(p) or l5.working(p)):
				_add(by, _area(lib, p.pos), "l495_n")
				var role := "cargo" if p.has("l495c") else ("serve" if p.has("l495s") else ("chat" if p.has("l495") else "greet"))
				if role == "chat" and is_same((p.l495 as Dictionary).get("go"), p): role = "chat_walk"
				var hit := _clips(p)
				roles[role + "_n"] = int(roles.get(role + "_n", 0)) + 1
				if hit and role == "cargo" and roles.size() < 60:
					var c: Dictionary = p.l495c
					var k := "cargo_hit %s %s %s %s" % [String(c.st), String(p.state), _hit_name, "holder" if is_same(c.holder, p) else ("by" if is_same(c.by, p) else "to")]
					roles[k] = int(roles.get(k, 0)) + 1
				if hit:
					_add(by, _area(lib, p.pos), "l495_clip")
					roles[role + "_clip"] = int(roles.get(role + "_clip", 0)) + 1
	var chat := {}
	for c in TLOG.chatters(get_tree()): chat[(c[0] as Node).get_instance_id()] = true
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		if not (n is Node3D) or not (n as Node3D).is_visible_in_tree(): continue
		var gp: Vector3 = (n as Node3D).global_position
		if gp.distance_to(pp) > R: continue
		var cl := "work"
		if chat.has(n.get_instance_id()): cl = "social"
		elif l5 and l5.serving(n): cl = "social"
		elif n.has_meta(&"vend227"):
			var v = _vend_state(n)
			if v == "wave": cl = "social"
		_add(by, _area(lib, gp), cl)
	# life43's moving routines (kids with a pet, the sweeper, the fisher) are not in the group
	var l43: Node = Game.level.get_node_or_null("Life43")
	if l43 and l43.get("groups") != null:
		for g in l43.groups:
			if g.root == null or not is_instance_valid(g.root) or not (g.root as Node3D).is_visible_in_tree(): continue
			var k := String(g.d.get("k", ""))
			if not k in ["kids", "sweep", "fisher"]: continue
			if (g.at as Vector3).distance_to(pp) > R: continue
			_add(by, _area(lib, g.at), "work")

var _ball := SphereShape3D.new()
var _hit_name := ""
func _clips(p: Dictionary) -> bool:
	_ball.radius = 0.2
	var space := (p.node as Node3D).get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _ball; q.collision_mask = 0xFFFFFFFF
	var sc: float = (p.node as Node3D).scale.y
	for h in [0.45, 1.05]:
		q.transform = Transform3D(Basis(), (p.pos as Vector3) + Vector3(0, h * sc, 0))
		for r in space.intersect_shape(q, 4):
			var col: Object = r.collider
			if col == null or col == Game.player or col is Area3D or col is CharacterBody3D or col is RigidBody3D: continue
			_hit_name = "%s@%.2f" % [String((col as Node).name) if col is Node else "?", h]
			return true
	return false

func _vend_state(n: Node) -> String:
	var v227: Node = Game.level.get_node_or_null("Vend227")
	if v227 == null: return ""
	for v in v227.vendors:
		if v.n == n: return String(v.st)
	return ""

func _area(lib, p: Vector3) -> String:
	var a: String = lib.area_at(p) if lib and lib.has_method("area_at") else ""
	return a if a != "" else "-"

## one crowd person's class (also life495's own debug)
static func classify(p: Dictionary, l5) -> String:
	if l5 != null and l5.social(p): return "social"
	if l5 != null and l5.working(p): return "work"
	if p.has("sl") or p.get("u371_on", false) or (p.has("u371") and p.state == "react"): return "prop"
	if p.get("keeper", false) and p.state != "walk": return "work"
	if p.state == "cower" or p.flee_from != Vector3.ZERO: return "scared"
	if p.state == "queue" or p.state == "board": return "prop"
	if p.state == "walk": return "walk"
	return "stand"
