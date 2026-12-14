extends RefCounted
## fix399 (`--no-fix399` = off; `--fix399-log` prints the stats at exit). Beta pass 51, two leftovers:
##  1. Plaza fight: a blast threw a big lit chunk through the lens (one frame of solid crate/bot texture), then a white
##     blast flash filled the picture for 2 frames.
##     - The chunks are FX's lit scrap pieces (fx.gd explosion: 12 per blast in the crate's / bot's own material; fx59's
##       heavy plates: 5-9 up to 0.6 m). They are CPUParticles3D, so no unit of cam187 / lens_hide can take one off a
##       layer, and they fly 4-12 m/s in a 55-70 deg cone around straight up.
##       Now: CHUNKS  each chunk burst draws with a copy of its material that dithers out within FADE_FAR m of the lens
##                    (a chunk can never fill the picture), and a burst within AIM_R m of the lens is thrown up AND away from
##                    the lens (the cone tilts away, its width capped at AIM_SPREAD deg) so pieces stop flying at it.
##     - The white flash is fx59's clearing-kill pop (final_blow -> big_moment: a 3 m white-gold billboard for 0.14 s, i.e.
##       2 frames at 15 fps) and fx.gd's explosion cores (2.5-3.5 m additive billboards; fx59's rising fire on a big moment, up to 3.4 m), when the kill or blast is within
##       a few metres of the lens: a 3 m billboard 2 m away covers the whole picture whatever the near fade does.
##       Now: NEAR    the pop, the cores and the rising fire are capped to a size that covers at most ~20% of the picture height at their
##                    distance from the lens (COVER x distance), and the cores dim by the same factor (14 additive cores at half
##                    size still added up to a white cloud). Beyond ~8 m nothing changes. Reduce-flash still drops the pop
##                    and the explosion flash light (unchanged), and still shrinks a short pop on top of this.
##  2. swing380 leftover: on the docks chain the drawn rope (hand to hook) cut through the hook-6 deck lip.
##       Now: ROPE    when the straight rope hand->hook passes through something solid, a bend point is searched just past
##                    the edge it cuts (out along the two faces' normals, up to BEND_MAX m) and the rope is drawn as two
##                    straight pieces that wrap the edge. Drawing only: the swing arc, hook, timing and routes are unchanged.
##                    The body clipping the MastPylon on the mast chain is the arc itself (route geometry): left listed.
## Cost: chunk material copies are cached; one camera read per blast; the rope does 2 rays a swing frame (a few more only
## while it is cut).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-fix399")
const FADE_NEAR := 0.35     # m: chunks are gone this close to the lens
const FADE_FAR := 1.4       # m: and start to dither out here
const AIM_R := 7.0          # m: a chunk burst this close to the lens is thrown away from it
const AIM_SPREAD := 40.0    # deg: cone half-width cap for such a burst
const COVER := 0.3          # billboard size cap = COVER x distance to the lens (~20% of the picture height at 70 deg fov)
const BEND_MAX := 1.2       # m: how far past the cut edge the rope's bend may sit
const BEND_STEP := 0.06

static var stats := {chunk_bursts = 0, chunk_aimed = 0, pops_capped = 0, cores_capped = 0, rope_frames = 0, rope_cut = 0, rope_bent = 0, rope_left = 0}
static var _mats := {}
static var _bend: MeshInstance3D = null

static func _cam() -> Camera3D:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_camera_3d() if t and t.root else null

# ---------------------------------------------------------------- 1a: chunks (fx.gd _emit, 1 line)
static func chunks(p: CPUParticles3D, pos: Vector3) -> void:
	if not ON: return
	stats.chunk_bursts += 1
	var m: Material = p.material_override
	if m is BaseMaterial3D:
		var id := m.get_instance_id()
		var c: BaseMaterial3D = _mats.get(id)
		if c == null:
			if _mats.size() > 96: _mats.clear()
			c = (m as BaseMaterial3D).duplicate() as BaseMaterial3D
			c.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			c.distance_fade_min_distance = FADE_NEAR; c.distance_fade_max_distance = FADE_FAR
			_mats[id] = c
		p.material_override = c
	var cam := _cam()
	if cam == null: return
	var to := pos - cam.global_position
	if to.length() > AIM_R: return
	var away := Vector3(to.x, 0, to.z)
	if away.length() < 0.05: away = -cam.global_basis.z; away.y = 0.0
	# tilt the cone away from the lens; the closer the burst, the more it leans
	var lean := clampf(1.0 - to.length() / AIM_R, 0.0, 1.0) * 0.8 + 0.4
	p.direction = (p.direction.normalized() + away.normalized() * lean).normalized()
	p.spread = minf(p.spread, AIM_SPREAD)
	stats.chunk_aimed += 1

# ---------------------------------------------------------------- 1b: near-lens flashes
## the largest billboard size at `pos` that still leaves most of the picture
static func cap(pos: Vector3) -> float:
	if not ON: return INF
	var cam := _cam()
	if cam == null: return INF
	return maxf(0.25, COVER * cam.global_position.distance_to(pos))

## fx59._pop: the clearing-kill / big-moment pop
static func pop_size(pos: Vector3, size: float) -> float:
	var c := cap(pos)
	if size > c: stats.pops_capped += 1; return c
	return size

## fx.gd explosion: multiplier on the core sizes and heat (the biggest core is 3.5 x scale x sk)
static func core(pos: Vector3, scale: float, sk: float) -> float:
	var c := cap(pos)
	var big := 3.5 * scale * sk
	# in steps of 0.1: FX caches a billboard material per energy, so a smooth factor would make a new one per blast
	if big > c: stats.cores_capped += 1; return maxf(0.2, snappedf(c / big, 0.1))
	return 1.0

# ---------------------------------------------------------------- 2: the rope (player.gd _step_swing, 1 line for 3)
static func rope(p, hand: Vector3, tip: Vector3, hook: Vector3) -> void:
	var r: MeshInstance3D = p.rope
	var bend := Vector3.INF
	if ON:
		stats.rope_frames += 1
		bend = _find_bend(p, hand, tip)
	_seg(r, hand, tip if bend == Vector3.INF else bend, hook)
	if bend == Vector3.INF:
		if _bend and is_instance_valid(_bend): _bend.visible = false
		return
	if _bend == null or not is_instance_valid(_bend):
		_bend = MeshInstance3D.new(); _bend.mesh = r.mesh; _bend.material_override = r.material_override
		_bend.cast_shadow = r.cast_shadow; _bend.top_level = true
		r.add_child(_bend)
	_bend.visible = true
	_seg(_bend, bend, tip, hook)

## one straight piece a->b (the rope is hidden after the swing: the bend piece is its child, so it goes with it)
static func _seg(mi: MeshInstance3D, a: Vector3, b: Vector3, aim: Vector3) -> void:
	mi.global_position = (a + b) * 0.5
	var dir := b - a if a.distance_to(b) > 0.001 else aim - a
	var up := dir.normalized() if dir.length() > 0.001 else Vector3.UP
	mi.global_basis = Basis(Quaternion(Vector3.UP, up)).scaled(Vector3(1, maxf(a.distance_to(b), 0.01), 1))

static func _ray(ss: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; q.exclude = ex
	return ss.intersect_ray(q)

static func _clear(ss: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array) -> bool:
	var d := b - a
	if d.length() < 0.1: return true
	var n := d.normalized() * 0.04
	return _ray(ss, a + n, b - n, ex).is_empty()

static func _find_bend(p, hand: Vector3, tip: Vector3) -> Vector3:
	var d := tip - hand
	if d.length() < 0.6: return Vector3.INF
	var ss: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var ex: Array = [p.get_rid()]
	var n := d.normalized() * 0.04
	var h1 := _ray(ss, hand + n, tip - n, ex)
	if h1.is_empty(): return Vector3.INF
	stats.rope_cut += 1
	var h2 := _ray(ss, tip - n, hand + n, ex)
	var e1: Vector3 = h1.position; var n1: Vector3 = h1.normal
	var e2: Vector3 = h2.position if not h2.is_empty() else e1
	var n2: Vector3 = h2.normal if not h2.is_empty() else n1
	var mid := (e1 + e2) * 0.5
	# out from the cut corner: along the two faces' normals, made square to the rope so the bend stays beside the line
	var out := n1 + n2
	out = out - d.normalized() * out.dot(d.normalized())
	if out.length() < 0.05: out = n1 - d.normalized() * n1.dot(d.normalized())
	if out.length() < 0.05: stats.rope_left += 1; return Vector3.INF
	out = out.normalized()
	var s := BEND_STEP
	while s <= BEND_MAX:
		var b := mid + out * s
		if _clear(ss, hand, b, ex) and _clear(ss, b, tip, ex):
			stats.rope_bent += 1
			return b
		s += BEND_STEP
	stats.rope_left += 1
	return Vector3.INF

static func report() -> String:
	return "[fix399] %s" % str(stats)
