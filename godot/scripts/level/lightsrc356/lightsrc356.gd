extends Node
## lightsrc356: light comes from where it looks like it should. Works on the level's existing lights only (no new
## lights, no grade/tonemap/glow change, sign lamps untouched); PC tier (Forward+) only, `--no-lightsrc356` turns it off,
## `--lightsrc356-log` prints what it did. Runs once the late look passes and the chaos dressing have made their lights.
##  - Shadowless lights that shine through a deck, roof or wall onto a lit surface behind it (a fire on a gangway
##    lighting the ground under it, a stall lamp lighting the room below) get cheap shadows: dual-paraboloid, and only
##    near Vesk (the shadow fades out from 18 m, the light keeps its own fade). At most MAX_SHADOWS, worst first; the
##    leak test is the census's (lightsrc356_probe.gd): of 42 directions, how many reach a lit surface behind a
##    floor/roof/wall-sized collider within 75% of the light's range, bright enough there to see.
##  - Area fill lights placed by the look passes (no lamp of their own) that ended up buried in a building or a
##    container, or sitting on a container's roof, move to the nearest open air at the same height.
##  - RECOLOUR: lights whose own bulb glows another colour take the bulb's hue (checked one by one on stills).
const Device := preload("res://scripts/device.gd")
const S504 := preload("res://scripts/level/spike504/spike504.gd")   # spike504: the searches and the per-light tests are spread over frames (--no-spike504)
const O868 := preload("res://scripts/level/o868/o868.gd")
const MAX_SHADOWS := 14
const SHADOW_FADE := 18.0
const FILL_OWNERS := ["Light75Lamps", "Look64", "Look68", "Look52"]
## [position (final world), colour] for lights checked on stills
const RECOLOUR := []

static var ON := not OS.get_cmdline_user_args().has("--no-lightsrc356")
static var F1158 := not OS.get_cmdline_user_args().has("--no-f1158")      # f1158: nothing is written down about lights that left with the game
var log_on := OS.get_cmdline_user_args().has("--lightsrc356-log")
var gtime := 0.0
var report: Array = []      # what was done, for the probe

static func wanted() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

func _physics_process(dt: float) -> void: gtime += dt

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	while gtime < 26.0: await get_tree().physics_frame
	var lvl: Node = Game.level
	if lvl == null or not is_instance_valid(lvl): return
	var space := (lvl as Node3D).get_world_3d().direct_space_state
	var lights: Array
	if S504.ON:
		var got = await S504.search(self, lvl, ["OmniLight3D", "SpotLight3D"], true)
		if got == null: return
		lights = got[0] + got[1]
	else: lights = lvl.find_children("*", "OmniLight3D", true, false) + lvl.find_children("*", "SpotLight3D", true, false)
	lights = lights.filter(func(l): return l.is_inside_tree() and l.is_visible_in_tree() and not _sign(l))
	_t0 = Time.get_ticks_usec()
	await _unbury(space, lights)
	if _gone: return
	_recolour(lights)
	await _shadows(space, lights)
	if _gone: return
	if log_on:
		for r in report: print("[lightsrc356] ", r)
		print("[lightsrc356] done: %d changes" % report.size())

var _t0 := 0
var _gone := false      # the level went during a wait
## spike504: once a slice is used up, wait a physics frame (false: `l` is gone, or this node left the tree)
func _go_on(l) -> bool:
	if S504.ON and S504.due(_t0):
		if O868.LOG: O868.lap("lights", _t0)
		if not await preload("res://scripts/level/o870/o870.gd").frame(self, true): _gone = true; return false
		_t0 = Time.get_ticks_usec()
	return is_instance_valid(l) and l.is_inside_tree()

func _sign(n: Node) -> bool:
	var o := n
	while o:
		var nm := String(o.name)
		if nm.contains("Sign") or nm.contains("sign"): return true
		if o.get_script() and String(o.get_script().resource_path).contains("sign"): return true
		o = o.get_parent()
	return false

func _owned_by(n: Node, names: Array) -> bool:
	var o := n.get_parent()
	while o and o != Game.level:
		if String(o.name) in names: return true
		o = o.get_parent()
	return false

# ------------------------------------------------------------------ buried fill lights
## the big box (two sides of 1.5 m or more) the point is in, or null
func _box_at(space: PhysicsDirectSpaceState3D, p: Vector3) -> Variant:
	var q := PhysicsPointQueryParameters3D.new(); q.position = p; q.collision_mask = 1; q.collide_with_areas = false
	for h in space.intersect_point(q, 4):
		if _slab(h.collider, h.shape): return h.collider
	return null

func _free(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var sh := SphereShape3D.new(); sh.radius = 0.4
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.transform = Transform3D(Basis(), p); q.collision_mask = 1
	return space.intersect_shape(q, 1).is_empty()

## metres down to the first world surface (99 if none within 6 m)
func _drop(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 6.0); q.collision_mask = 1
	var h := space.intersect_ray(q)
	return p.distance_to(h.position) if h else 99.0

func _unbury(space: PhysicsDirectSpaceState3D, lights: Array) -> void:
	for l in lights:
		if not await _go_on(l):
			if _gone: return
			continue
		if not _owned_by(l, FILL_OWNERS): continue
		var p: Vector3 = l.global_position
		var why := ""
		if _box_at(space, p) != null: why = "inside a building/container"
		else:
			var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 0.6); q.collision_mask = 1
			var h := space.intersect_ray(q)
			if h and _slab(h.collider, h.shape) and _drop(space, (h.position as Vector3) + Vector3.DOWN * 0.3) > 0.6: why = "on top of a container/roof"
		if why == "": continue
		var floor_h := 2.4       # keep it about where it was above the walkable floor
		var best := Vector3.INF; var bd := INF
		for ri in range(1, 11):
			var r := ri * 0.5
			for k in 16:
				if O868.ON and not await _go_on(l): break
				var a := k * TAU / 16.0
				var c := p + Vector3(cos(a), 0, sin(a)) * r
				if _box_at(space, c) != null or not _free(space, c): continue
				var d := _drop(space, c)
				if d < 1.2 or d > 4.5: continue       # over open floor, not on top of something nor out over the edge
				var c2 := c + Vector3.DOWN * (d - floor_h) if d > floor_h + 0.4 else c
				if _box_at(space, c2) != null or not _free(space, c2): c2 = c
				if r < bd: bd = r; best = c2
			if best != Vector3.INF or not is_instance_valid(l): break
		if _gone and F1158: return
		if not is_instance_valid(l): continue
		if best == Vector3.INF:
			report.append("left %s (%s): no open spot within 5 m" % [l.get_path(), why]); continue
		report.append("moved %s from %s to %s (%s)" % [str(l.get_path()).right(48), p.snapped(Vector3.ONE * 0.1), best.snapped(Vector3.ONE * 0.1), why])
		l.global_position = best

# ------------------------------------------------------------------ colours checked on stills
func _recolour(lights: Array) -> void:
	for e in RECOLOUR:
		for l in lights:
			if not is_instance_valid(l): continue
			if l.global_position.distance_to(e[0]) < 0.3:
				report.append("recoloured %s %s -> %s" % [str(l.get_path()).right(48), l.light_color.to_html(false), (e[1] as Color).to_html(false)])
				l.light_color = e[1]

# ------------------------------------------------------------------ leak shadows
func _shadows(space: PhysicsDirectSpaceState3D, lights: Array) -> void:
	var ranked: Array = []
	for l in lights:
		if not await _go_on(l):
			if _gone: return
			continue
		if l.shadow_enabled or l.light_energy < 0.3: continue
		var rng: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
		if rng < 3.0: continue
		var lk := await _leak(space, l, l.global_position, rng)
		if lk[0] >= 4: ranked.append([lk[1], l, lk[0]])
	if _gone and F1158: return      # closed during the last light: the lights are out of the tree already
	ranked = ranked.filter(func(r): return is_instance_valid(r[1]))
	ranked.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(ranked.size(), MAX_SHADOWS):
		var l: Light3D = ranked[i][1]
		l.shadow_enabled = true
		l.shadow_bias = 0.08; l.shadow_normal_bias = 1.0
		if l is OmniLight3D:     # the cheap mode; the compatibility renderer only has cube maps
			(l as OmniLight3D).omni_shadow_mode = OmniLight3D.SHADOW_CUBE if RenderingServer.get_current_rendering_method() == "gl_compatibility" else OmniLight3D.SHADOW_DUAL_PARABOLOID
		if not l.distance_fade_enabled:
			l.distance_fade_enabled = true; l.distance_fade_begin = 50.0; l.distance_fade_length = 12.0
		l.distance_fade_shadow = SHADOW_FADE
		report.append("shadows on %s (%d leak directions)" % [str(l.get_path()).right(48), ranked[i][2]])
	for i in range(MAX_SHADOWS, ranked.size()):
		report.append("leak left (over the cap) %s (%d)" % [str(ranked[i][1].get_path()).right(48), ranked[i][2]])

## of 42 directions, those that reach a lit surface behind a floor/roof/wall-sized collider: [count, strength]
static func leak(space: PhysicsDirectSpaceState3D, l: Light3D, p: Vector3, rng: float) -> Array:
	var n := 0; var s := 0.0
	for d: Vector3 in _dirs():
		var e := _leak_dir(space, l, p, rng, d)
		if e > 0.0: n += 1; s += e
	return [n, s]

## o868: the same, a few directions a frame
func _leak(space: PhysicsDirectSpaceState3D, l: Light3D, p: Vector3, rng: float) -> Array:
	if not O868.ON: return leak(space, l, p, rng)
	var n := 0; var s := 0.0
	for d: Vector3 in _dirs():
		if not await _go_on(l): return [0, 0.0]
		var e := _leak_dir(space, l, p, rng, d)
		if e > 0.0: n += 1; s += e
	return [n, s]

## how strongly the light reaches a lit surface behind a collider in direction d (0 = it doesn't)
static func _leak_dir(space: PhysicsDirectSpaceState3D, l: Light3D, p: Vector3, rng: float, d: Vector3) -> float:
	if l is SpotLight3D and (-l.global_basis.z).angle_to(d) > deg_to_rad((l as SpotLight3D).spot_angle): return 0.0
	var q := PhysicsRayQueryParameters3D.create(p, p + d * rng); q.collision_mask = 1
	var h := space.intersect_ray(q)
	if h.is_empty(): return 0.0
	var d1: float = p.distance_to(h.position)
	if d1 < 0.25: return 0.0
	if not (h.collider is StaticBody3D) or not _slab(h.collider, h.shape): return 0.0
	var q2 := PhysicsRayQueryParameters3D.create(h.position + d * 0.06, p + d * rng * 0.75); q2.collision_mask = 1
	var h2 := space.intersect_ray(q2)
	if h2.is_empty(): return 0.0
	var d2: float = p.distance_to(h2.position)
	if d2 - d1 < 0.5: return 0.0
	var att := 1.0 - d2 / rng
	var e := l.light_energy * att * att
	if e < 0.04: return 0.0
	if (h2.normal as Vector3).dot(-d) < 0.2: return 0.0
	return e

static func _slab(co: Object, shape_i: int) -> bool:
	if not (co is CollisionObject3D): return false
	var own := (co as CollisionObject3D).shape_find_owner(shape_i)
	var cs := (co as CollisionObject3D).shape_owner_get_owner(own) as CollisionShape3D
	if cs == null: return true
	var sh := cs.shape
	if sh is BoxShape3D:
		var z: Vector3 = (sh as BoxShape3D).size * cs.global_basis.get_scale()
		return int(z.x >= 1.5) + int(z.y >= 1.5) + int(z.z >= 1.5) >= 2
	return sh is ConcavePolygonShape3D or sh is WorldBoundaryShape3D or sh is HeightMapShape3D

static var _dc: Array = []
static func _dirs() -> Array:
	if _dc.size(): return _dc
	for i in 42:
		var y := 1.0 - (i + 0.5) / 42.0 * 2.0
		var r := sqrt(1.0 - y * y)
		var t := i * PI * (3.0 - sqrt(5.0))
		_dc.append(Vector3(cos(t) * r, y, sin(t) * r))
	return _dc
