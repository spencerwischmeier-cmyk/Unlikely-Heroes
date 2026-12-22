extends Node
## finds499 probe (`--finds499-probe[=out]`, headless, with --no-title --no-bots --no-cutscenes --no-capture --save=<scratch>, ~3 min): the 18 one-off
## finds (menus.FIND_AREAS), which finds247_probe (washers, pages) and reach418_probe (caches, laid sprockets) do not visit. One row each:
##   way     ping273's walk graph from the nearest checkpoint to the find: metres, or how far short it stops
##   sides   of 12 floor spots round it, how many Vesk fits on and can run in from
##   got     the autopilot runs in from up to 4 sides (double jump if it is up high) and does what the find asks for with real key presses:
##           stand on it, or swing the wrench at it. The save key has to appear.
## `--finds499-only=key,key`. PASS / FAIL, quits.
const Menus := preload("res://scripts/systems/menus.gd")
const P273 := preload("res://scripts/level/ping273/ping273.gd")
const TRY := 9.0
## key -> [live node, member, "stand" | "hit"]; a Rect2 member takes its height from the fourth entry
const AT := {
	"junk:lucky_clank": ["JunkOpening", "clank_at", "hit"], "junk:tram_roof": ["JunkOpening", "roof", "stand", "roof_y"], "junk:crash_board": ["SkyPolish", "board_at", "hit"],
	"plaza:busker": ["PlazaPolish", "busker_at", "hit"], "plaza:lookout": ["PlazaPolish", "gallery", "stand", "gallery_y"], "docks:scale": ["PlazaPolish", "scale_at", "stand"],
	"docks:shelf": ["PlazaPolish", "shelf", "stand", "shelf_y"], "docks:cards": ["SkyPolish", "cards_at", "stand"],
	"terrace:steamer": ["TerracePolish", "steamer_at", "hit"], "terrace:pepper": ["TerracePolish", "sack_at", "stand"],
	"gardens:topiary": ["TerracePolish", "topiary_at", "hit"], "gardens:koi": ["TerracePolish", "feeder_at", "stand"],
	"pylon:phone": ["YardPolish", "phone_at", "hit"], "pylon:perch": ["YardPolish", "perch", "stand", "perch_y"], "mast:radio": ["SkyPolish", "radio_at", "hit"],
	"yard:clock": ["YardPolish", "clock_at", "hit"], "yard:unit42": ["YardPolish", "unit_at", "stand"], "yard:suggest": ["YardPolish", "box_at", "hit"],
}
const HIGH := { "terrace:pepper": 1.15 }      # what he stands on is this far over the point named
## finds with one way on: where traversal's own cases for them set off (dk_shelf: the fish crates; mast_perch_p2: the pylon top)
const FROM := { "docks:shelf": Vector3(64.7, 1.5, 43.05), "pylon:perch": Vector3(53.3, 23.2, -69.0) }

var out := ""
var only: PackedStringArray = []
var rows: Array = []
var bad := 0
var _ex: Array[RID] = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--finds499-probe="): out = a.substr(17)
		elif a.begins_with("--finds499-only="): only = a.substr(16).split(",")
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[finds499] ", s)

func _ticks(s: float) -> void:
	for i in int(s * Engine.physics_ticks_per_second): await get_tree().physics_frame

func _rel() -> void:
	for a in ["move_forward", "jump", "melee"]: Input.action_release(a)

func _pos(key: String) -> Vector3:
	var d: Array = AT[key]
	var n: Node = Game.level.find_child(d[0], true, false)
	if n == null: return Vector3.INF
	var v = n.get(d[1])
	if v is Rect2:
		var c := (v as Rect2).get_center()
		return Vector3(c.x, float(n.get(d[3])), c.y) if (v as Rect2).size.x > 0.0 else Vector3.INF
	return v if v is Vector3 else Vector3.INF

func _run() -> void:
	await _ticks(4.0)
	_ex = [Game.player.get_rid()]
	for z in Game.level.zones: Game.complete(z.id)      # no fight may hold a find's quiet moment back
	Game.complete("dodger_launch")
	if P273.inst: P273.inst.bake_now()
	var keys: Array = []
	for a in Menus.FIND_AREAS: keys += (a.keys as Array) + (a.get("more", []) as Array)
	for k in keys:
		if not AT.has(k): bad += 1; _row("FAIL %-18s is not in this probe's list" % k); continue
		if only.is_empty() or only.has(k): await _one(k)
	_row("%s, %d finds" % ["ALL PASS" if bad == 0 else "%d FAILED" % bad, keys.size()])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit(0 if bad == 0 else 1)

func _one(key: String) -> void:
	var p := _pos(key)
	if p == Vector3.INF: bad += 1; _row("FAIL %-18s was not built" % key); return
	var foot := p + Vector3(0, HIGH.get(key, 0.0), 0)
	var hit: bool = AT[key][2] == "hit"
	var sides := _floors(foot, 2.2 if hit else 2.5, 6.0)
	if FROM.has(key): sides.push_front(FROM[key])
	var got := false
	var how := ""
	if Game.data.collected.get(key, false): got = true; how = "taken on the way"
	for s in sides.slice(0, 4):
		if got: break
		how = await _try(key, foot, s, hit)
		got = Game.data.collected.get(key, false)
	if not got:      # right on it: the way in fails, not the find
		how += "; standing at it: "
		_put(foot + (Vector3(1.2, 0.2, 0) if hit else Vector3(0, 0.3, 0)), p)
		await _act(key, p, hit, 6.0)
		how += "got" if Game.data.collected.get(key, false) else "missed too"
	if not got: bad += 1
	_row("%s %-18s %-22s way %-26s sides %2d  %s" % ["PASS" if got else "FAIL", key, p.snapped(Vector3.ONE * 0.1), _way(foot), sides.size(), how])
	_rel()
	await _ticks(0.3)

func _put(at: Vector3, look: Vector3) -> void:
	var v: CharacterBody3D = Game.player
	v.set("riding", false); v.set("swing_hook", null)
	v.global_position = at; v.velocity = Vector3.ZERO; v.set("respawn_pos", at)
	_face(look)

func _face(look: Vector3) -> void:
	var v: CharacterBody3D = Game.player
	var d := Vector2(look.x - v.global_position.x, look.z - v.global_position.z)
	if d.length() < 0.3: return
	Game.cam.yaw = atan2(d.x, d.y); v.set("face_yaw", Game.cam.yaw)

func _hush() -> void:      # a cast line would hold the find back
	Snd.voice_queue.clear()
	if Snd.voice_player: Snd.voice_player.stop()

func _try(key: String, foot: Vector3, from: Vector3, hit: bool) -> String:
	_put(from, foot)
	await _act(key, foot, hit, TRY)
	var d := (Game.player as Node3D).global_position.distance_to(foot)
	return "got, from %.1f m off" % Vector2(from.x - foot.x, from.z - foot.z).length() if Game.data.collected.get(key, false) else "missed, ended %.1f m off" % d

## run at it, jump twice when it is higher than a step, swing when close
func _act(key: String, at: Vector3, hit: bool, secs: float) -> void:
	var v: CharacterBody3D = Game.player
	var hz := Engine.physics_ticks_per_second
	var jump := -1
	for i in int(secs * hz):
		if Game.data.collected.get(key, false): break
		if i % hz == 0: _hush()
		var d := Vector2(at.x - v.global_position.x, at.z - v.global_position.z).length()
		var up := at.y - v.global_position.y
		_face(at)
		var near := 1.7 if hit else 0.25
		if d > near: Input.action_press("move_forward")
		else: Input.action_release("move_forward")
		if jump < 0 and v.is_on_floor() and d > near and (up > 0.6 and d < 3.2 or _edge(at)): jump = i
		if jump >= 0:
			var j := i - jump
			if j == 0 or (j == int(0.34 * hz) and up > 0.2): Input.action_press("jump")
			elif j == int(0.26 * hz) or j == int(0.6 * hz): Input.action_release("jump")
			elif j > int(1.4 * hz) and v.is_on_floor(): jump = -1
		if hit and d < 2.4:
			if i % int(0.75 * hz) == 0: Input.action_press("melee")
			elif i % int(0.75 * hz) == 4: Input.action_release("melee")
		await get_tree().physics_frame
	_rel()

## the floor ends a step ahead of him
func _edge(at: Vector3) -> bool:
	var v: Vector3 = Game.player.global_position
	var c := v + Vector3(at.x - v.x, 0, at.z - v.z).normalized() * 0.7
	var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.6, 0), c - Vector3(0, 0.9, 0), 1); q.exclude = _ex
	return Game.main.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## floor spots round it that Vesk fits on, with nothing between them and the find but the find itself; lowest climb first
func _floors(p: Vector3, r0: float, r1: float) -> Array:
	var ss := Game.main.get_world_3d().direct_space_state
	var per := {}
	for ring in [r0, (r0 + r1) * 0.5, r1]:
		for k in 12:
			var c := p + Vector3(sin(TAU * k / 12.0) * ring, 0, cos(TAU * k / 12.0) * ring)
			var rq := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c - Vector3(0, 7.0, 0)); rq.exclude = _ex; rq.collision_mask = 1
			var h := ss.intersect_ray(rq)
			if h.is_empty() or (h.normal as Vector3).y < 0.8 or (h.position as Vector3).y > p.y + 0.6: continue
			var sh := CapsuleShape3D.new(); sh.radius = 0.4; sh.height = 1.6
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.transform = Transform3D(Basis(), h.position + Vector3(0, 0.95, 0)); q.exclude = _ex; q.collision_mask = 1
			if not ss.intersect_shape(q, 1).is_empty(): continue
			var score: float = (p.y - (h.position as Vector3).y) * 2.0 + ring
			if not per.has(k) or score < per[k][0]: per[k] = [score, h.position + Vector3(0, 0.1, 0)]
	var l: Array = per.values()
	l.sort_custom(func(a, b): return a[0] < b[0])
	return l.map(func(e): return e[1])

func _way(p: Vector3) -> String:
	var g: Node = P273.inst
	if g == null or not g.get("ready_"): return "-"
	var b: int = g.node_near(p, 2, 3.0, 3.0)
	if b < 0: return "no node at it"
	var cps: Array = Game.level.checkpoints.map(func(c): return (c.pos if c is Dictionary else c.global_position) as Vector3)
	cps.sort_custom(func(x, y): return x.distance_to(p) < y.distance_to(p))
	var short := INF
	for c in cps.slice(0, 3):
		var a: int = g.node_near(c, 3, 3.0, 2.0)
		if a < 0: continue
		var path: PackedInt32Array = g.find_path(a, b, 60000, true)
		if not path.is_empty() and not g.get("partial"):
			var ln := 0.0
			for k in range(1, path.size()): ln += (g._pos(path[k - 1]) as Vector3).distance_to(g._pos(path[k]))
			return "%.0f m from a checkpoint" % ln
		var lb: int = g.get("last_best")
		if lb >= 0: short = minf(short, (g._pos(lb) as Vector3).distance_to(p))
	return "stops %.0f m short" % short
