extends Node
## w650 (2026-12-22): street life on the eight far floating districts (docks/sky.gd), 110-300 m out. They had smoke, windows,
## figures and outages (atmos495-501), but no traffic of their own. PC only, nothing on phones:
##   trams   a three-car tram rides round each deck's rim, held to the dark service band far586 drew there (two trams on the
##           big decks). It slows, waits at two stops and pulls away again. Its windows are lit.
##   cars    small hover cars go round each deck in a lane just off the rim, keeping their distance (the decks themselves are
##           full of towers). The lane swings out round every tower that hangs over the rim.
##   lights  two sets of traffic lights stand on each rim on the side the islands see; the cars queue at red and pull away
##           on green.
## In the panic (atmos501's outages) the two hardest hit districts lose power: their trams coast to a halt with dark windows and their traffic
## lights blink amber (steady with reduced flashing) while the cars crawl past. They come back with that district's own turn.
## Three draws in all (one MultiMesh each for trams, cars, lights; one shader), no shadows, lights or colliders. Poses are only
## written for districts in the picture. Seeded (650xxx).
## `--no-w650` = off; `--no-w650-<trams|cars>`; `--w650-log` = census; (dev) `--w650-out` = every district's power is out.
const Device := preload("res://scripts/device.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const Fix499 := preload("res://scripts/level/fix499/fix499.gd")
const Kit := preload("res://scripts/level/w650/w650_kit.gd")
const MID := Vector3(25, 0, -5)      # the middle of the islands (docks/sky.gd frame)
const TRAM_V := 7.5
const TRAM_ACC := 1.3
const CAR_GAP := 6.6                 # nose to nose at a standstill
const STEP := 1.0                    # metres between the lane's points
const TICK := 0.1                    # how often a district's traffic decides on its speeds (s)
const LANE_Y := 0.5                  # the cars' underside over the deck's top
const LINE_COLS := [Color(0.16, 0.52, 0.55), Color(0.86, 0.4, 0.26), Color(0.9, 0.68, 0.24), Color(0.3, 0.42, 0.66)]
const CAR_COLS := [Color(0.86, 0.3, 0.24), Color(0.95, 0.78, 0.3), Color(0.3, 0.58, 0.72), Color(0.92, 0.9, 0.84), Color(0.4, 0.62, 0.46), Color(0.88, 0.52, 0.28)]

var L
var log_on := OS.get_cmdline_user_args().has("--w650-log")
var stats := { districts = 0, trams = 0, cars = 0, lights = 0, in_view = 0, still = 0 }
var shown := true
var _force_out := OS.get_cmdline_user_args().has("--w650-out")
var _sw: Node3D
var _host: Node3D
var _tmm: MultiMesh
var _cmm: MultiMesh
var _lmm: MultiMesh
var _d: Array = []                   # districts: { c, r, trams, cars, path, len, lights, power 0..1, out: bool, a501: its atmos501 entry }
var _slow_t := 0.0
var _log_t := 0.0
var _rng := RandomNumberGenerator.new()

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-w650") and Device.tier() == "pc"

static func part(p: String) -> bool:
	return on() and not OS.get_cmdline_user_args().has("--no-w650-" + p)

func _ready() -> void:
	set_process(false)
	if not on():
		queue_free(); return
	_rng.seed = 650000
	_build.call_deferred()

## (dev) atmos495_shots.gd's pair
func set_shown(v: bool) -> void:
	shown = v
	if _host: _host.visible = v

# ------------------------------------------------------------------ build
func _build() -> void:
	for i in 24:                     # after env402 (the houses) and atmos501 (the outages)
		if not await F.frame(self, true): return
	_sw = (L as Node).find_child("SkyWorld", false, false) as Node3D
	if _sw == null: return
	var towers: Array = []; var decks: Array = []
	for c in _sw.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh:
			var cm := (c as MeshInstance3D).mesh as CylinderMesh
			if is_equal_approx(cm.height, 3.0) and cm.radial_segments == 20: decks.append([(c as Node3D).position + Vector3.UP * 1.5, cm.top_radius])
	if decks.is_empty(): return
	for c in _sw.get_children():     # the tall towers' holders (only the first keeps its name)
		if c is Node3D and not (c is GeometryInstance3D) and decks.any(func(k): return absf(c.position.y - k[0].y) < 0.1 and Vector2(c.position.x - k[0].x, c.position.z - k[0].z).length() < float(k[1])):
			towers.append(_tower(c))
	var houses := _houses()
	_host = Node3D.new(); _host.name = "W650"
	for i in decks.size():
		var c: Vector3 = decks[i][0]; var r: float = decks[i][1]
		var d := { c = c, r = r, trams = [], cars = [], path = PackedVector3Array(), poses = [] as Array[Transform3D], len = 0.0, lights = [], run = TICK * i / decks.size(), power = 1.0, out = false, a501 = null }
		if part("trams"): _add_trams(d, i)
		if part("cars"):
			var near: Array = []
			for b in towers + houses:
				if (b[0] as Vector2).distance_to(Vector2(c.x, c.z)) < r + 16.0 and absf(float(b[4]) - c.y) < 1.5: near.append(b)
			d.path = _lane(c, r, near); d.len = d.path.size() * STEP
			_add_cars(d, near)
		_d.append(d)
	_make_draws()
	_sw.add_child(_host)
	stats.districts = _d.size()
	if log_on: print("[w650] built ", stats, " lanes ", _d.map(func(d): return roundi(d.len)))
	_slow()
	for d in _d: _pose(d)
	set_process(true)

## what stands on a deck, seen from above: [middle (x, z), unit x axis, half size x, half size z, foot height]
func _tower(n: Node3D) -> Array:
	var b := AABB(); var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = _to(m as Node3D, n) * (m as MeshInstance3D).get_aabb()
		b = bb if first else b.merge(bb); first = false
	var ax := Vector2(n.basis.x.x, n.basis.x.z).normalized()
	return [Vector2(n.position.x, n.position.z), ax, b.size.x * 0.5, b.size.z * 0.5, n.position.y]

static func _to(n: Node3D, root: Node3D) -> Transform3D:
	var x := Transform3D.IDENTITY; var p: Node = n
	while p != root and p is Node3D: x = (p as Node3D).transform * x; p = p.get_parent()
	return x

func _houses() -> Array:             # env402's houses and trees, from its batches
	var out: Array = []
	var host := _sw.find_child("Env402_sky", false, false) as Node3D
	if host == null: return out
	for c in host.get_children():
		if not (c is MultiMeshInstance3D) or not c.has_meta("xforms"): continue
		for t in (c.get_meta("xforms") as Array):
			var x: Transform3D = host.transform * (t as Transform3D)
			var s := x.basis.get_scale()
			var foot := x.origin.y - s.y * 0.5
			if s.y < 1.5 or maxf(s.x, s.z) < 0.35: continue
			if s.x < 1.0 and s.z < 1.0 and s.y > 4.0: continue      # aerials
			out.append([Vector2(x.origin.x, x.origin.z), Vector2(x.basis.x.x, x.basis.x.z).normalized(), s.x * 0.5, s.z * 0.5, foot])
	return out

static func _gap(p: Vector2, b: Array) -> float:      # from p to the box b, 0 inside
	var d: Vector2 = p - (b[0] as Vector2); var ax: Vector2 = b[1]
	return Vector2(maxf(absf(d.dot(ax)) - float(b[2]), 0.0), maxf(absf(d.dot(Vector2(-ax.y, ax.x))) - float(b[3]), 0.0)).length()

## The cars' lane round a deck: 4 m off the rim, further out where a tower hangs over it, as smooth points STEP apart.
const RAYS := 120
const CLEAR := 1.9
static func _lane(c: Vector3, r: float, near: Array) -> PackedVector3Array:
	var h := Vector2(c.x, c.z)
	var need := PackedFloat32Array()
	for a in RAYS:
		var dir := Vector2.from_angle(TAU * a / RAYS)
		var out := r + 4.0
		for b in near:
			while out < r + 16.0 and _gap(h + dir * out, b) < CLEAR: out += 0.25
		need.append(out)
	var rad := need.duplicate()
	for it in 60:
		var was := rad.duplicate()
		for a in RAYS: rad[a] = maxf(need[a], (was[a - 1] + was[a] + was[(a + 1) % RAYS]) / 3.0)
	var pts := PackedVector2Array(); var total := 0.0
	for a in RAYS: pts.append(h + Vector2.from_angle(TAU * a / RAYS) * rad[a])
	for a in RAYS: total += pts[a].distance_to(pts[(a + 1) % RAYS])
	var n := int(total / STEP)
	var path := PackedVector3Array(); var i := 0; var run := 0.0
	for k in n:
		var at := total * k / n
		while i < RAYS - 1 and run + pts[i].distance_to(pts[i + 1]) < at: run += pts[i].distance_to(pts[i + 1]); i += 1
		var q := pts[i].lerp(pts[(i + 1) % RAYS], clampf((at - run) / pts[i].distance_to(pts[(i + 1) % RAYS]), 0.0, 1.0))
		path.append(Vector3(q.x, c.y + LANE_Y, q.y))
	return path

func _add_trams(d: Dictionary, i: int) -> void:
	var a0 := _rng.randf() * TAU
	var way := 1.0 if _rng.randf() < 0.5 else -1.0
	var rad: float = float(d.r) + 1.6
	# the stops: one on the islands' side, one opposite, so two trams wait at the same time
	var face: float = atan2(MID.z - (d.c as Vector3).z, MID.x - (d.c as Vector3).x) + _rng.randf_range(-0.7, 0.7)
	var first := _rng.randf_range(0.0, PI * rad)
	for k in (2 if float(d.r) >= 24.0 else 1):
		(d.trams as Array).append({ rad = rad, way = way, stop = face, s = first + k * PI * rad, v = TRAM_V, wait = 0.0, col = LINE_COLS[i % LINE_COLS.size()], i0 = stats.trams * 3 })
		stats.trams += 1

func _add_cars(d: Dictionary, near: Array) -> void:
	var path: PackedVector3Array = d.path; var c: Vector3 = d.c; var n := path.size()
	for i in n: (d.poses as Array[Transform3D]).append(Transform3D(Basis.looking_at(path[(i + 2) % n] - path[i - 1]), path[i]))
	# the traffic lights: on the rim, clear of the houses, as near as can be to 40 degrees either side of the islands' bearing
	var face := atan2(MID.z - c.z, MID.x - c.x)
	for side in [-0.7, 0.7]:
		for k in 40:
			var a: float = face + float(side) + 0.03 * ((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)
			var p := c + Vector3(cos(a), 0, sin(a)) * (float(d.r) - 0.4) + Vector3.UP * 0.4      # on the kerb
			var ok := true
			for b in near: if _gap(Vector2(p.x, p.z), b) < 0.8: ok = false; break
			if not ok: continue
			var at := 0
			for i in n: if path[i].distance_squared_to(p) < path[at].distance_squared_to(p): at = i
			(d.lights as Array).append({ at = at * STEP, p = p, lamp = 2, shows = -1, t = _rng.randf_range(2.0, 12.0), yaw = PI * 0.5 - a, i = stats.lights })
			stats.lights += 1
			break
	var cars := clampi(int(d.len / 24.0), 4, 9)
	for k in cars:
		var v := _rng.randf_range(5.0, 7.5)
		(d.cars as Array).append({ s = fposmod(d.len * (k + _rng.randf_range(-0.2, 0.2)) / cars, d.len), v = v, top = v, brake = 0.0, i = stats.cars, col = CAR_COLS[_rng.randi() % CAR_COLS.size()] })
		stats.cars += 1

func _mm(mesh: Mesh, count: int, nm: String) -> MultiMesh:
	if count == 0: return null
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
	mm.mesh = mesh; mm.instance_count = count
	var box := AABB(_d[0].c, Vector3.ZERO)
	for d in _d: box = box.merge(AABB((d.c as Vector3) - Vector3.ONE * (float(d.r) + 5.0), Vector3.ONE * (float(d.r) + 5.0) * 2.0))
	mm.custom_aabb = box              # fixed: no need to measure it again each time something moves
	var mi := MultiMeshInstance3D.new(); mi.name = nm; mi.multimesh = mm; mi.material_override = Kit.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Fix499.drawn(mi)                  # posed in _process
	_host.add_child(mi)
	return mm

func _make_draws() -> void:
	_tmm = _mm(Kit.tram(), stats.trams * 3, "W650Trams")
	_cmm = _mm(Kit.car(), stats.cars, "W650Cars")
	_lmm = _mm(Kit.lights(), stats.lights, "W650Lights")
	for d in _d:
		for t in d.trams:
			for k in 3:
				_tmm.set_instance_color(int(t.i0) + k, t.col); _tmm.set_instance_custom_data(int(t.i0) + k, Color(1, 3, 0, 0))
		for c in d.cars: _cmm.set_instance_color(c.i, c.col); _cmm.set_instance_custom_data(c.i, Color(0, 3, 0, 0))
		for l in d.lights:
			_lmm.set_instance_transform(l.i, Transform3D(Basis(Vector3.UP, l.yaw), l.p)); _lmm.set_instance_color(l.i, Color.WHITE)

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	if not shown: return
	dt = minf(dt, 0.1)
	_slow_t -= dt
	if _slow_t <= 0.0: _slow_t = 0.25; _slow()
	var cam := get_viewport().get_camera_3d()
	var at := Vector3.ZERO; var ahead := Vector3.FORWARD; var half := PI
	if cam:
		var inv := _sw.global_transform.affine_inverse()
		at = inv * cam.global_position; ahead = -(inv.basis * cam.global_transform.basis.z).normalized()
		var vs := get_viewport().get_visible_rect().size
		var tv := tan(deg_to_rad(cam.fov) * 0.5)
		half = atan(tv * sqrt(1.0 + pow(vs.x / maxf(vs.y, 1.0), 2.0))) + 0.05      # to the picture's corner
	var seen := 0
	for d in _d:
		d.run = float(d.run) + dt        # since its last decision; until the next one everything keeps its speed
		if float(d.run) >= TICK: _drive(d, float(d.run)); d.run = 0.0
		var to: Vector3 = (d.c as Vector3) - at
		var dist := to.length()
		if dist > float(d.r) + 6.0 and ahead.angle_to(to) > half + asin((float(d.r) + 6.0) / dist): continue
		seen += 1
		_pose(d)
	stats.in_view = seen

## 4 times a second: who has power, and what the traffic lights show
func _slow() -> void:
	var a501: Node = L.get_node_or_null("Atmos501") if L else null
	var state: String = String(a501.get("_state")) if a501 else ""
	var blink := not Game.calm() and fmod(Time.get_ticks_msec() * 0.001, 1.0) >= 0.5
	stats.still = 0
	for d in _d:
		if d.a501 == null and a501:
			for e in (a501.get("_d") as Array):
				if (e.c as Vector3).distance_to(d.c) < 2.0: d.a501 = e
		var out := false
		if d.a501 and (state == "out" or state == "back"):      # only the two hardest hit stop altogether
			var harder := 0
			for e in (a501.get("_d") as Array): if float(e.hit) > float(d.a501.hit): harder += 1
			out = harder < 2 and float(d.a501.wave_t) < 0.0
		d.out = out or _force_out
		if d.out: stats.still += 1
		var p := move_toward(float(d.power), 0.0 if d.out else 1.0, 0.25)
		if p != float(d.power):
			d.power = p
			for t in d.trams:
				for k in 3: _tmm.set_instance_custom_data(int(t.i0) + k, Color(p, 3, 0, 0))
		for l in d.lights:
			if d.out: l.lamp = 3 if blink else 1
			else:
				if int(l.lamp) == 3: l.lamp = 1; l.t = 0.0
				l.t = float(l.t) - 0.25
				if float(l.t) <= 0.0:
					l.lamp = [2, 0, 1][int(l.lamp)]                # red -> green -> amber -> red
					l.t = [_rng.randf_range(5.0, 8.0), 2.0, _rng.randf_range(9.0, 15.0)][int(l.lamp)]
			if int(l.shows) != int(l.lamp):
				l.shows = l.lamp
				_lmm.set_instance_custom_data(l.i, Color(0, float(l.lamp), 0, 0))
	_log_t -= 0.25
	if log_on and _log_t <= 0.0:
		_log_t = 10.0
		var v := []
		for d in _d: v.append("%s%s" % [",".join(d.trams.map(func(t): return "%.0f" % t.v)), "|" + ",".join(d.cars.map(func(c): return "%.0f" % c.v)) + "|" + ",".join(d.lights.map(func(l): return str(l.lamp))) if d.len > 0.0 else ""])
		print("[w650] in view %d, without power %d, speeds %s" % [stats.in_view, stats.still, " / ".join(v)])

## everything moves on at the speed it had for the `dt` since the last call (as _pose has shown it), then picks a new speed
func _drive(d: Dictionary, dt: float) -> void:
	for t in d.trams:
		var lap: float = PI * float(t.rad)                          # two stops, half a lap apart
		t.s = fposmod(float(t.s) + float(t.v) * dt, lap * 2.0)
		if d.out:
			t.v = move_toward(float(t.v), 0.0, TRAM_ACC * 0.6 * dt)
		elif float(t.wait) > 0.0:
			t.wait = float(t.wait) - dt; t.v = 0.0
		else:
			var left := lap - fposmod(float(t.s), lap)
			if left > lap - 0.05: left = lap                           # just pulling away from this one
			if left < 0.05 and float(t.v) < 0.6: t.v = 0.0; t.wait = 7.0; t.s = roundf(float(t.s) / lap) * lap
			else: t.v = minf(float(t.v) + TRAM_ACC * dt, minf(minf(TRAM_V, sqrt(2.0 * TRAM_ACC * left)), left / TICK))
	var n: int = d.cars.size(); var round: float = d.len
	for c in d.cars: c.s = fposmod(float(c.s) + float(c.v) * dt, round)
	for k in n:
		var c: Dictionary = d.cars[k]
		var room: float = fposmod(float(d.cars[(k + 1) % n].s) - float(c.s), round) - CAR_GAP
		for l in d.lights:
			if int(l.lamp) == 2 or d.out: continue
			var to := fposmod(float(l.at) - float(c.s), round) - 3.2      # its nose stops short of the post
			if to < 0.0 or to > 40.0: continue
			if int(l.lamp) == 1 and to < float(c.v) * float(c.v) / 8.0: continue      # too late to stop on amber
			room = minf(room, to)
		var was: float = c.v
		var goal: float = minf(float(c.top) * (0.5 if d.out else 1.0), sqrt(8.0 * maxf(room, 0.0)))
		c.v = minf(goal, was + 2.5 * dt) if goal > was else maxf(goal, was - 6.0 * dt)
		c.brake = 1.0 if float(c.v) < 0.1 or was - float(c.v) > 1.0 * dt else 0.0

func _pose(d: Dictionary) -> void:
	var run: float = d.run
	for t in d.trams:
		for k in 3:
			var a: float = float(t.stop) + float(t.way) * (float(t.s) + float(t.v) * run - (k - 1) * (Kit.TRAM_LEN + 0.45)) / float(t.rad)
			var o := Vector3(cos(a), 0, sin(a))      # the arm points in, whichever way it rides
			_tmm.set_instance_transform(int(t.i0) + k, Transform3D(Basis(o, Vector3.UP, o.cross(Vector3.UP)), (d.c as Vector3) + o * float(t.rad) + Vector3(0, -1.45, 0)))
	var path: Array[Transform3D] = d.poses; var n := path.size()
	for c in d.cars:
		var x := fposmod(float(c.s) + float(c.v) * run, float(d.len)) / STEP
		var i := int(x) % n
		var at := path[i]
		at.origin = at.origin.lerp(path[(i + 1) % n].origin, x - floorf(x))
		_cmm.set_instance_transform(c.i, at)
		if float(c.brake) != float(c.get("shows", -1.0)):
			c.shows = c.brake; _cmm.set_instance_custom_data(c.i, Color(0, 3, float(c.brake), 0))
