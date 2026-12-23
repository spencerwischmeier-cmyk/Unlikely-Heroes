extends Node3D
## inter101 (2026-12-07): fifth interactive-environment pass, narrowed to living responses from things that already exist
## (no new props, decals or clutter). react44/71/73, inter91 and event78 left two things silent:
##   - GULLS: the flocks wheeling over the cableway (life70_extras) startle when Vesk dashes, lands hard or shoots within
##     ~40 m: they swerve away from him, climb, beat their wings faster and a gull cries, then settle back into their circle.
##   - CRATES: the stacked crates he lands on (or hard beside) creak and wobble a hair (a visual-only tilt, never the collision)
##     with a small dust puff.
## Citizens glancing or flinching: life48/life70 already do that (their people live in private dictionaries), and perched
## pigeons / gulls already flush in plaza_life and sky_polish, so they were left alone.
## No collision, no lights, no instance uniforms, no new meshes; nothing runs per frame unless a flock or crate is near.
## Existing sounds only. Nothing shows during a boss fight. `--no-inter101` turns it off, `--inter101-test` runs the
## headless check (inter101_test.gd), `--inter101-log` prints counts, `--inter101-shots=<prefix>` saves stills.

const AE := preload("res://scripts/systems/ambient_emitters.gd")
const Device := preload("res://scripts/device.gd")
const NEAR_R := 30.0
const STARTLE_R := 40.0

static var inst: Node3D = null

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-inter101")

var L: Node3D
var stats := { ready = false, flocks = 0, crates = 0, startles = 0, creaks = 0 }
var _phone := false
var _boss := false
var _log := false
var _gulls: Array = []       # life70_extras gull dictionaries (n, wl, wr, c ...), with our own s (startle 0..1) and off
var _crates: Array = []
var _near_c: Array = []
var _wob: Array = []
var _hot: Array = []         # gulls with s > 0
var _near_clock := 0.0
var _prev_ground := true
var _vy_min := 0.0
var _shot_t := 0.0
var _cry_cd := 0.0
var _frames := 0

func setup(level: Node3D) -> void:
	L = level
	inst = self
	_phone = Device.phone()
	_log = OS.get_cmdline_user_args().has("--inter101-log")
	Game.boss_started.connect(func(_n): _boss = true)
	Game.boss_defeated.connect(func(_n): _boss = false)

func _exit_tree() -> void:
	if inst == self: inst = null

const H241 := preload("res://scripts/level/hitch241/hitch241.gd")
var _g241: Array = []
const O952 := preload("res://scripts/level/o952/o952.gd")
var _looking := false

func _physics_process(_dt: float) -> void:
	_frames += 1
	if _frames < 8: return
	if not stats.ready:
		if _crates.is_empty(): _find_crates()      # (o772: found under the title)
		stats.crates = _crates.size()
		stats.ready = true
		if _log and OS.get_cmdline_user_args().has("--o772-check"): print("[o772-check] crates ", hash(str(_crates.map(func(c): return [c.box, c.base, c.vis.map(func(v): return L.get_path_to(v))]))), " ", _crates.size())
	# the flocks are built a little later than the rest of the level: look again now and then until they exist
	if _gulls.is_empty() and _frames % 30 == 0 and _frames < 1800: _find_gulls()

func _find_gulls() -> void:
	# hitch241: the full level walk (~30 ms) only every 10th look; between, only the nodes that have a gulls list
	if O952.ON and (_g241.is_empty() or _frames % 300 == 0):      # o952: that walk in slices
		if _looking: return
		_looking = true
		var got: Variant = await O952.having(self, L, "gulls")
		_looking = false
		if got == null: return
		_g241 = got
		if not _gulls.is_empty(): return
	elif _g241.is_empty() or _frames % 300 == 0 or not H241.ON: _g241 = L.find_children("*", "Node3D", true, false).filter(func(x): return "gulls" in x)
	for n in _g241:
		if is_instance_valid(n) and "gulls" in n and n.gulls is Array and not (n.gulls as Array).is_empty() and typeof(n.gulls[0]) == TYPE_DICTIONARY and n.gulls[0].has("wl"):
			for g in n.gulls: _gulls.append(g)
	stats.flocks = _gulls.size()
	if _log and not _gulls.is_empty(): print("[inter101] ", stats)

## crates: the stacked-crate bodies of the docks / market. Only their visual children wobble (never the body)
func _find_crates() -> void:
	for n in L.find_children("*", "CollisionObject3D", true, false):
		if _crates.size() >= (12 if _phone else 24): break
		if not String(n.name).to_lower().contains("crate"): continue
		var shape: CollisionShape3D = null
		for ch in n.get_children():
			if ch is CollisionShape3D and ch.shape is BoxShape3D: shape = ch; break
		if shape == null: continue
		var vis: Array = []
		for ch in n.get_children():
			if ch is Node3D and not (ch is CollisionShape3D) and not (ch is CollisionObject3D) and not (ch is GPUParticles3D): vis.append(ch)
		if vis.is_empty(): continue
		var b: BoxShape3D = shape.shape
		var c: Vector3 = shape.global_position
		var h := b.size * 0.5 * (shape.global_transform.basis.get_scale())
		_crates.append({ vis = vis, box = AABB(c - h, h * 2.0), base = vis.map(func(v): return (v as Node3D).rotation), t = 0.0, cd = 0.0 })

func _process(dt: float) -> void:
	if not stats.ready or _boss: return
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	_cry_cd -= dt
	_shot_t -= dt
	_near_clock -= dt
	var pp: Vector3 = pl.global_position
	if _near_clock <= 0.0:
		_near_clock = 0.25
		var r2 := NEAR_R * NEAR_R
		_near_c = _crates.filter(func(s): return (s.box as AABB).get_center().distance_squared_to(pp) < r2)
	var vel: Vector3 = pl.velocity
	var grounded: bool = pl.grounded
	var dashing: bool = pl.dash_t > 0.0 or pl.since_dash < 0.25
	var impact := 0.0
	if not grounded: _vy_min = minf(_vy_min, vel.y)
	elif not _prev_ground:
		impact = -_vy_min
		_vy_min = 0.0
	_prev_ground = grounded
	if dashing or impact > 8.0: _startle(pp)
	_step_gulls(dt)
	_step_wob(dt)
	if impact > 3.0:
		for c in _near_c:
			if c.cd > 0.0: continue
			var bx: AABB = (c.box as AABB).grow(0.6)
			if bx.has_point(pp + Vector3(0, 0.1, 0)) or (bx.has_point(Vector3(pp.x, bx.get_center().y, pp.z)) and absf(pp.y - (c.box as AABB).end.y) < 3.0 and impact > 6.0): _creak(c, clampf(impact / 14.0, 0.4, 1.0))
	for c in _near_c: c.cd -= dt

# ------------------------------------------------------------------ gulls
## Vesk made a sudden move at `at`: every flock gull within STARTLE_R flinches away
func _startle(at: Vector3) -> void:
	for g in _gulls:
		var n: Node3D = g.n
		if not n.visible or g.get("s", 0.0) > 0.4: continue
		var d := Vector2(n.global_position.x - at.x, n.global_position.z - at.z).length()
		if d > STARTLE_R: continue
		if g.get("s", 0.0) <= 0.0: _hot.append(g)
		g.s = 1.0
		g.away = Vector3(n.global_position.x - at.x, 0, n.global_position.z - at.z).normalized()
		g.off = Vector3.ZERO
		stats.startles += 1
		if _cry_cd <= 0.0:
			_cry_cd = 2.5
			AE.play3("gull_call", n.global_position, -12.0, 1.2, 0.1, 0.5)

## weapon_feel.impact(): a shot hit the world here
static func shot_at(pos: Vector3) -> void:
	if inst != null and is_instance_valid(inst) and inst.stats.ready and not inst._boss: inst._startle(pos)

# runs after the flock's own _process (we are later in the tree), so our offset rides on their position
func _step_gulls(dt: float) -> void:
	var i := _hot.size() - 1
	while i >= 0:
		var g: Dictionary = _hot[i]
		var n: Node3D = g.n
		g.s = maxf(0.0, g.s - dt / 2.6)
		var k: float = g.s
		var e := sin(k * PI)   # eases out and back
		if n.visible:
			var out: Vector3 = g.away
			n.position += out * (e * 6.0) + Vector3(0, e * 3.0, 0)
			n.rotation.z += e * 0.5
			var w := 0.9 * e * sin(Time.get_ticks_msec() * 0.03 + g.ph)
			(g.wl as Node3D).rotation.z += w; (g.wr as Node3D).rotation.z -= w
		if g.s <= 0.0:
			g.erase("s"); _hot.remove_at(i)
		i -= 1

# ------------------------------------------------------------------ crates
func _creak(c: Dictionary, power: float) -> void:
	c.cd = 1.5; c.t = 0.6
	if not _wob.has(c): _wob.append(c)
	stats.creaks += 1
	var bx: AABB = c.box
	AE.play3("os_creak", bx.get_center() + Vector3(0, bx.size.y * 0.5, 0), -12.0 + 3.0 * power, 1.2, 0.1, 0.4)
	FX.dust(Vector3(bx.get_center().x, bx.position.y + 0.1, bx.get_center().z), 3 if _phone else 5, 0.5)

func _step_wob(dt: float) -> void:
	var i := _wob.size() - 1
	while i >= 0:
		var c: Dictionary = _wob[i]
		c.t -= dt
		var k := clampf(c.t / 0.6, 0.0, 1.0)
		for j in c.vis.size():
			var v = c.vis[j]
			if is_instance_valid(v):
				var b: Vector3 = c.base[j]
				(v as Node3D).rotation = b + Vector3(sin(c.t * 38.0), 0, cos(c.t * 31.0)) * 0.022 * k
		if c.t <= 0.0: _wob.remove_at(i)
		i -= 1
