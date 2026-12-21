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
##                    A flash card (the pops) closer than POP_SKIP m isn't drawn at all, and the blast's flash light dims with the
##                    cores (its light on the floor right in front of the lens read as a white band).
##             GLOW   an additive burst (fire, sparks, embers) within GLOW_R m of the lens fades its pixels out from GLOW_FAR
##                    to GLOW_NEAR m off the lens (cam269's own fade is 0.7 -> 0.15 m, made for dust). With the chunks gone, ~100
##                    sparks and cores 2-3 m away still stacked into a white cloud (review of the first version).
##  2. swing380 leftover: on the docks chain the drawn rope (hand to hook) cut through the hook-6 deck lip.
##       Now: ROPE    when the straight rope hand->hook passes through something solid, a bend point is searched just past
##                    the edge it cuts (out along the two faces' normals, up to BEND_MAX m) and the rope is drawn as two
##                    straight pieces that wrap the edge. Drawing only: the swing arc, hook, timing and routes are unchanged.
##                    The body clipping the MastPylon on the mast chain is the arc itself (route geometry): left listed.
## Cost: chunk material copies are cached; one camera read per blast; the rope does 2 rays a swing frame (a few more only
## while it is cut).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-fix399")
## fix399b (beta pass 59, `--no-fix399b` = off; on top of the above): in the Yard Gate fight a Plated Roller rolled up to the
## lens and filled the lower half of the picture, then its fuse blast drew white rings across a third of it.
##   BOTS   a bot within BOT_R m of the lens gets the same near dither Vesk has (its own materials, in place, distance
##          fade from BOT_GONE to BOT_SOLID m): the part of it right at the lens turns see-through. Bots aren't hidden.
##   RINGS  the blast's ground rings (FX.ring and fx59's shockwave ring) stop growing RING_GAP m short of the lens instead
##          of sweeping through it (a ring is a flat band on the floor: from a low lens it became a white arc across the picture).
static var ONB: bool = ON and not OS.get_cmdline_user_args().has("--no-fix399b")
const BOT_R := 4.0
const BOT_GONE := 0.5
const BOT_SOLID := 1.7
const RING_GAP := 1.6
const FADE_NEAR := 0.35     # m: chunks are gone this close to the lens
const FADE_FAR := 1.4       # m: and start to dither out here
const AIM_R := 7.0          # m: a chunk burst this close to the lens is thrown away from it
const AIM_SPREAD := 40.0    # deg: cone half-width cap for such a burst
const COVER := 0.3          # billboard size cap = COVER x distance to the lens (~20% of the picture height at 70 deg fov)
const POP_SKIP := 3.0       # m: no flash card at all this close to the lens (a 0.14 s white pop filled the picture)
const GLOW_R := 7.0         # m: additive bursts this close to the lens use the far fade below
const GLOW_NEAR := 1.2
const GLOW_FAR := 3.5       # Vesk stands ~4 m from the lens: his own sparks are never faded
const R493 := preload("res://scripts/level/misc493/rope493.gd")
const BEND_MAX := 1.2       # m: how far past the cut edge the rope's bend may sit
const BEND_STEP := 0.06

static var stats := {bots_faded = 0, rings_capped = 0, glows_faded = 0, chunk_bursts = 0, chunk_aimed = 0, pops_capped = 0, pops_skipped = 0, cores_capped = 0, rope_frames = 0, rope_cut = 0, rope_bent = 0, rope_left = 0}
static var _mats := {}
static var _glows := {}
static var _bend: MeshInstance3D = null

static func _cam() -> Camera3D:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_camera_3d() if t and t.root else null

# ---------------------------------------------------------------- 1a: chunks and glows (fx.gd _emit, 1 line)
static func emit(p: CPUParticles3D, pos: Vector3, chunk: bool) -> void:
	if not ON: return
	if chunk: chunks(p, pos); return
	# an additive burst near the lens (fire, sparks, embers): its pixels fade out from GLOW_FAR to GLOW_NEAR m off the lens,
	# instead of cam269's 0.7 -> 0.15 m (made for dust drifting onto the lens; a blast 2-3 m away still stacked into white)
	var m := p.material_override as BaseMaterial3D
	if m == null or m.blend_mode != BaseMaterial3D.BLEND_MODE_ADD: return
	var cam := _cam()
	if cam == null or cam.global_position.distance_to(pos) > GLOW_R: return
	var c: BaseMaterial3D = _glows.get(m.get_instance_id())
	if c == null:
		if _glows.size() > 96: _glows.clear()
		c = m.duplicate() as BaseMaterial3D
		c.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		c.distance_fade_min_distance = GLOW_NEAR; c.distance_fade_max_distance = GLOW_FAR
		_glows[m.get_instance_id()] = c
	p.material_override = c
	stats.glows_faded += 1

static func chunks(p: CPUParticles3D, pos: Vector3) -> void:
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
	var d := cam.global_position.distance_to(pos)
	if d < POP_SKIP: return 0.0
	return maxf(0.25, COVER * d)

## fx59._pop: the clearing-kill / big-moment pop: none at all closer than POP_SKIP. Note: the pop cards are billboards
## without keep-scale, so they always draw as fx59's 1 m quad whatever their size (an old fx59 quirk, left as is: fixing
## it would make every pop up to 3x bigger); the size cap only matters if that is ever changed.
static func pop_size(pos: Vector3, size: float) -> float:
	var c := cap(pos)
	if c <= 0.0: stats.pops_skipped += 1; return 0.0   # fx59._pop returns: no card at all
	if size > c: stats.pops_capped += 1; return c
	return size

## fx.gd explosion: multiplier on the core sizes and heat (the biggest core is 3.5 x scale x sk)
static func core(pos: Vector3, scale: float, sk: float) -> float:
	var c := cap(pos)
	var big := 3.5 * scale * sk
	if c <= 0.0: stats.cores_capped += 1; return 0.05   # closer than POP_SKIP: a spark of a core (0.5 m cores 1.5 m off still filled the middle)
	# in steps of 0.1: FX caches a billboard material per energy, so a smooth factor would make a new one per blast
	if big > c: stats.cores_capped += 1; return maxf(0.1, snappedf(c / big, 0.1))
	return 1.0

# ---------------------------------------------------------------- fix399b
## the radius a ground ring may grow to at `pos` (FX.ring, fx59._ring): RING_GAP short of the lens when the lens is low
## and inside its reach
static var ring_k := 1.0    # light left on the last ring_r ring (1 = full): a capped ring is dimmer too, or it piles on the core

static func ring_r(pos: Vector3, r: float) -> float:
	ring_k = 1.0
	if not ONB: return r
	var cam := _cam()
	if cam == null: return r
	var c := cam.global_position
	if c.y - pos.y > 3.0: return r       # (a high lens looks down on it: a ring reads as a ring)
	var h := Vector2(c.x - pos.x, c.z - pos.z).length()
	if h > r + RING_GAP: return r
	stats.rings_capped += 1
	var rc := clampf(h - RING_GAP, 0.3, r)
	ring_k = maxf(0.25, snappedf(rc / maxf(r, 0.01), 0.25))
	return rc

## a bot close to the lens: near dither on its own materials (once per material)
static func bot_near(b: Node) -> void:
	if not ONB or b.has_meta("f399b"): return
	b.set_meta("f399b", true)
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var mats: Array = [m3.material_override]
		if m3.mesh: for i in m3.mesh.get_surface_count(): mats.append(m3.get_active_material(i))
		for m in mats:
			if m is BaseMaterial3D and (m as BaseMaterial3D).distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED:
				var see := (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED   # (glass/glow parts fade by alpha)
				(m as BaseMaterial3D).distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA if see else BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				(m as BaseMaterial3D).distance_fade_min_distance = BOT_GONE
				(m as BaseMaterial3D).distance_fade_max_distance = BOT_SOLID
	stats.bots_faded += 1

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
	mi.global_basis = preload("res://scripts/level/scaled453/scaled453.gd").line(up, Vector3(1, maxf(a.distance_to(b), 0.01), 1))   # scaled453: the piece spans a to b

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
	if out.length() >= 0.05:
		out = out.normalized()
		var s := BEND_STEP
		while s <= BEND_MAX:
			var b := mid + out * s
			if _clear(ss, hand, b, ex) and _clear(ss, b, tip, ex):
				stats.rope_bent += 1
				return b
			s += BEND_STEP
	var b2 := R493.around(ss, hand, tip, mid, d, ex)     # rope493: round the slab's far side (a deck or platform cut through its middle)
	if b2 != Vector3.INF: stats.rope_bent += 1; stats.rope_round = int(stats.get("rope_round", 0)) + 1; return b2
	stats.rope_left += 1
	return Vector3.INF

static func report() -> String:
	return "[fix399] %s" % str(stats)
