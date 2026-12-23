extends Node
## g843 (level 1, PC, `--no-g843` = off): the light under a post lamp goes with the lamp when it swings.
## g658 painted a pool of light under the hanging lamps that lit nothing; a lamp that Vesk knocks or shoots swings up to 0.9 rad for a
## few seconds and its pool stayed where it was. The pool now stands under the lamp, leaning a little the way the shade points.
## Only the lamps on react44/71/73's posts: the market's paper lanterns sway 2 to 4 cm, which nobody sees in a soft pool of 3 m.
## It also puts the pools under the lamps that are there: react44 looks for free floor at every start, so new props move some of its
## lamps, and g658's baked list left light on the floor with no lamp over it and lamps with none.
## Lamps farther than FAR stay as they are; a lamp at rest costs one comparison a frame, and only for the near ones.
const FAR := 40.0
const POST := [0.72, 0.34]              # the post lamps' colour in g658's list
const BULB := Vector3(0, -0.52, 0)      # in the swinging part (react44_props._lamp)
const LEAN := 0.35                      # how much of the shade's direction the light follows; the lantern shines all round
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g843")

var pairs: Array = []      # [pool's instance id, swinging part's id, the pool's place at rest, lamp's place at rest, last tilt]
var near: Array = []
var _next := 0.0
var _t := 0.0
var _tries := 0

static func build(L: Node3D) -> void:
	if not ON: return
	var n := new(); n.name = "G843"; L.add_child(n)

func _process(dt: float) -> void:
	_t += dt
	if _t < _next: return _follow()
	_next = _t + 0.5
	if pairs.is_empty(): return _pair()
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	near = pairs.filter(func(p): return p[4] != Vector2.ZERO or cam.global_position.distance_squared_to(p[3]) < FAR * FAR)
	_follow()

## once g658 has painted its pools (a second after the load, over a few frames)
func _pair() -> void:
	_tries += 1
	var pools := get_parent().get_node_or_null("G658Pools")
	if _tries > 20 or (pools == null and _tries > 6): set_process(false); return
	if _t < 3.0 or pools == null or pools.get_child_count() == 0: return
	var lamps: Array = []      # [swinging part, lamp's place at rest, its pool]
	for r in ["React44", "React71", "React73"]:
		var R := get_parent().get_node_or_null(r)
		if R == null or not "items" in R: continue
		for it: Dictionary in R.items:
			if it.get("sub") == "lamp" and is_instance_valid(it.get("node")): lamps.append([it.node, (it.node as Node3D).global_position + BULB, null])
	for l: Array in lamps: l[2] = _under(pools, l[1])
	# react44 looks for free floor at every start, so any new prop or collider moves some of its lamps away from g658's baked list
	var gone := 0; var new_ := 0
	for row: Array in pools.LAMPS:
		if row[3] != POST[0] or row[4] != POST[1]: continue
		var at := Vector3(row[0], row[1], row[2])
		if lamps.any(func(l): return l[1].distance_to(at) < 0.5): continue
		var d := _under(pools, at)
		if d and not lamps.any(func(l): return l[2] == d): pools.remove_child(d); d.queue_free(); gone += 1
	for l: Array in lamps:
		if l[2] == null: l[2] = _paint(pools, l[1]); new_ += 1 if l[2] else 0
		if l[2]: pairs.append([l[2].get_instance_id(), l[0].get_instance_id(), l[2].global_position, l[1], Vector2.ZERO])
	if OS.get_cmdline_user_args().has("--g843-log"):
		print("[g843] %d post lamps, %d with a pool; %d pools stood where no lamp is any more, %d lamps got theirs" % [lamps.size(), pairs.size(), gone, new_])
		for l: Array in lamps: print("[g843]   lamp %.2v %s" % [l[1], "" if l[2] else "lit enough by others, or no floor"])
	if pairs.is_empty(): set_process(false)

static func _under(pools: Node, at: Vector3) -> Decal:
	for d in pools.get_children():
		if not d is Decal or d.basis.y.y < 0.9: continue
		var q: Vector3 = d.global_position
		if q.y < at.y and at.y - q.y < 3.0 and Vector2(q.x - at.x, q.z - at.z).length() < 0.3: return d
	return null

## the pool g658 would have painted under a post lamp here, by its own rules
static func _paint(pools: Node, at: Vector3) -> Decal:
	var h: Dictionary = pools._ground(at)
	if h.is_empty(): return null
	var drop: float = at.y - h.position.y
	var r: float = pools._clear(at, h.position.y, clampf(drop * 1.05 + 0.5, 1.2, 3.4))
	var e: float = pools.FLOOR_E * clampf(pow(2.2 / drop, 0.8), 0.6, 1.15)
	for d in pools.get_children():
		if d is Decal and d.basis.y.y > 0.9 and absf(d.global_position.y - h.position.y) < 0.5:
			e -= d.emission_energy * maxf(0.0, 1.0 - d.global_position.distance_to(h.position) / (d.size.x * 0.5 + r * 0.5))
	if e < 0.11: return null
	pools._pool(h.position + Vector3(0, 0.03, 0), Basis.IDENTITY, r, pools._tint([0, 0, 0, POST[0], POST[1]]), e, 0.16)
	return pools.get_child(pools.get_child_count() - 1)

func _follow() -> void:
	for p: Array in near:
		var piv := instance_from_id(p[1]) as Node3D
		if piv == null: continue
		var down := -piv.global_basis.y.normalized()
		var tilt := Vector2(down.x, down.z)
		if tilt.length_squared() < 0.0001: tilt = Vector2.ZERO
		if tilt.is_equal_approx(p[4]): continue
		var pool := instance_from_id(p[0]) as Node3D
		if pool == null: continue
		p[4] = tilt
		pool.global_position = place(p[2], p[3], tilt)

## where the light lands: under the lamp, plus a part of the way its shade points
static func place(rest: Vector3, lamp: Vector3, tilt: Vector2) -> Vector3:
	var drop := maxf(lamp.y - rest.y, 0.0); var out := tilt * -BULB.y
	out += tilt / maxf(sqrt(maxf(1.0 - tilt.length_squared(), 0.0)), 0.5) * drop * LEAN
	return rest + Vector3(out.x, 0, out.y)
