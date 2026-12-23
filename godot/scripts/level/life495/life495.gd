extends Node
## life495 (2026-12-21, H303, `--no-life495` = off): townsfolk doing things together. Existing crowd people (panic/crowd.gd),
## clips and props only: nobody new, no new clips, voices or meshes. Calm or freed people only (crowd.calm after the boss, or
## p.lib in a liberated area), never near danger (danger364: a bot, a blast, a fight).
## Survey (life495_log.gd, before): about 0-3 % of the townsfolk near Vesk were doing anything with someone else. The
## life43 / life48 chat spots and crews are fixed pairs; the crowd itself walked and stood alone (report.md has the table).
##   MEET   a calm walker heading off somewhere sometimes picks a neighbour standing about (2.5-14 m away, same home) and walks
##          over for a chat instead: the one waited for turns to them and waves as they come up, the one arriving waves too.
##          They stand GAP apart, face each other and take turns (the speaker's life107 hand gesture early in the turn, the
##          listener nods; heads on the partner, Vesk only from close up, as talk399 does for the fixed pairs), now and then a
##          little laugh (hop). A third can join a pair (they stand in a triangle). After 9-22 s someone waves goodbye and they
##          go their own ways, each with a cooldown. Any member taken by something else (a scare, a cheer, Vesk's push, a
##          danger, the panic) ends it for them; the rest carry on if two are left.
##   GREET  two calm people passing within ~4.5 m (one walking toward the other) glance at each other; a walker nods, someone
##          standing waves. Now and then the walker stops and goes over to chat (a MEET).
##   SERVE  a browser at a stall counter (use371) with a working vendor behind it (vend227) gets served: the vendor turns to
##          them, both reach over the counter (carry), the customer nods and heads off a moment later; the vendor waves.
## Crowd hooks are single lines in crowd.gd (_go: go(); _follow at the end of a path: arrive()); one in vend227._step (vend()).
## Cost: work only for people within ACT of Vesk, a scan at 3 Hz; per-frame work only for the few in a meeting or greeting.

static var ON := not OS.get_cmdline_user_args().has("--no-life495")
static var inst: Node = null
const L828 := preload("res://scripts/level/l828/l828.gd")
const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const L916 := preload("res://scripts/level/l916/l916.gd")   # l916: only places that can be walked to
const Device := preload("res://scripts/device.gd")
const U371 := preload("res://scripts/level/use371/use371.gd")
const D364 := preload("res://scripts/level/danger364/danger364.gd")

const ACT := 45.0                 # m round Vesk: beyond it nobody starts anything (nobody would see it)
const MEET_P := 0.3               # a calm walker heading off: chance to pick someone to chat with
const MEET_R := Vector2(2.5, 14.0)
const JOIN_P := 0.3               # of those picks, a pair already chatting (a third joins) when one is in reach
const GAP := 1.25                 # m between two chatting
const CHAT_DUR := Vector2(9.0, 22.0)
const COOL := Vector2(25.0, 55.0) # per person, after a chat
const L796 := preload("res://scripts/level/l796/l796.gd")
const WAIT_MAX := 14.0            # s the one waited for waits before giving up
const GREET_R := Vector2(1.4, 4.5)
const GREET_P := 0.45
const GREET_COOL := Vector2(14.0, 30.0)
const GREET_MEET_P := 0.22        # a walker greeting someone standing stops to chat
const SERVE_R := 3.4              # m from the vendor to a browser at the counter
const SERVE_COOL := Vector2(10.0, 20.0)
const BOT_R := 26.0
const TICK := 0.2                 # s: a group's checks, turns of talk, heads and clips (its facing eases every frame)               # no new starts with a live bot this near (notice195's fight radius)

var crowd: Node = null
var rng := RandomNumberGenerator.new()
var t := 0.0
var groups: Array = []            # {mem: [p], go: p|null (on the way), spot: Vector3, phase, t, spk, turn, wait_t}
var greets: Array = []            # {a: p, b: p, t, nod_a, nod_b, wave_b, prev_b}
var serves: Array = []            # {v: vend227 record, p: crowd person, t}
var stats := {meets = 0, joins = 0, chats = 0, ends = 0, broken = 0, gaveup = 0, greets = 0, greet_meets = 0, serves = 0, laughs = 0, apart = 0, picks = 0, lifts = 0, hands = 0, sets = 0, dropped = 0}
var scan_t := 0.5
var debug := OS.get_cmdline_user_args().has("--life495-debug")
var cost := OS.get_cmdline_user_args().has("--life495-cost")
var _us := 0; var _fr := 0; var _ct := 0.0
var _sec := [0, 0, 0, 0, 0, 0]          # (--life495-cost: groups, greets+serves, scan, crowd._go hook)
var _ball := SphereShape3D.new()
var _post: Node = null
var spots: Node = null          # life495_spots.gd: use371 spots reached through a thin prop (clip231's collider:Level hits)
var cargo: Node = null          # life495_cargo.gd: dock workers moving crates hand to hand
var extra: Array = []           # {p, nod}: a nod of thanks (cargo hand-over)
var _meet_p: float = MEET_P * (0.6 if Device.phone() else 1.0)

func _ready() -> void:
	inst = self
	rng.seed = 495
	_ball.radius = 0.28
	process_priority = 50             # after the crowd's step (0), before life107 (100) reads yaw and gaze
	var post := Node.new(); post.name = "Post"; post.set_script(load("res://scripts/level/life495/life495_post.gd"))
	add_child(post); _post = post
	if not OS.get_cmdline_user_args().has("--no-life495-cargo"):
		cargo = Node.new(); cargo.name = "Cargo"; cargo.set_script(load("res://scripts/level/life495/life495_cargo.gd")); cargo.l5 = self
		add_child(cargo)
	if not OS.get_cmdline_user_args().has("--no-life495-spots"):
		spots = Node.new(); spots.name = "Spots"; spots.set_script(load("res://scripts/level/life495/life495_spots.gd"))
		add_child(spots)

func _exit_tree() -> void:
	if inst == self: inst = null; L796.clear()

# ------------------------------------------------------------------ who can take part
func _calm_p(p: Dictionary) -> bool:
	return crowd != null and (crowd.calm or p.get("lib", false))

## a crowd person free to start something social
func ok_person(p: Dictionary) -> bool:
	if not _calm_p(p) or p.role == "evac" or p.get("keeper", false) or p.get("tipper", false): return false
	if p.flee_from != Vector3.ZERO or p.get("creep", false) or p.state == "gone" or not p.active: return false
	if p.has("sl") or p.has("u371") or p.has("l495") or p.has("l495c"): return false
	return true

func _vesk() -> Vector3:
	var pl: Node3D = Game.player
	return pl.global_position if pl and is_instance_valid(pl) and pl.is_inside_tree() else Vector3(1e6, 0, 1e6)

func _bot_near(pos: Vector3) -> bool:
	for b in crowd.bots:
		if (b as Vector3).distance_squared_to(pos) < BOT_R * BOT_R: return true
	return D364.danger_at(crowd, pos) != Vector3.INF

## someone looking out over a rail (use371), not a bench sitter or a rail leaner (sitlean373): free to turn round for a chat
func _at_rail(q: Dictionary) -> bool:
	if not q.has("u371") or not q.get("u371_on", false) or q.has("sl") or U371.inst == null: return false
	if not _calm_p(q) or q.flee_from != Vector3.ZERO or q.has("l495") or q.has("l495c") or q.role == "evac": return false
	var i := int(q.u371)
	return i >= 0 and i < U371.inst.spots.size() and String(U371.inst.spots[i].kind) == "rail"

## logger: this crowd person is doing something with someone else right now
func social(p: Dictionary) -> bool:
	if p.has("l495"):
		var g: Dictionary = p.l495
		return g.phase != "walk" or not is_same(g.go, p)
	if p.has("l495s"): return true
	if p.has("l495c") and String(p.l495c.st) in ["hand", "handed"]: return true
	for gr in greets:
		if is_same(gr.a, p) or is_same(gr.b, p): return true
	return false

## logger: carrying cargo about (a job)
func working(p: Dictionary) -> bool:
	return p.has("l495c")

## a nod (life495_post.gd)
func nod(p: Dictionary) -> void:
	extra.append({p = p, nod = 1.0})

## logger: this ambient node is a vendor serving someone
func serving(n: Node) -> bool:
	for s in serves:
		if is_same(s.v.n, n): return true
	return false

# ------------------------------------------------------------------ crowd hooks
## crowd._go (after use371's pick): maybe walk over to someone for a chat. The walk cell, or (-1, -1) to go on as before.
static func go(c: Node, p: Dictionary) -> Vector2i:
	if inst == null: return Vector2i(-1, -1)
	if not inst.cost: return inst._go(c, p)
	var t0 := Time.get_ticks_usec()
	var r: Vector2i = inst._go(c, p)
	inst._sec[3] += Time.get_ticks_usec() - t0
	return r

func _go(c: Node, p: Dictionary) -> Vector2i:
	_leave(p)
	if crowd == null: crowd = c
	if cargo != null and cargo.crowd != null:
		var cc: Vector2i = cargo.go(p)
		if cc.x >= 0: return cc
	if not ok_person(p) or t < float(p.get("l495_cd", 0.0)): return Vector2i(-1, -1)
	var vp := _vesk()
	if Vector2(p.pos.x - vp.x, p.pos.z - vp.z).length() > ACT: return Vector2i(-1, -1)
	if rng.randf() > _meet_p: return Vector2i(-1, -1)
	if _bot_near(p.pos): return Vector2i(-1, -1)
	var spot := Vector3.INF
	var g := {}
	# a pair already chatting, for a third
	if rng.randf() < JOIN_P:
		for og in groups:
			if og.phase != "chat" or og.mem.size() != 2 or og.go != null or float(og.t) < 6.0: continue
			var a: Dictionary = og.mem[0]; var b: Dictionary = og.mem[1]
			if a.layer != p.layer: continue
			var mid: Vector3 = (a.pos + b.pos) * 0.5
			var dm := Vector2(mid.x - p.pos.x, mid.z - p.pos.z).length()
			if dm < MEET_R.x or dm > MEET_R.y: continue
			var ab: Vector3 = b.pos - a.pos; ab.y = 0
			var side := Vector3(-ab.z, 0, ab.x).normalized()
			if side.dot(p.pos - mid) < 0.0: side = -side
			var s := _spot_ok(p, mid + side * GAP * 0.9, [a, b])
			if s == Vector3.INF: continue
			spot = s; g = og; break
	if g.is_empty():
		var best: Array = []
		for q in c.people:
			if is_same(q, p) or q.layer != p.layer or q.state != "react": continue
			if not ok_person(q) and not _at_rail(q): continue
			if t < float(q.get("l495_cd", 0.0)) or float(q.t) < 0.6 or q.anim == "cower": continue
			var d := Vector2(q.pos.x - p.pos.x, q.pos.z - p.pos.z).length()
			if d < MEET_R.x or d > MEET_R.y: continue
			if not (p.home as Rect2).grow(3.0).has_point(Vector2(q.pos.x, q.pos.z)): continue
			if Vector2(q.pos.x - vp.x, q.pos.z - vp.z).length() > ACT: continue
			if not stand_ok(q): continue
			best.append([d + rng.randf() * 4.0, q])
		best.sort_custom(func(x, y): return x[0] < y[0])
		for e in best.slice(0, 3):
			var q: Dictionary = e[1]
			var dir: Vector3 = p.pos - q.pos; dir.y = 0; dir = dir.normalized()
			for ang in [0.0, 0.5, -0.5, 1.0, -1.0]:
				var s := _spot_ok(p, q.pos + dir.rotated(Vector3.UP, ang) * GAP, [q])
				if s != Vector3.INF: spot = s; break
			if spot != Vector3.INF:
				g = {mem = [q], go = null, spot = Vector3.ZERO, phase = "walk", t = 0.0, spk = 0, turn = 0.0, wait_t = 0.0, waved = false, laugh = 0.0}
				if q.has("u371"): U371._release(q)              # off the rail spot: they turn round to talk
				q.l495 = g
				L796.hold(q)                                  # l796: ... and waits calmly
				q.t = maxf(float(q.t), WAIT_MAX + 4.0)        # stays put while they come over
				groups.append(g)
				break
	if g.is_empty(): return Vector2i(-1, -1)
	g.go = p; g.spot = spot; g.wait_t = 0.0; g.waved = false
	if g.phase == "chat": stats.joins += 1
	else: stats.meets += 1
	p.l495 = g
	var ly: Dictionary = c.layers[p.layer]
	if debug: print("[life495] meet: %s at %s goes to %s by %s (%d there, rail %s)" % [str(p.node.get_instance_id()), str(p.pos.snapped(Vector3.ONE * 0.1)), str(spot.snapped(Vector3.ONE * 0.1)), str(g.mem[0].pos.snapped(Vector3.ONE * 0.1)), g.mem.size(), str(g.mem[0].has("u371"))])
	return c._cell(ly, spot)

## a place to stand at `at`: walkable, on the same floor, clear of colliders, nobody else there, off Vesk. INF if not.
func _spot_ok(p: Dictionary, at: Vector3, with: Array) -> Vector3:
	var ly: Dictionary = crowd.layers[p.layer]
	var cell: Vector2i = crowd._cell(ly, at)
	if crowd._walk_at(ly, cell) == 0 or L828.no_stop(ly, cell) or not L916.ok(ly, L916.of(crowd, p), cell): return Vector3.INF
	if not open_body(ly, at) or not clear_of_props(at): return Vector3.INF
	at.y = crowd._floor_y(ly, at)
	var w0: Dictionary = with[0]
	if absf(at.y - float(w0.pos.y)) > 0.3: return Vector3.INF
	# the stretch from them to it is floor too (no gap or rail between partners)
	var mid: Vector3 = (at + w0.pos) * 0.5
	if crowd._walk_at(ly, crowd._cell(ly, mid)) == 0: return Vector3.INF
	var vp := _vesk()
	if Vector2(at.x - vp.x, at.z - vp.z).length() < 1.5: return Vector3.INF
	for o in crowd.people:
		if is_same(o, p) or is_same(o, with[0]) or (with.size() > 1 and is_same(o, with[1])) or o.state == "gone": continue
		if absf(float(o.pos.y) - at.y) < 1.5 and Vector2(o.pos.x - at.x, o.pos.z - at.z).length() < 0.85: return Vector3.INF
	if not body_clear(at): return Vector3.INF
	return at

## the floor all round a body standing at `at` is walk grid (a 0.35 m square): the grid has clip231's visible-mesh
## blocking, so this keeps a body off props with no collider (dressing, stall fronts, planters)
func open_body(ly: Dictionary, at: Vector3) -> bool:
	for o in [Vector3(0.35, 0, 0.35), Vector3(-0.35, 0, 0.35), Vector3(0.35, 0, -0.35), Vector3(-0.35, 0, -0.35)]:
		if crowd._walk_at(ly, crowd._cell(ly, at + o)) == 0 or L828.no_stop(ly, crowd._cell(ly, at + o)): return false
	return true

## no reactive prop (react44 / react71 / react73: pots, cans, buckets, tufts; decoration with no collision, which moves
## when knocked) within 0.65 m of where a body would stand
var _rp := PackedVector3Array()
var _rp_t := -10.0
func clear_of_props(at: Vector3) -> bool:
	if t - _rp_t > 2.0:
		_rp_t = t
		_rp.clear()
		var vp := _vesk()
		for nm in ["React44", "React71", "React73"]:
			var r: Node = Game.level.get_node_or_null(nm) if Game.level else null
			if r == null or not ("items" in r): continue
			for it in r.items:
				if not (it is Dictionary) or String(it.get("kind", "")) in ["puddle", "vend"]: continue
				var n = it.get("node")
				if not (n is Node3D) or not is_instance_valid(n): continue
				var q: Vector3 = (n as Node3D).global_position
				if Vector2(q.x - vp.x, q.z - vp.z).length() < ACT + 20.0: _rp.append(q)
	for q in _rp:
		if absf(q.y - at.y) < 1.2 and Vector2(q.x - at.x, q.z - at.z).length() < 0.65: return false
	return true

## where a partner already stands is fit to be stood at for a while (else they are not asked)
func stand_ok(q: Dictionary) -> bool:
	if not clear_of_props(q.pos): return false
	if q.has("u371"): return true                # (a rail spot: use371 checked it)
	return open_body(crowd.layers[q.layer], q.pos) and body_clear(q.pos)

## a body standing at `at` touches no collider (knee and chest height, a little room round it)
func body_clear(at: Vector3) -> bool:
	var space := get_viewport().get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _ball; q.collision_mask = 0xFFFFFFFF      # (every layer: clip231 counts invisible blockers on other layers too)
	for h in [0.45, 1.05]:
		q.transform = Transform3D(Basis(), at + Vector3(0, h, 0))
		for r in space.intersect_shape(q, 4):
			var col: Object = r.collider
			if col == null or col is Area3D or col is CharacterBody3D: continue
			return false
	return true

## crowd._follow at the end of a path: the last stretch onto the spot, then join the chat. True when handled.
static func arrive(c: Node, p: Dictionary) -> bool:
	if inst == null: return false
	if inst.cargo != null and p.has("l495c") and inst.cargo.arrive(p): return true
	if not p.has("l495"): return false
	return inst._arrive(c, p)

func _arrive(c: Node, p: Dictionary) -> bool:
	var g: Dictionary = p.l495
	if not is_same(g.go, p): return false
	var to: Vector3 = (g.spot as Vector3) - p.pos; to.y = 0
	if to.length() > 0.1 and not p.get("l495_last", false):
		p.path = PackedVector3Array([last_stretch(p, g.spot)]); p.pi = 0; p.l495_last = true
		return true
	p.erase("l495_last")
	# still all there?
	if g.mem.is_empty() or not _all_ok(g):
		_leave(p); return false
	g.go = null
	g.mem.append(p)
	for m in g.mem:
		m.t = 999.0; m.react = "idle"
	c._react(p, "wave" if not g.waved or g.mem.size() > 2 else "idle", 999.0)
	p.l495_wave = 1.1
	if g.phase != "chat":
		g.phase = "chat"; g.t = rng.randf_range(CHAT_DUR.x, CHAT_DUR.y); g.spk = g.mem.size() - 1; g.turn = rng.randf_range(1.5, 3.0)
		stats.chats += 1
	else:
		g.t = maxf(float(g.t), rng.randf_range(6.0, 10.0))
	for m in g.mem:
		var r = m.get("r107")
		if r is Dictionary: r.chat = true
	return true

## the point to walk at for the last stretch: crowd._follow counts a path point reached within 0.45 m, so the point is
## put that far past the spot along the way in, and they stop on the spot itself (not up to half a metre short of it)
func last_stretch(p: Dictionary, spot: Vector3) -> Vector3:
	var d: Vector3 = spot - p.pos; d.y = 0
	if d.length() < 0.05: return spot
	return spot + d.normalized() * minf(0.4, d.length())

func _all_ok(g: Dictionary) -> bool:
	for m in g.mem:
		if not _member_ok(g, m): return false
	return true

## a member still with the group (not taken by a scare, a cheer, a push, a danger, the panic)
func _member_ok(g: Dictionary, m: Dictionary) -> bool:
	if not is_same(m.get("l495"), g) or m.state != "react" or m.flee_from != Vector3.ZERO or not _calm_p(m): return false
	if float(m.t) < 100.0 and g.phase == "chat": return false        # someone else gave them a reaction of their own
	if m.anim == "cower": return false
	return true

## out of whatever group they were in (crowd._go, or the group ending)
func _leave(p: Dictionary) -> void:
	p.erase("l495_last"); p.erase("l495_wave"); p.erase("l495s"); p.erase("l495_to"); p.erase("l495_ok")
	if not p.has("l495"): return
	var g: Dictionary = p.l495
	p.erase("l495")
	var r = p.get("r107")
	if r is Dictionary: r.chat = false
	if is_same(g.go, p): g.go = null
	for i in range(g.mem.size() - 1, -1, -1):
		if is_same(g.mem[i], p): g.mem.remove_at(i)

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	if not ON: return
	dt = F887.cap(dt)
	var t0 := Time.get_ticks_usec() if cost else 0
	t += dt
	if crowd == null or not is_instance_valid(crowd):
		crowd = U371.find_crowd(get_tree())
		if crowd == null: return
	if cargo != null and cargo.crowd == null: cargo.crowd = crowd
	if not crowd.ready_ or crowd.paused: return
	L796.step(crowd, dt)
	var vp := _vesk()
	var t1 := Time.get_ticks_usec() if cost else 0
	for i in range(groups.size() - 1, -1, -1):
		if _group(groups[i], dt, vp): groups.remove_at(i)
	var t2 := Time.get_ticks_usec() if cost else 0
	for i in range(greets.size() - 1, -1, -1):
		if _greet_step(greets[i], dt): greets.remove_at(i)
	for i in range(serves.size() - 1, -1, -1):
		if _serve_step(serves[i], dt): serves.remove_at(i)
	var t3 := Time.get_ticks_usec() if cost else 0
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 0.33
		_scan(vp)
	if cost: _sec[0] += t2 - t1; _sec[1] += t3 - t2; _sec[2] += Time.get_ticks_usec() - t3
	if cost:
		_us += Time.get_ticks_usec() - t0; _fr += 1; _ct += dt
		if _ct >= 10.0:
			print("[life495] cost %.1f us a frame (%d frames; groups %.1f, greets+serves %.1f, scan %.1f, go %.1f us/frame; in groups: danger %.1f, members %.1f) now groups %d greets %d serves %d %s" % [float(_us) / maxi(_fr, 1), _fr, _sec[0] / maxf(_fr, 1), _sec[1] / maxf(_fr, 1), _sec[2] / maxf(_fr, 1), _sec[3] / maxf(_fr, 1), _sec[4] / maxf(_fr, 1), _sec[5] / maxf(_fr, 1), groups.size(), greets.size(), serves.size(), str(stats)])
			_us = 0; _fr = 0; _ct = 0.0; _sec = [0, 0, 0, 0, 0, 0]

## one group's frame. True when it is over (removed).
func _group(g: Dictionary, dt: float, vp: Vector3) -> bool:
	# every frame only the facing eases (toward the aim worked out below); the rest runs at TICK
	# (once turned, nobody else moves a standing person's facing unless Vesk is near: crowd._step turns them to him within 9 m)
	var vn: bool = g.get("vnear", true)
	for m in g.mem:
		if m.has("l495_to") and (vn or not m.get("l495_ok", false)): _turn_y(m, float(m.l495_to), dt, 3.0 if g.phase == "chat" else 4.0)
	g.acc = float(g.get("acc", 0.0)) + dt
	if g.acc < TICK: return false
	dt = g.acc; g.acc = 0.0
	# members taken by something else leave
	for m in g.mem.duplicate():
		if not _member_ok(g, m):
			stats.broken += 1
			_leave(m)
			if m.state == "react" and float(m.t) > 100.0: m.t = rng.randf_range(0.2, 0.8)
	var w = g.go
	if w != null:
		var wd: Dictionary = w
		if not is_same(wd.get("l495"), g) or wd.state != "walk" or wd.flee_from != Vector3.ZERO or not _calm_p(wd):
			_leave(wd); w = null
	if g.mem.is_empty() or (g.mem.size() == 1 and w == null and g.phase == "chat"):
		_end(g); return true
	var g0: Vector3 = g.mem[0].pos
	g.vnear = Vector2(g0.x - vp.x, g0.z - vp.z).length() < 17.0      # (life134 turns people to watch a rail ride within 16 m)
	var tb := Time.get_ticks_usec() if cost else 0
	var danger := _bot_near(g.mem[0].pos)
	if cost: _sec[4] += Time.get_ticks_usec() - tb
	if g.phase == "walk":
		g.wait_t += dt
		if w == null or g.wait_t > WAIT_MAX or danger:
			stats.gaveup += 1
			if w != null: _leave(w); crowd._react(w, "look", rng.randf_range(0.5, 1.2))
			_end(g); return true
		# the one waited for turns to them and waves as they come up
		var a: Dictionary = g.mem[0]
		var dv: Vector3 = w.pos - a.pos; dv.y = 0
		if dv.length() < 7.0: _aim(a, atan2(dv.x, dv.z))
		if dv.length() < 3.4 and not g.waved:
			g.waved = true; crowd._play(a, "wave"); a.l495_wave = 1.3
		_waves(g, dt)
		return false
	# chat (a third may be walking up)
	if danger:
		_end(g); return true
	if w != null:
		g.wait_t += dt
		if g.wait_t > WAIT_MAX: _leave(w); crowd._react(w, "look", 1.0); stats.gaveup += 1
	g.t -= dt
	g.age = float(g.get("age", 0.0)) + dt
	var mem: Array = g.mem
	var n := mem.size()
	var cen := Vector3.ZERO
	for m in mem: cen += m.pos
	cen /= float(n)
	# pulled apart (a sidestep out of Vesk's way, a shove): they break off with a wave rather than talk across a gap
	for i in n:
		for j in range(i + 1, n):
			if Vector2(mem[i].pos.x - mem[j].pos.x, mem[i].pos.z - mem[j].pos.z).length() > 1.8:
				stats.apart += 1
				_end(g, true); return true
	# ---- turns
	g.turn -= dt
	var swap: bool = g.turn <= 0.0
	if swap:
		g.spk = (g.spk + 1 + (rng.randi() % (n - 1) if n > 2 else 0)) % n
		g.turn = rng.randf_range(2.5, 6.0)
		if rng.randf() < 0.12 and g.t > 2.0:
			g.laugh = 0.9; stats.laughs += 1
	if g.laugh > 0.0:
		g.laugh -= dt
	var tm := Time.get_ticks_usec() if cost else 0
	for i in n:
		var m: Dictionary = mem[i]
		var spk: bool = i == g.spk % n
		var other: Dictionary = mem[g.spk % n] if not spk else mem[(i + 1) % n]
		# face the one talking (a pair: each other; three: toward the middle, a little toward the speaker)
		var to: Vector3 = (other.pos - m.pos) if n == 2 else ((cen - m.pos).normalized() * 0.6 + (other.pos - m.pos).normalized() * 0.4)
		if to.x * to.x + to.z * to.z > 0.0004: _aim(m, atan2(to.x, to.z))
		m.t = 999.0
		# clips: stand and talk; a listener's little laugh now and then
		if not m.has("l495_wave"):
			var want := "idle"
			if g.laugh > 0.0 and not spk and i == (g.spk + 1) % n: want = "hop"
			if m.anim != want and not (m.anim == "hop" and g.laugh > 0.0): crowd._play(m, want, 0.3)
		# heads, hands and nods through life107 (as talk399 does for the fixed pairs)
		var r = m.get("r107")
		if r is Dictionary:
			r.chat = true
			if not spk: r.gest_t = maxf(float(r.gest_t), 0.6)
			if swap:
				if spk:
					if float(r.gest_t) > 1.2: r.gest_t = rng.randf_range(0.2, 1.0)
					r.nod_t = maxf(float(r.nod_t), 3.0)
				else:
					r.nod_t = rng.randf_range(0.6, 1.8)
			var near_v := Vector2(m.pos.x - vp.x, m.pos.z - vp.z).length() < 4.0
			if not near_v:
				var on: Node3D = other.node
				r.gv = true; r.gn = true; r.gw = other.pos + Vector3(0, 1.3 * on.scale.y, 0)
				r.gt = maxf(float(r.gt), 0.5)           # (life107 keeps it until the next tick)
	if cost: _sec[5] += Time.get_ticks_usec() - tm
	_waves(g, dt)
	if g.t <= 0.0:
		_end(g, true); return true
	return false

## the short greeting / goodbye waves: back to standing when done
func _waves(g: Dictionary, dt: float) -> void:
	for m in g.mem:
		if not m.has("l495_wave"): continue
		m.l495_wave = float(m.l495_wave) - dt
		if float(m.l495_wave) <= 0.0:
			m.erase("l495_wave")
			if m.anim == "wave": crowd._play(m, "idle", 0.35)

## ease a person's facing toward dir (crowd's p.yaw, which life107 then shows eased)
## a new facing aim (the per-frame easing starts again if it moved)
## (against the facing itself, not the last aim: a slow drift of the pair, or someone else turning them, eases back too)
func _aim(m: Dictionary, y: float) -> void:
	if absf(angle_difference(float(m.get("l495_to", 1e3)), y)) > 0.01 or absf(angle_difference(float(m.yaw), y)) > 0.05: m.l495_ok = false
	m.l495_to = y
	var ir = m.get("i223")          # idle223 eases a standing person to a look of its own (after us, priority 90): not while we aim
	if ir is Dictionary: ir.on = false

## ease a person's facing to a yaw (see _turn)
func _turn_y(p: Dictionary, want: float, dt: float, rate: float) -> void:
	var y0: float = float(p.get("l495_y", p.yaw)) if p.get("l495_yf", -1) == Engine.get_process_frames() - 1 else float(p.yaw)
	if absf(angle_difference(y0, want)) < 0.01:
		p.yaw = want; p.l495_ok = true
	else:
		p.yaw = lerp_angle(y0, want, 1.0 - exp(-rate * dt))
	p.l495_y = p.yaw; p.l495_yf = Engine.get_process_frames()
	# (the node takes p.yaw at the crowd's next step: writing it here too was a second transform update a frame)

## (from its own last value: the crowd's react turn toward a Vesk within 9 m would otherwise pull against it every frame)
func _turn(p: Dictionary, dir: Vector3, dt: float, rate: float) -> void:
	if dir.length_squared() < 0.0004: return
	var want := atan2(dir.x, dir.z)
	var y0: float = float(p.get("l495_y", p.yaw)) if p.get("l495_yf", -1) == Engine.get_process_frames() - 1 else float(p.yaw)
	p.yaw = lerp_angle(y0, want, 1.0 - exp(-rate * dt))
	p.l495_y = p.yaw; p.l495_yf = Engine.get_process_frames()

## the chat is over: a goodbye wave from one of them, then each goes their own way (staggered)
func _end(g: Dictionary, bye := false) -> void:
	if g.go != null: _leave(g.go)
	var mem: Array = g.mem.duplicate()
	var waver := rng.randi() % maxi(mem.size(), 1)
	for i in mem.size():
		var m: Dictionary = mem[i]
		_leave(m)
		m.l495_cd = t + rng.randf_range(COOL.x, COOL.y)
		if m.state == "react":
			if bye and i == waver:
				crowd._react(m, "wave", rng.randf_range(1.0, 1.4))
			else:
				crowd._react(m, "idle" if bye else "look", rng.randf_range(0.3, 1.6) + (1.0 if bye else 0.0))
	if bye: stats.ends += 1
	g.mem.clear(); g.go = null

# ------------------------------------------------------------------ greetings in passing, and serving at the counters
var _near: Array = []           # calm people round Vesk (rebuilt every NEAR_EVERY scans)
var _near_k := 0
const NEAR_EVERY := 3
func _scan(vp: Vector3) -> void:
	_near_k -= 1
	if _near_k <= 0:
		_near_k = NEAR_EVERY
		_near.clear()
		var r2 := (ACT * 0.75 + 4.0) * (ACT * 0.75 + 4.0)
		for p in crowd.people:
			var pp: Vector3 = p.pos
			if (pp.x - vp.x) * (pp.x - vp.x) + (pp.z - vp.z) * (pp.z - vp.z) > r2: continue
			if p.role == "evac" or p.state == "gone" or not _calm_p(p): continue
			_near.append(p)
		_serve_scan(vp)
	var near: Array = []
	var pos := PackedVector3Array()
	for p in _near:
		if p.state == "gone" or not p.active or p.flee_from != Vector3.ZERO: continue
		near.append(p); pos.append(p.pos)
	var nn := near.size()
	if greets.size() < 4:
		var lo := GREET_R.x * GREET_R.x; var hi := GREET_R.y * GREET_R.y
		for i in nn:
			var a: Dictionary = near[i]
			if a.state != "walk" or t < float(a.get("l495_gc", 0.0)) or a.has("l495") or a.has("u371"): continue
			var ap: Vector3 = pos[i]
			var fx := sin(float(a.yaw)); var fz := cos(float(a.yaw))
			for j in nn:
				if j == i: continue
				var bp: Vector3 = pos[j]
				var dx := bp.x - ap.x; var dz := bp.z - ap.z
				var d2 := dx * dx + dz * dz
				if d2 < lo or d2 > hi or absf(bp.y - ap.y) > 1.0: continue
				if fx * dx + fz * dz < 0.35 * sqrt(d2): continue
				var b: Dictionary = near[j]
				if b.layer != a.layer or b.has("l495") or b.has("sl") or t < float(b.get("l495_gc", 0.0)): continue
				if b.state != "walk" and b.state != "react": continue
				a.l495_gc = t + rng.randf_range(GREET_COOL.x, GREET_COOL.y)
				b.l495_gc = t + rng.randf_range(GREET_COOL.x, GREET_COOL.y)
				if rng.randf() > GREET_P: break
				if _bot_near(ap): break
				_greet(a, b)
				break
			if greets.size() >= 4: break

func _greet(a: Dictionary, b: Dictionary) -> void:
	var gr := {a = a, b = b, t = rng.randf_range(1.2, 1.7), nod_a = 0.0, nod_b = 0.0, wave_b = false, prev_b = ""}
	stats.greets += 1
	var standing: bool = b.state == "react" and not b.get("u371_on", false) and not b.has("u371") and b.anim != "cower"
	if standing and rng.randf() < GREET_MEET_P and ok_person(b) and stand_ok(b) and t >= float(b.get("l495_cd", 0.0)) and t >= float(a.get("l495_cd", 0.0)) and float(b.t) > 0.6:
		# the walker goes over for a chat (a MEET with this one)
		var dir: Vector3 = a.pos - b.pos; dir.y = 0; dir = dir.normalized()
		var spot := _spot_ok(a, b.pos + dir * GAP, [b])
		if spot != Vector3.INF:
			var g := {mem = [b], go = a, spot = spot, phase = "walk", t = 0.0, spk = 0, turn = 0.0, wait_t = 0.0, waved = true, laugh = 0.0}
			L796.hold(b)
			b.l495 = g; a.l495 = g; b.t = maxf(float(b.t), WAIT_MAX + 4.0)
			groups.append(g)
			var ly: Dictionary = crowd.layers[a.layer]
			a.dest = crowd._cell(ly, spot); a.want_path = true
			stats.greet_meets += 1; stats.meets += 1
	if standing:
		gr.wave_b = true; gr.prev_b = String(b.anim)
		crowd._play(b, "wave")
	else:
		gr.nod_b = 1.0
	gr.nod_a = 1.0
	for e in [[a, b], [b, a]]:
		var r = e[0].get("r107")
		if r is Dictionary:
			var on: Node3D = e[1].node
			r.gv = true; r.gn = true; r.gw = (e[1].pos as Vector3) + Vector3(0, 1.3 * on.scale.y, 0); r.gt = gr.t
	greets.append(gr)

## true when over
func _greet_step(gr: Dictionary, dt: float) -> bool:
	gr.t -= dt
	var a: Dictionary = gr.a; var b: Dictionary = gr.b
	for e in [[a, b], [b, a]]:
		var r = e[0].get("r107")
		if r is Dictionary and float(r.gt) > 0.0 and r.gv:
			r.gw = (e[1].pos as Vector3) + Vector3(0, 1.3 * (e[1].node as Node3D).scale.y, 0)
	if gr.wave_b and b.state == "react" and not b.has("l495"): _turn(b, a.pos - b.pos, dt, 3.0)
	if gr.t <= 0.0:
		if gr.wave_b and b.anim == "wave" and b.state == "react" and not b.has("l495"): crowd._play(b, gr.prev_b if gr.prev_b != "" and gr.prev_b != "wave" else "idle", 0.35)
		return true
	return false

## a nod of a walker in a greeting (life495_post.gd, after life107 wrote the pose layer)
func nods() -> Array: return greets

var _stalls: Array = []          # use371's stall spot indices
var _stalls_of: Node = null
func _serve_scan(vp: Vector3) -> void:
	var v227: Node = Game.level.get_node_or_null("Vend227") if Game.level else null
	var u: Node = U371.inst
	if v227 == null or u == null or not u.ready_: return
	if not is_same(_stalls_of, u):
		_stalls_of = u; _stalls = []
		for i in u.spots.size(): if u.spots[i].kind == "stall": _stalls.append(i)
	for v in v227.vendors:
		if not is_instance_valid(v.n) or not v.work or v.get("l495") != null: continue
		if t < float(v.get("l495_cd", 0.0)) or v.st == "wave" or v.st == "call": continue
		var at: Vector3 = (v.n as Node3D).global_position
		if at.distance_to(vp) > ACT: continue
		for i in _stalls:
			var s: Dictionary = u.spots[i]
			if s.who == null: continue
			var p: Dictionary = s.who
			if not p.get("u371_on", false) or p.state != "react" or p.has("l495s") or p.has("sl") or p.get("l495_sv", -1.0) > t: continue
			if (p.pos as Vector3).distance_to(at) > SERVE_R or absf(p.pos.y - at.y) > 0.8: continue
			if _bot_near(at): break
			v.l495 = true; v.l495_cd = t + rng.randf_range(SERVE_COOL.x, SERVE_COOL.y)
			p.l495s = true; p.l495_sv = t + 40.0
			serves.append({v = v, p = p, t = 0.0, v227 = v227, done = false})
			stats.serves += 1
			if debug: print("[life495] serve at %s" % str(at.snapped(Vector3.ONE * 0.1)))
			break

## vend227._step hook: a vendor serving someone runs this instead of its own loop. True when handled.
static func vend(v227: Node, v: Dictionary, dt: float) -> bool:
	if inst == null or v.get("l495") == null: return false
	for s in inst.serves:
		if is_same(s.v, v): return inst._vend(v227, s, dt)
	v.erase("l495")
	return false

const SERVE_T := [1.0, 2.6, 3.4, 4.6]     # turn to them | hand over (carry) | a nod | a wave as they go

func _vend(v227: Node, s: Dictionary, dt: float) -> bool:
	var v: Dictionary = s.v; var p: Dictionary = s.p
	var at: Vector3 = (v.n as Node3D).global_position
	var to: Vector3 = p.pos - at
	var ft := float(s.t)
	v.face = clampf(angle_difference(float(v.yaw_w), atan2(to.x, to.z)), -1.3, 1.3) * minf(ft / 0.6, 1.0)
	v.x_to = clampf((to).dot(Vector3(cos(float(v.yaw0)), 0, -sin(float(v.yaw0)))), -0.4, 0.4)
	if ft < SERVE_T[0]: v.clip = "look"
	elif ft < SERVE_T[1]: v.clip = "carry"
	elif ft < SERVE_T[2]: v.clip = "idle"
	else: v.clip = "wave"
	v227._offset(v, dt)
	v227._apply(v, dt)
	return true

func _serve_step(s: Dictionary, dt: float) -> bool:
	s.t = float(s.t) + dt
	var p: Dictionary = s.p; var v: Dictionary = s.v
	var ok: bool = is_instance_valid(v.n) and v.work and p.state == "react" and p.get("u371_on", false) and p.flee_from == Vector3.ZERO
	var ft := float(s.t)
	if ok:
		p.u371_t = maxf(float(p.get("u371_t", 0.0)), 0.6)      # use371's own browse clips wait
		# the customer: looks at the vendor, reaches over as it is handed over, nods, then heads off a moment later
		var r = p.get("r107")
		if r is Dictionary:
			r.gv = true; r.gn = true; r.gw = (v.n as Node3D).global_position + Vector3(0, 1.3, 0); r.gt = maxf(float(r.gt), 0.3)
		if ft >= SERVE_T[0] + 0.15 and ft < SERVE_T[1]:
			if p.anim != "carry": crowd._play(p, "carry", 0.25)
		elif ft >= SERVE_T[1] and p.anim == "carry": crowd._play(p, "idle", 0.3)
		if ft >= SERVE_T[1] and not s.done:
			s.done = true; s.nod = 1.0
			p.t = minf(float(p.t), (SERVE_T[3] - SERVE_T[1]) + rng.randf_range(0.2, 1.0))
	if not ok or ft >= SERVE_T[3]:
		v.erase("l495")
		p.erase("l495s")
		if ok and p.anim == "carry": crowd._play(p, "idle", 0.3)
		return true
	return false
