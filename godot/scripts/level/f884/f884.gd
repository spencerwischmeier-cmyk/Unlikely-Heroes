extends RefCounted
## f884 (`--no-f884` = off, PC only): Dodger doesn't hang behind something in calm play.
## His follow spot is kept out of things and off Vesk's body, but nothing asked whether the player can see it: standing by a sign, a
## strut or a prop he hung behind it for up to 3 s with Vesk in plain view. Now, when something has stood between the lens and him for
## WAIT seconds while Vesk's head is in view, he glides to the nearest spot by Vesk's head that can be seen, and back once his own spot can.
## And he comes back when he is cut off: Vesk drops through a deck or falls, and Dodger pressed against the floor above him for up to 5 s
## (dodger_life pops him back from 16 m on only). CUT seconds out of the picture, over FAR m away with no clear way: he pops back at once.
## Colliders are asked by a ray, things drawn without one by fly339's map (as fix354). Fights, hiding and trips away have their own rules.
const F := preload("res://scripts/level/fly339/fly339.gd")
const Fix354 := preload("res://scripts/level/fix354/fix354.gd")
const WAIT := 0.3
const BACK := 0.6             # his own spot must be in view this long before he goes back to it
const EVERY := 0.12           # s between looks
const TRIES := 10             # spots asked about in one look
static var _at := 0           # and where the next look goes on
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f884")
const FAR := 6.0
const CUT := 1.0
static var _cut := 0.0
static var _tgt := Vector3.ZERO       # from his own spot to the one he takes instead
static var _off := Vector3.ZERO       # the same, eased
static var _look := 0.0
static var _hid := 0.0
static var _free := 0.0
static var stats := { moved = 0, none = 0, back = 0 }

static func goal(life: RefCounted, head: Vector3, g: Vector3, dt: float) -> Vector3:
	if not ON or not Fix354.on() or not Fix354._ready_map(): return g
	var cam: Camera3D = life.d.get_viewport().get_camera_3d()
	if cam == null or life.fight_k > 0.2 or life.out_k > 0.2 or life.hide_k > 0.0:
		_tgt = Vector3.ZERO; _hid = 0.0
	else:
		_look -= dt
		if _look <= 0.0:
			_look = EVERY
			_check(life, cam, head, g)
	_off = _off.lerp(_tgt, 1.0 - exp(-6.0 * dt))
	if _tgt == Vector3.ZERO and _off.length_squared() < 0.0004: _off = Vector3.ZERO
	return g + _off

## dodger_life.follow asks each frame: cut off from Vesk long enough to pop back to his spot?
static func cut_off(life: RefCounted, p: Vector3, head: Vector3, dt: float) -> bool:
	if not ON or not Fix354.on() or life.out_k > 0.2 or p.distance_to(head) < FAR: _cut = 0.0; return false
	var cam: Camera3D = life.d.get_viewport().get_camera_3d()
	if cam == null or cam.is_position_in_frustum(p) or _ray(life, p, head): _cut = 0.0; return false
	_cut += dt
	if _cut < CUT: return false
	_cut = 0.0; stats.back += 1
	return true

static func _check(life: RefCounted, cam: Camera3D, head: Vector3, g: Vector3) -> void:
	var c := cam.global_position
	if _tgt != Vector3.ZERO:
		_free = _free + EVERY if _sees(life, c, g) else 0.0
		if _free >= BACK: _tgt = Vector3.ZERO; _hid = 0.0; return
		if _sees(life, c, g + _tgt): _hid = 0.0; return
	var body: Vector3 = (life.d.drone as Node3D).global_position
	if not _ray(life, c, head) or _sees(life, c, body): _hid = 0.0; _at = 0; return
	_hid += EVERY
	if _hid < WAIT: return
	_free = 0.0
	var s := _search(life, cam, head, g, body)
	if s != Vector3.INF: stats.moved += 1; _tgt = s - g; _hid = 0.0; _at = 0
	elif _at == 0: stats.none += 1; _hid = -0.6           # (nowhere to go: a rest before he looks again)

## the nearest spot to his own round Vesk's head that is open, in the picture and in view, with an open way from the head and from him
static func _search(life: RefCounted, cam: Camera3D, head: Vector3, g: Vector3, body: Vector3) -> Vector3:
	var right: Vector3 = life._right()
	var fwd := Vector3(right.z, 0, -right.x)
	var c := cam.global_position
	var spots: Array = []
	for lat: float in [0.75, 1.1, -0.75, -1.1, 1.45, -1.45]:
		for up: float in [0.2, 0.55, 0.9]:
			for ahead: float in [-0.3, 0.3, -0.9]:
				var p := head + right * lat + Vector3(0, up, 0) + fwd * ahead
				if p.distance_to(c) < 1.7 or not Fix354._in_frame(p): continue
				spots.append([p.distance_to(g) + 0.3 * p.distance_to(body), p])
	spots.sort_custom(func(a, b): return a[0] < b[0])
	for i in range(_at, mini(_at + TRIES, spots.size())):
		var p: Vector3 = spots[i][1]
		if Fix354._taken(F.me, p) or not _sees(life, c, p) or not _ray(life, head, p) or not Fix354._open_way(F.me, body, p): continue
		life._sq.transform = Transform3D(Basis(), p)
		if life._space().intersect_shape(life._sq, 1).is_empty(): return p
	_at = _at + TRIES if _at + TRIES < spots.size() else 0
	return Vector3.INF

## nothing solid between a and b
static func _ray(life: RefCounted, a: Vector3, b: Vector3) -> bool:
	life._rq.from = a; life._rq.to = b
	return life._space().intersect_ray(life._rq).is_empty()

## nothing solid or drawn between the lens and p (the last bit is his own body)
static func _sees(life: RefCounted, c: Vector3, p: Vector3) -> bool:
	if not _ray(life, c, p): return false
	var d := p - c
	var l := d.length()
	var u := 0.5
	while u < l - 0.2:
		if F.me.has(F._key(c + d * (u / l))): return false
		u += 0.25
	return not _boxed(c, p)

## a drawn prop without a collider between a and b (dodger199's boxes: signs and hanging things, which fly339's map leaves out if they move)
static func _boxed(a: Vector3, b: Vector3) -> bool:
	var dg := Game.level.get_node_or_null("Dodger199") if Game.level else null
	if dg == null or not dg.grid_built: return false
	var done := {}
	for i in 5:
		var q := a.lerp(b, i / 4.0)
		var k := Vector2i(floori(q.x / dg.CELL), floori(q.z / dg.CELL))
		if done.has(k): continue
		done[k] = true
		for e: Array in dg.grid.get(k, []):
			if not (e[0] as AABB).intersects_segment(a, b) or (e[0] as AABB).has_point(a) or not is_instance_valid(e[1]): continue
			if (e[1] as MeshInstance3D).is_visible_in_tree() and (e[1] as Node3D).global_position.distance_squared_to(e[2]) < 0.01: return true
	return false
