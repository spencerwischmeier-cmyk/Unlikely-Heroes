extends Node
## return234: life comes back to a freed zone over about a minute, instead of popping in. Off with `--no-return234`.
## liberation.gd frees an area live (its zone is done): before this, 3 people per island appeared at random spots of it within
## ~4 s (often in plain view), a wrecked stall sprang back up in front of Vesk 2-3 s later and its keeper appeared beside it.
## Now, only for a LIVE liberation (a Continue / checkpoint restore still puts everything in its end state at once):
##  - PEOPLE   RETURNERS per island (Device.scale) come back spread over the next ~60 s, one at a time. Each appears at a walkable
##             cell in a strip along the island's edge (the shopfronts, gates, stairs) that the camera cannot see (outside the
##             frustum, behind something, or far off; never within 8 m of the lens or Vesk), peeks round (look / cower) and then sneaks or walks in to the middle.
##             Nobody is placed in view: a spawn that finds no hidden spot tries again a second later (and gives up after 25 s).
##  - STALLS   a reopened stall stays put away until its spot is out of view (at least 6-20 s after the zone is freed), then
##             unfolds (the old scale tween); after 45 s it unfolds even in view (a stall reopening on camera is fine, a pop is not).
##  - KEEPERS  a stall's keeper comes back a few seconds after the stall is up, again only where the camera does not see him.
##  - VENDORS  vend227's stall vendors open their counters staggered, 10-40 s after the zone is freed (open_ok below).
##  - CHEERS   a returner who has walked in may wave / hop / cheer at Vesk when he is 3-14 m away, via liberation's own _greet
##             (its existing lines, its own cooldown), voiced only if voice176 allows a citizen line just now. At most one every 4 s.
## Cost: one frustum test and at most one ray per pending spawn per 0.25 s, only during the minute after an area is freed.
## Flags: --no-return234, --return234-log, --return234-test (return234_test.gd), --return234-shots=<prefix>.

const Device := preload("res://scripts/device.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-return234")

const SPREAD := 58.0          # s, the returners arrive over this
const FIRST := 3.0            # s, the first one
const EDGE := 3.5             # m, the strip along the island edge they appear in
const FAR := 62.0             # m, past this a spawn counts as out of sight
const NEAR_R := 8.0           # m, closer than this to the lens or to Vesk always counts as in sight
const GIVE_UP := 25.0         # s, a spawn that never finds a hidden spot is dropped
const STALL_MIN := 6.0
const STALL_MAX := 45.0
const GREET_GAP := 4.0

var log_on := OS.get_cmdline_user_args().has("--return234-log")
var lib: Node
var t := 0.0
var _tick := 0.0
var _greet_t := 0.0
var rng := RandomNumberGenerator.new()
var pend: Array = []          # { a, li, isl, at, tries_until }
var stalls: Array = []        # { n, at, s, from, done }
var keepers: Array = []       # { a, at, after }
var mine: Array = []          # returners spawned here (people dicts)
var freed_t := {}             # area -> t when freed live
var stats := { spawned = 0, dropped = 0, in_view = 0, retries = 0, stalls = 0, stalls_in_view = 0, keepers = 0, greets = 0, voiced = 0 }
var spawns: Array = []        # { t, a, pos, seen } (the test reads these)

static func node() -> Node:
	if not ON or Game.level == null: return null
	return Game.level.get_node_or_null("Return234")

func _ready() -> void:
	rng.randomize()
	process_priority = 30

# ------------------------------------------------------------------ hooks from liberation.gd (live only)
## the area's returners: true when taken (liberation then spawns none itself)
static func take(l: Node, a: String) -> bool:
	var me := node()
	if me == null: return false
	me._take(l, a)
	return true

static func stall(l: Node, n: Node3D, at: Vector3) -> bool:
	var me := node()
	if me == null: return false
	me.lib = l
	var s := n.scale
	n.visible = false
	me.stalls.append({ n = n, at = at, s = s, from = me.t + me.rng.randf_range(STALL_MIN, 20.0), done = false })
	return true

static func keeper(l: Node, a: String, at: Vector3) -> bool:
	var me := node()
	if me == null: return false
	me.lib = l
	me.keepers.append({ a = a, at = at, after = me.t + 5.0 })
	return true

## vend227: may this vendor's counter open yet? (staggered over 10-40 s after a live liberation; always yes otherwise)
static func open_ok(a: String, key: int) -> bool:
	var me := node()
	if me == null or not me.freed_t.has(a): return true
	return me.t - float(me.freed_t[a]) >= 10.0 + float(absi(key) % 300) / 10.0

func _take(l: Node, a: String) -> void:
	lib = l
	freed_t[a] = t
	var per := Device.scale(5)
	var list: Array = []
	for isl in l.AREAS[a].islands:
		var li: int = l._layer_for(isl)
		if li < 0: continue
		for k in per: list.append([li, isl])
	list.shuffle()
	for i in list.size():
		var at := t + FIRST + SPREAD * float(i) / maxf(1.0, float(list.size())) + rng.randf_range(0.0, 2.0)
		pend.append({ a = a, li = list[i][0], isl = list[i][1], at = at, until = at + GIVE_UP })
	if log_on: print("[return234] %s freed: %d returners over %.0f s" % [a, list.size(), SPREAD])

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	t += dt
	_greet_t -= dt
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.25
	if lib == null or not is_instance_valid(lib): return
	var crowd: Node = lib.crowd
	if crowd == null or not is_instance_valid(crowd) or crowd.get("ready_") != true: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	_people(crowd, cam)
	_stalls(cam)
	_keepers(cam)
	_greets(crowd)

func _people(crowd: Node, cam: Camera3D) -> void:
	var i := 0
	while i < pend.size():
		var e: Dictionary = pend[i]
		if t < float(e.at): i += 1; continue
		if t > float(e.until):
			stats.dropped += 1; pend.remove_at(i); continue
		if _spawn_one(crowd, cam, e): pend.remove_at(i); return       # one a tick at most
		stats.retries += 1
		e.at = t + 1.0
		i += 1

## a hidden walkable cell along the island's edge; spawn there, peek, then walk in
func _spawn_one(crowd: Node, cam: Camera3D, e: Dictionary) -> bool:
	var ly: Dictionary = crowd.layers[e.li]
	var r: Rect2 = lib.L.islands[e.isl]
	var strips := [Rect2(r.position.x, r.position.y, r.size.x, EDGE), Rect2(r.position.x, r.end.y - EDGE, r.size.x, EDGE),
		Rect2(r.position.x, r.position.y, EDGE, r.size.y), Rect2(r.end.x - EDGE, r.position.y, EDGE, r.size.y)]
	for k in 8:
		var c: Vector2i = crowd._random_cell(ly, strips[rng.randi() % 4], 6)
		if c.x < 0: continue
		var pos: Vector3 = crowd._world(ly, c)
		if seen(cam, pos): continue
		var p: Dictionary = crowd._spawn({ layer = e.li, rect = Rect2(pos.x - 0.4, pos.z - 0.4, 0.8, 0.8) }, "roam")
		if p.is_empty(): return false
		var home: Rect2 = r.grow(-1.5)
		p.home = home; p.area_home = home; p.lib = true; p.area = e.a; p.r234 = true
		if rng.randf() < 0.5:
			p.creep = true
			crowd._react(p, "cower" if rng.randf() < 0.4 else "look", rng.randf_range(1.0, 2.2))
		else:
			crowd._react(p, "look", rng.randf_range(0.6, 1.6))
		mine.append(p)
		stats.spawned += 1
		var vis := seen(cam, p.pos)
		if vis: stats.in_view += 1
		spawns.append({ t = t, a = e.a, pos = p.pos, seen = vis })
		if log_on: print("[return234] %s returner %d at %s (%.0f m from the lens)" % [e.a, stats.spawned, (p.pos as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), cam.global_position.distance_to(p.pos)])
		return true
	return false

## could the camera see a person standing at `pos`? (in the frustum, near enough and nothing solid in between)
func seen(cam: Camera3D, pos: Vector3) -> bool:
	var head := pos + Vector3(0, 1.0, 0)
	var lens := cam.global_position
	if lens.distance_to(head) < NEAR_R: return true          # right behind the lens counts too: a turn would show him at once
	if Game.player and (Game.player as Node3D).global_position.distance_to(pos) < NEAR_R: return true
	if lens.distance_to(head) > FAR: return false
	if not (cam.is_position_in_frustum(head) or cam.is_position_in_frustum(pos + Vector3(0, 0.2, 0)) or cam.is_position_in_frustum(pos + Vector3(0, 1.8, 0))): return false
	var q := PhysicsRayQueryParameters3D.create(lens, head)
	q.collision_mask = 1
	if Game.player: q.exclude = [(Game.player as CollisionObject3D).get_rid()]
	var h := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	return h.is_empty() or (h.position as Vector3).distance_to(head) < 0.4

func _stalls(cam: Camera3D) -> void:
	for s in stalls:
		if s.done or t < float(s.from): continue
		var n: Node3D = s.n if is_instance_valid(s.n) else null
		if n == null: s.done = true; continue
		var vis := seen(cam, s.at)
		if vis and t < float(s.from) + STALL_MAX: continue
		s.done = true
		stats.stalls += 1
		if vis: stats.stalls_in_view += 1
		var sc: Vector3 = s.s
		n.scale = Vector3(sc.x, sc.y * 0.05, sc.z)
		n.visible = true
		var tw := create_tween()
		tw.tween_property(n, "scale", sc, 0.6 if vis else 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for k in keepers:
			if (k.at as Vector3).distance_to(s.at) < 0.5: k.after = maxf(float(k.after), t + 3.0)
		if log_on: print("[return234] stall at %s reopens (%s)" % [(s.at as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), "in view" if vis else "out of view"])

func _keepers(cam: Camera3D) -> void:
	var i := 0
	while i < keepers.size():
		var k: Dictionary = keepers[i]
		if t < float(k.after): i += 1; continue
		var up := true
		for s in stalls: if not s.done and (s.at as Vector3).distance_to(k.at) < 0.5: up = false
		if not up or _seen_patch(cam, k.at, 2.6): i += 1; continue
		keepers.remove_at(i)
		var before: int = lib.crowd.people.size()
		lib._keeper(k.a, k.at, true)
		if lib.crowd.people.size() > before:
			stats.keepers += 1
			var p: Dictionary = lib.crowd.people[-1]
			p.r234 = true
			mine.append(p)
			spawns.append({ t = t, a = k.a, pos = p.pos, seen = seen(cam, p.pos) })
			if spawns[-1].seen: stats.in_view += 1
		return

## liberation._keeper puts him anywhere in a 5 x 5 m patch round the stall: all of it must be out of sight
func _seen_patch(cam: Camera3D, at: Vector3, r: float) -> bool:
	for o in [Vector3.ZERO, Vector3(r, 0, r), Vector3(-r, 0, r), Vector3(r, 0, -r), Vector3(-r, 0, -r), Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
		if seen(cam, at + o): return true
	return false

## a returner who has walked in greets Vesk now and then (liberation's _greet: its anims, lines and cooldown)
func _greets(crowd: Node) -> void:
	if _greet_t > 0.0 or Game.player == null or Game.input_locked: return
	var pp: Vector3 = Game.player.global_position
	for p in mine:
		if p.get("r234_greet", false) or not is_instance_valid(p.node) or not p.active: continue
		if p.state == "walk": p.r234_walked = true; continue
		if not p.get("r234_walked", false): continue
		if p.get("creep", false) or p.state != "react" or float(p.get("cheer_at", -1e9)) > lib.t: continue
		var d: float = (p.pos as Vector3).distance_to(pp)
		if d < 3.0 or d > 14.0 or absf(p.pos.y - pp.y) > 2.5: continue
		if lib._bots_near(pp, 20.0): return
		p.r234_greet = true
		var speak := V176.world_ok("citizen", 2.5)
		lib._greet(p, speak)
		stats.greets += 1
		if speak: stats.voiced += 1
		_greet_t = GREET_GAP
		return
