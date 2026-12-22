extends Node
## w655 (2026-12-22): the Cargo Docks after the panic (free roam, once the Crane Bot is down). Existing people, machines,
## clips and motion only: nothing new is drawn, no new sounds. life495 already has workers hauling crates, life43 the
## hoist, ferry, sweeper and vendor, mach230 the slewing crane. What still ran as it did in the panic:
##   home     the evacuation shuttle went on landing at Pier A with its bridge out and nobody to board it (roam245 sends the
##            evacuees home), and left empty again. Now it brings people home: up to PASSENGERS of the crowd's own people come
##            down its bridge and steps, the way the queue went up, the ex-evacuees with their luggage, and walk off to their
##            own area. They are people nobody can see just then (gone aboard earlier, or far off and out of the picture).
##   greet    dock people standing near the steps turn to the shuttle and wave it in, and one or two cheer the first one off.
##   loads    the forklifts, the dock bots and the overhead trolley went round and round without ever stopping. They now slow
##            down, stand a few seconds at each end of their round to load, and set off again.
##   give way a forklift or a dock bot stops for Vesk or a person right in front of it instead of shoving on (never for more
##            than WAIT_MAX seconds at a time, so nothing jams). The crowd's walkers step round them instead of through.
## Before the Crane Bot falls nothing here does anything. PC only. `--no-w655` = off; one part off: `--no-w655-home|loads`.
## Test: w655_test.gd.
const Device := preload("res://scripts/device.gd")
const R245 := preload("res://scripts/level/roam245/roam245.gd")
const C498 := preload("res://scripts/level/crowd498/crowd498.gd")
const U371 := preload("res://scripts/level/use371/use371.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-w655") and Device.tier() == "pc"

const PASSENGERS := 4
const NEAR := 75.0           # m from the shuttle: farther off nobody sees who gets off
const HIDDEN := 20.0         # m from Vesk (and out of the picture) before someone may be taken from where they stand
const WAIT_MAX := 6.0
const EASE := 1.6            # m over which a machine slows down for its stop

static func part(n: String) -> bool: return not OS.get_cmdline_user_args().has("--no-w655-" + n)

var L: Node3D
var stats := { visits = 0, off = 0, greet = 0, stops = 0, gave_way = 0, home = 0 }
var on := false
var evac: Node3D
var crowd: Node3D
var _was := ""
var _send := 0
var _send_t := 0.0
var _riders: Array = []      # people on their way down
var _cases: Array = []       # people walking home with their luggage
var _faces: Array = []       # [person, until]: turned to the shuttle
var machines: Array = []
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _look := 1.0

func _ready() -> void:
	process_priority = 60             # after the crowd has moved its people this frame
	process_physics_priority = -20    # before docks/anim.gd moves the machines
	_rng.seed = 655
	set_physics_process(false)

func _process(dt: float) -> void:
	_t += dt
	if not on:
		_look -= dt
		if _look > 0.0: return
		_look = 1.0
		if R245.level_done(): _start()
		return
	if evac == null or not is_instance_valid(evac) or crowd == null or not is_instance_valid(crowd) or not crowd.ready_ or crowd.paused: return
	dt = minf(dt, 0.1)
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	_shuttle(pl.global_position, dt)
	_ride()
	_carry(pl.global_position)
	_turn(dt)
	_aside(pl.global_position, dt)

func _start() -> void:
	on = true
	if part("home"): evac = L.get_node_or_null("Panic/Evac"); crowd = L.get_node_or_null("Panic/Crowd")
	if not part("loads"): return
	var A := L.find_child("DocksAnim", true, false)
	if A == null: return
	for r in A.loopers:
		var pts: PackedVector3Array = r.pts
		var solid := (r.node as Node).get_children().any(func(c): return c is AnimatableBody3D)
		if solid or pts.size() == 2: machines.append({ r = r, A = A, speed = float(r.speed), k = 1.0, solid = solid, wide = 1.15 if r.node.find_child("D_forklift", false, false) != null else 0.85, len = -1.0, stops = [], hold = 0.0, last = -1, wait = 0.0, go = 0.0, look = _rng.randf() * 0.2, clear = true })
	set_physics_process(not machines.is_empty())

# ---------------------------------------------------------------- the shuttle
func _shuttle(pp: Vector3, dt: float) -> void:
	var st: String = evac.state
	var near := pp.distance_to(evac.DOCK) < NEAR
	if st != _was:
		_was = st
		if st == "board" and near: _send = PASSENGERS; _send_t = 0.6; stats.visits += 1
		elif st == "dock" and near: _greet(2, "wave")
		elif st != "board": _send = 0
	if _send <= 0: return
	_send_t -= dt
	if _send_t > 0.0 or evac.t < 9.0: return           # (the bridge comes in when evac.t runs out)
	_send_t = _rng.randf_range(1.5, 2.4)
	var p := _someone(pp)
	if p.is_empty(): _send = 0; return
	if _send == PASSENGERS: _greet(2, "hop")
	_send -= 1
	_step_off(p)

## who gets off: someone who went aboard and has not come back, else someone out of sight
func _someone(pp: Vector3) -> Dictionary:
	var layer := _pier_layer()
	var best := {}; var bs := -INF
	for p in crowd.people:
		if p.has("w655") or p.layer != layer or p.role == "evac" or p.get("keeper", false) or p.get("tipper", false): continue
		var s := -1.0
		if p.state == "gone": s = 100.0
		elif p.state in ["react", "walk"] and _free(p) and (p.pos as Vector3).distance_to(pp) > HIDDEN and (not p.node.visible or not p.active or C498.off(p.pos)):
			s = (30.0 if p.luggage != null else 0.0) + _rng.randf() * 20.0
		if s > bs: bs = s; best = p
	return best if bs >= 0.0 else {}

## not in the middle of something with someone or something
func _free(p: Dictionary) -> bool:
	for k in ["sl", "u371", "l495", "l495c", "l495s", "s490"]: if p.has(k): return false
	return p.flee_from == Vector3.ZERO

func _pier_layer() -> int:
	for z in crowd.zones: if z.name == "pier_a": return int(z.layer)
	return 0

func _step_off(p: Dictionary) -> void:
	U371._release(p)
	var h: Vector3 = evac.HATCH; var f: Vector3 = evac.FOOT
	p.pos = h + Vector3(0, 0, 2.0)
	p.path = PackedVector3Array([h, evac.TOP, Vector3(f.x, 0.5, f.z + 0.9), f, f + Vector3(_rng.randf_range(-1.2, 1.2), 0, -1.4)]); p.pi = 0
	p.state = "board"; p.want_path = false; p.skip = 0; p.yaw = PI
	p.node.position = p.pos; p.node.rotation.y = PI; p.node.reset_physics_interpolation(); p.node.visible = true
	if not p.active:
		p.active = true
		if p.ap: p.ap.active = true
	if p.luggage != null: p.luggage.visible = true; crowd._play(p, "carry", 0.0, 1.3)
	else: crowd._play(p, "run2", 0.0, 0.5)
	p.w655 = 1; p.w655p = p.pos; _riders.append(p)
	stats.off += 1

## down on the pier: off home (the crowd would send whoever ends this walk out of the world)
func _ride() -> void:
	var i := _riders.size() - 1
	while i >= 0:
		var p: Dictionary = _riders[i]
		if p.state != "board": p.erase("w655"); p.erase("w655p"); _riders.remove_at(i); i -= 1; continue
		# clip231 and life496 set people who stand off the walk grid onto it when a layer is made again; the bridge is off it
		if (p.pos as Vector3).distance_to(p.w655p) > 0.7 and (p.pos as Vector3).distance_to(Game.player.global_position) > 1.5: p.pos = p.w655p; p.node.position = p.pos
		p.w655p = p.pos
		if p.pi >= p.path.size():
			_riders.remove_at(i); p.erase("w655p")
			if p.luggage != null: p.w655 = 6; _cases.append(p); _homeward(p)
			else: p.erase("w655"); crowd._go(p, false)
			stats.home += 1
		i -= 1

func _homeward(p: Dictionary) -> void:
	var c: Vector2i = crowd._random_cell(crowd.layers[p.layer], p.home, 20)
	if c.x < 0: p.w655 = 0; return
	p.dest = c; p.want_path = true; p.state = "walk"; p.speed = _rng.randf_range(2.2, 2.7)
	p.luggage.visible = true
	crowd._play(p, "carry", 0.25, 1.3)

## luggage in hand until they are home or out of the picture (a scare, or a few walks in view, ends it as well)
func _carry(pp: Vector3) -> void:
	var i := _cases.size() - 1
	while i >= 0:
		var p: Dictionary = _cases[i]
		var seen: bool = p.node.visible and p.active and not C498.off(p.pos) and (p.pos as Vector3).distance_to(pp) < 45.0
		var there: bool = (p.home as Rect2).grow(1.0).has_point(Vector2(p.pos.x, p.pos.z))
		if p.flee_from != Vector3.ZERO or p.state in ["cower", "gone"] or int(p.w655) <= 0 or (not seen and (there or (p.pos as Vector3).distance_to(pp) > HIDDEN)):
			p.luggage.visible = false; p.erase("w655"); _cases.remove_at(i)
			if p.state == "walk": crowd._go(p, false)
		elif p.state != "walk": p.w655 = int(p.w655) - 1; _homeward(p)
		i -= 1

func _greet(n: int, what: String) -> void:
	var near: Array = crowd.people.filter(func(p): return p.active and p.state == "react" and not p.has("w655") and _free(p) and (p.pos as Vector3).distance_to(evac.FOOT) < 18.0)
	near.sort_custom(func(a, b): return (a.pos as Vector3).distance_squared_to(evac.FOOT) < (b.pos as Vector3).distance_squared_to(evac.FOOT))
	for p in near.slice(0, n):
		var s := _rng.randf_range(2.6, 4.0)
		crowd._react(p, what, s); _faces.append([p, _t + s]); stats.greet += 1

func _turn(dt: float) -> void:
	var i := _faces.size() - 1
	while i >= 0:
		var p: Dictionary = _faces[i][0]
		if _t > float(_faces[i][1]) or p.state != "react": _faces.remove_at(i); i -= 1; continue
		var to: Vector3 = (evac.TOP as Vector3) - p.pos
		p.yaw = lerp_angle(p.yaw, atan2(to.x, to.z), 1.0 - exp(-9.0 * dt)); p.node.rotation.y = p.yaw
		i -= 1

# ---------------------------------------------------------------- the machines
func _physics_process(dt: float) -> void:
	for m in machines:
		var r: Dictionary = m.r
		if m.len != r.len: _stops(m)              # (dock180 plans the forklifts' round again when a wreck lies in it)
		var want := 1.0
		if m.hold > 0.0:
			m.hold -= dt; want = 0.0
		else:
			for j in m.stops.size():
				var s: float = fposmod(float(m.stops[j]) - float(r.d), r.len)
				if j == m.last:
					if s > 1.0 and s < r.len - 1.0: m.last = -1
					continue
				if s < 0.06 or s > r.len - 0.06:
					m.hold = _rng.randf_range(3.0, 6.0); m.last = j; want = 0.0; stats.stops += 1
				elif s < EASE: want = minf(want, 0.12 + 0.88 * s / EASE)
		if m.solid and want > 0.0: want = _way(m, want, dt)
		m.k = move_toward(float(m.k), want, dt * (6.0 if want < m.k else 0.9))
		r.speed = m.speed * m.k

## where along its round it loads: the two ends of it
func _stops(m: Dictionary) -> void:
	var r: Dictionary = m.r
	m.len = r.len; m.last = -1; m.hold = 0.0
	var pts: PackedVector3Array = r.pts
	var at := 0.0; var lo := 0; var hi := 0; var ds: Array = []
	for i in pts.size():
		ds.append(at); at += pts[i].distance_to(pts[(i + 1) % pts.size()])
		if pts[i].x < pts[lo].x: lo = i
		if pts[i].x > pts[hi].x: hi = i
	m.stops = [ds[lo], ds[hi]]

## somebody right in front of it: stand (up to WAIT_MAX, then on for a while)
func _way(m: Dictionary, want: float, dt: float) -> float:
	m.go -= dt
	m.look -= dt
	if m.look <= 0.0:
		m.look = 0.12
		var n: Node3D = m.r.node
		var a: Vector3 = m.A._along(m.r.pts, m.r.d)
		var f: Vector3 = (m.A as Node3D).global_basis * (m.A._along(m.r.pts, fposmod(m.r.d + 0.8, m.r.len)) - a)
		f.y = 0.0
		var clear: bool = f.length() < 0.01 or not _in_way(n.global_position, f.normalized(), m)
		if not clear and m.clear: stats.gave_way += 1
		m.clear = clear
	if m.clear or m.go > 0.0: m.wait = 0.0; return want
	m.wait += dt
	if m.wait > WAIT_MAX: m.wait = 0.0; m.go = 3.0
	return 0.0

## people step round a machine rather than through it (they have no bodies and it is not on their map)
func _aside(pp: Vector3, dt: float) -> void:
	for m in machines:
		if not m.solid: continue
		var at: Vector3 = m.r.node.global_position
		if at.distance_squared_to(pp) > 2500.0: continue
		var r: float = m.wide
		for p in crowd.people:
			if not p.active or p.state in ["gone", "board", "queue"]: continue
			var d: Vector3 = (p.pos as Vector3) - at
			if absf(d.x) > r or absf(d.z) > r or absf(d.y) > 1.2: continue
			d.y = 0.0
			var l := d.length()
			if l > r or not _free(p): continue
			var out := d / l if l > 0.05 else Vector3.RIGHT
			var q: Vector3 = p.pos + out * minf(r - l, 3.0 * dt)
			if p.state == "walk": q += Vector3(-out.z, 0, out.x) * 1.2 * dt      # and on round it
			if crowd.C488.sep_ok(crowd, crowd.layers[p.layer], q, p.pos): p.pos = q; p.node.position = q
			elif p.state == "react": crowd._go(p, false)

func _in_way(at: Vector3, f: Vector3, _m: Dictionary) -> bool:
	if Game.player != null and _ahead(Game.player.global_position - at, f): return true
	if crowd != null and is_instance_valid(crowd) and crowd.ready_:
		for p in crowd.people: if p.active and p.state != "gone" and _ahead((p.pos as Vector3) - at, f): return true
	return false

func _ahead(d: Vector3, f: Vector3) -> bool:
	if absf(d.y) > 1.6 or absf(d.x) > 3.0 or absf(d.z) > 3.0: return false
	var s := d.dot(f)
	return s > 0.3 and s < 2.4 and absf(d.x * f.z - d.z * f.x) < 1.0
