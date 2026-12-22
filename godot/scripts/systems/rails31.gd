extends Node
## Railings that keep Vesk on the deck (rails31, from beta pass 1: 10 of 21 traced falls started on a rail's
## top bar and 16 of 21 were a jump or dash over a rail). Works on every railing in the level, whoever built
## it (level_skyharbor.gd railing()/fence(), geo23/geo26/edges28 rails, the terrace and mast kits): once the
## level is up it finds the railing colliders (thin upright boxes 0.8-1.6 m tall) and looks either side of
## each for floor. A railing with floor on one side and a drop of over 4 m (or nothing) on the other is an
## edge railing, and its inside is the floor side. Railings with floor on both sides are left alone.
##   - Rail tops (`--no-rails31-top`): landing on an edge railing's top bar is a wobble, not a perch: Vesk
##     hops back off it to the inside (dust, a scuffle sound) instead of standing there and stepping off the
##     outside. Anywhere, fight or not. Railings over a floor below can still be stood on and hopped.
##   - Guards (`--no-rails31-guard`): each edge railing carries a guard collider from its top bar up to 3 m
##     above its foot, on a layer of its own that only Vesk ever collides with (shots, bots, the camera and
##     the crowd never touch it). Railings round a story fight floor (a zone with waves, guards or a boss:
##     the junkyard, the plaza, Pier A, the terrace, the gardens, the yard gate, Container Row, the arena) keep
##     theirs up all the time, as a jump over them only ever drops into the clouds, except near a swing hook or
##     a grind rail's end (ZONE_LAYER; `--no-rails31-zone` puts them all with the fight-only ones).
##     All other edge railings raise theirs only while a fight is on round Vesk (a story fight whose floor he
##     is on, a live bot within FIGHT_R, or the boss; GUARD_LAYER), so route hops over railings elsewhere work
##     as before. Bumping a guard shows a short cyan shimmer along the rail (the rails' own glow line
##     "catching" him), so it reads as the railing's safety field rather than an invisible wall.
## Other rails31 parts live where they act: crowd steering round Vesk (level/panic/crowd.gd,
## `--no-rails31-crowd`), the phone opening framing (`--no-rails31-cam`), the qa tests turning cutscenes off
## themselves (`--no-rails31-tests`). `--no-rails31` turns all of them off.
## `--rails31-log` prints what it found (edge railings, guards) and every rail-top hop and guard bump.
## `--rails31-crowd-test` (headless, --no-title --no-bots): for 60 s, every 2 s Vesk is stood in the way of a
## walking citizen (on its path, 1 m ahead of it; every other time someone boarding the shuttle, if anyone is), and every frame counts the people closer than 0.5 m to him
## (clipping into him); prints the total and quits. Run it with and without --no-rails31-crowd.
## `--rails31-fight` keeps the guards up all the time (for the geo probe, which runs with --no-bots:
## `--geo-probe --gp-move=jump,airdash --rails31-fight` measures falls over fight-edge railings).

const P32 := preload("res://scripts/polish32.gd")
const A35 := preload("res://scripts/audio35.gd")
const GUARD_LAYER := 1 << 9      # layer 10: nothing else in the game uses it (guards up in fights only)
const ZONE_LAYER := 1 << 10      # layer 11: guards round the story fight floors (always up)
const GUARD_TOP := 3.0           # guard reaches this far above the railing's foot
const FIGHT_R := 26.0
const SIDE := 1.4                # how far either side of a rail to look for floor
const DROP := 4.0                # a floor further down than this does not count (a pointless fall)

static var _args := OS.get_cmdline_user_args()
static func on(part := "") -> bool:
	if _args.has("--no-rails31"): return false
	return part == "" or not _args.has("--no-rails31-" + part)

var top_on := on("top")
var guard_on := on("guard")
var log_on := _args.has("--rails31-log")
var force_fight := _args.has("--rails31-fight")
var zone_on := on("zone")
var zone_n := 0
var _why := Vector2.INF     # --rails31-why=x,z: print how the railings within 4 m of there were read
var level: Node = null
var edges := {}          # body instance id -> local inward vector (in the body's basis)
var guards: Array = []   # StaticBody3D guards
var bar_guards: Array = []   # [rail_bar node, guard CollisionShape3D]: the guard is off while the bar is up
var _todo: Array = []    # bodies still to look at
const F615 := preload("res://scripts/level/first615/first615.gd")
var _look: F615.Search
var _wait := 0.0
var _fight_t := 0.0
var fight := false
var hops := 0            # rail-top hops so far (tests)
var bumps := 0
var _hop_cd := 0.0
var _bump_cd := 0.0
var _shimmer: MeshInstance3D
var _shimmer_mat: StandardMaterial3D
var _shimmer_t := 0.0
var _q := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	if _args.has("--rails31-crowd-test"): _crowd_test.call_deferred()
	for a in _args:
		if a.begins_with("--rails31-why="):
			var v := a.substr(14).split_floats(","); _why = Vector2(v[0], v[1])
	if not on() or not (top_on or guard_on):
		set_physics_process(false); set_process(false); return
	process_physics_priority = 10      # after Vesk has moved this step
	set_process(false)

func _physics_process(dt: float) -> void:
	if Game.level != level:
		level = Game.level; edges.clear(); guards.clear(); bar_guards.clear(); _todo.clear(); _wait = 1.2; _look = null
		if Game.player and guard_on: Game.player.collision_mask &= ~(GUARD_LAYER | ZONE_LAYER)
	if level == null or not level.is_inside_tree(): return
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0 and F615.ON:
			if _look == null: _look = F615.Search.new(level, "StaticBody3D")     # first615: a slice a tick
			if not _look.step(): _wait = 0.0001; return
			_todo = _look.nodes(); _look = null
			if log_on: print("[rails31] looking at %d static bodies" % _todo.size())
		elif _wait <= 0.0:
			_todo = level.find_children("*", "StaticBody3D", true, false)
			if log_on: print("[rails31] looking at %d static bodies" % _todo.size())
		return
	if not _todo.is_empty():
		_scan_some(40)
		if _todo.is_empty():
			if guard_on and Game.player: Game.player.collision_mask |= ZONE_LAYER
			if log_on: print("[rails31] edge railings %d, guards %d (%d round fight floors, always up)" % [edges.size() - guards.size(), guards.size(), zone_n])
		return
	var p: CharacterBody3D = Game.player
	if p == null or not p.is_inside_tree(): return
	_hop_cd -= dt; _bump_cd -= dt
	if guard_on:
		_fight_t -= dt
		if _fight_t <= 0.0:
			_fight_t = 0.2
			for e in bar_guards:
				if is_instance_valid(e[0]) and is_instance_valid(e[1]) and e[0].body:
					(e[1] as CollisionShape3D).disabled = (e[0].body as CollisionShape3D).disabled
			var f := force_fight or _fight_near(p.global_position)
			if f != fight:
				fight = f
				if fight: p.collision_mask |= GUARD_LAYER
				else: p.collision_mask &= ~GUARD_LAYER
				if log_on: print("[rails31] fight guards %s at %s" % ["up" if fight else "down", p.global_position.snapped(Vector3.ONE * 0.1)])
	preload("res://scripts/level/rail500/rail500.gd").watch(p, edges, dt)   # rail500: a guard with a wall close behind it never traps him
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		var o := c.get_collider() as Node
		if o == null: continue
		var id := o.get_instance_id()
		if not edges.has(id): continue
		if top_on and c.get_normal().y > 0.7 and p.is_on_floor() and _hop_cd <= 0.0:
			_hop(p, o as Node3D, edges[id])
			break
		if guard_on and o.has_meta("rails31_guard") and _bump_cd <= 0.0 and c.get_normal().y < 0.5:
			_bump(c.get_position(), o as Node3D)

## a story fight running round Vesk (between waves too), a live bot close by, or the boss
func _fight_near(pp: Vector3) -> bool:
	var st: Node = Game.story
	if st and st.get("active") == true:
		var zs: Array = st.get("zones")
		var i: int = st.get("index")
		if i >= 0 and i < zs.size() and zs[i].has("rect") and (zs[i].rect as Rect2).grow(6.0).has_point(Vector2(pp.x, pp.z)) \
				and absf(pp.y - float(zs[i].get("y", 0.0))) < 12.0:
			return true
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.is_in_group("dead") or b.get("dead") == true: continue
		var bp := (b as Node3D).global_position
		if absf(bp.y - pp.y) < 14.0 and Vector2(bp.x - pp.x, bp.z - pp.z).length() < FIGHT_R: return true
	for b in get_tree().get_nodes_in_group("boss"):
		if b is Node3D and b.get("dead") != true and (b as Node3D).global_position.distance_to(pp) < 60.0: return true
	return false

## Vesk landed on an edge railing's top (or its guard's): a wobble and a hop back to the inside
func _hop(p: CharacterBody3D, body: Node3D, inward_local: Vector3) -> void:
	var inward := (body.global_basis * inward_local); inward.y = 0.0
	if inward.length() < 0.1: return
	inward = inward.normalized()
	hops += 1; _hop_cd = 0.25
	p.ledge_t = 0.2; p.ledge_dir = inward * 2.0     # 6.4 m/s inward for 0.2 s (player.gd's ledge push)
	p.velocity = inward * 6.4 + Vector3(0, 4.2, 0)
	p.grounded = false; p.jump_cut = true
	FX.dust(p.global_position, 5, 0.7, inward + Vector3.UP, 60.0)
	if not A35.rail_hop(body, p.global_position): Snd.play("land", -8, 0.12)     # audio35: a springy rail wobble
	if log_on: print("[rails31] rail-top hop at %s inward %s" % [p.global_position.snapped(Vector3.ONE * 0.1), inward.snapped(Vector3.ONE * 0.1)])

## a fight guard bumped: a short shimmer along the rail where he hit it
func _bump(at: Vector3, guard: Node3D) -> void:
	bumps += 1; _bump_cd = 0.35
	if _shimmer == null:
		var qm := QuadMesh.new(); qm.size = Vector2(1.8, 1.9)
		_shimmer_mat = StandardMaterial3D.new()
		_shimmer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shimmer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shimmer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shimmer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shimmer_mat.albedo_texture = FX._soft_tex() if FX.has_method("_soft_tex") else null
		_shimmer_mat.albedo_color = Color(0.35, 0.95, 1.0, 0.0)
		_shimmer = MeshInstance3D.new(); _shimmer.mesh = qm; _shimmer.material_override = _shimmer_mat
		_shimmer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_shimmer)
	# face the quad across the rail (its long axis is the guard's local z or x, whichever is longer)
	var gb := guard.global_basis
	var cs := guard.get_child(0) as CollisionShape3D
	var sz: Vector3 = (cs.shape as BoxShape3D).size
	var along := (gb.z if sz.z > sz.x else gb.x).normalized()
	var n := along.cross(Vector3.UP).normalized()
	var base_y := guard.global_position.y - sz.y * 0.5
	_shimmer.global_transform = Transform3D(Basis(along, Vector3.UP, n), Vector3(at.x, base_y + 0.75, at.z))
	_shimmer.visible = true; _shimmer_t = 0.35
	set_process(true)
	FX.sparks(Vector3(at.x, base_y - 0.1, at.z), Color(0.5, 0.95, 1.0), 6, 3.0)
	if not A35.guard_bump(Vector3(at.x, base_y + 0.75, at.z)): Snd.play("land", -14, 0.2)     # audio35: the field's bwomm
	if log_on: print("[rails31] guard bump at %s" % at.snapped(Vector3.ONE * 0.1))

func _process(dt: float) -> void:
	_shimmer_t -= dt
	if _shimmer == null or _shimmer_t <= 0.0:
		if _shimmer: _shimmer.visible = false
		set_process(false); return
	# (intro37, reduced flashing: a dimmer shimmer that fades up and back down instead of popping on)
	_shimmer_mat.albedo_color.a = (0.22 * sin(PI * _shimmer_t / 0.35)) if Game.calm() else 0.55 * _shimmer_t / 0.35

# ---- finding the edge railings ----
func _scan_some(n: int) -> void:
	var ss: PhysicsDirectSpaceState3D = (level as Node3D).get_world_3d().direct_space_state
	while n > 0 and not _todo.is_empty():
		var b = _todo.pop_back()
		n -= 1
		if not is_instance_valid(b) or b is AnimatableBody3D or not (b as Node).is_inside_tree(): continue
		var sb := b as StaticBody3D
		if sb.collision_layer & 1 == 0 or sb.has_meta("rails31_guard"): continue
		var shapes := sb.get_children().filter(func(c): return c is CollisionShape3D)
		if shapes.size() != 1: continue
		var cs := shapes[0] as CollisionShape3D
		if not (cs.shape is BoxShape3D): continue
		# geo23's boom bars and lift gates (level/rail_bar.gd) shut a mouth while their rail is locked or their
		# lift is away: their guard follows them (off while the bar is up)
		var par := sb.get_parent()
		var bar: Node = par if par and par.get("arm") != null and par.get("body") == cs else null
		if cs.disabled and bar == null: continue
		_classify(ss, sb, cs, bar)

func _classify(ss: PhysicsDirectSpaceState3D, sb: StaticBody3D, cs: CollisionShape3D, bar: Node = null) -> void:
	var gt := cs.global_transform
	var sz: Vector3 = (cs.shape as BoxShape3D).size
	var ax := [gt.basis.x, gt.basis.y, gt.basis.z]
	var ext := [sz.x * ax[0].length(), sz.y * ax[1].length(), sz.z * ax[2].length()]
	for i in 3: ax[i] = (ax[i] as Vector3).normalized()
	var up := -1
	for i in 3: if absf((ax[i] as Vector3).dot(Vector3.UP)) > 0.9: up = i
	if up < 0: return
	var h: float = ext[up]
	if h < 0.8 or h > 1.6: return
	var o: Array = [0, 1, 2].filter(func(i): return i != up)
	var thin: int = o[0] if ext[o[0]] < ext[o[1]] else o[1]
	var lng: int = o[1] if thin == o[0] else o[0]
	# (polish32: a hedge on an edge is a railing too, up to 1 m thick; garden_kit.gd marks them)
	if ext[thin] > (1.0 if sb.has_meta("rails31_hedge") else 0.35) or ext[lng] < 0.6: return
	var c := gt.origin
	var base := c.y - h * 0.5
	var top := c.y + h * 0.5
	var nrm: Vector3 = ax[thin]; nrm.y = 0.0; nrm = nrm.normalized()
	var along: Vector3 = ax[lng]
	var k := clampi(roundi(ext[lng] / 2.5), 1, 6)
	var hits := [0, 0]
	_q.collision_mask = 1; _q.exclude = [sb.get_rid()] + ([Game.player.get_rid()] if Game.player else [])
	for j in k:
		var u: float = ((j + 0.5) / k - 0.5) * ext[lng] * 0.9
		var p0: Vector3 = c + along * u
		for s in 2:
			var sp := p0 + nrm * SIDE * (1.0 if s == 0 else -1.0)
			_q.from = Vector3(sp.x, top + 0.3, sp.z); _q.to = Vector3(sp.x, base - DROP, sp.z)
			var hit := ss.intersect_ray(_q)
			if not hit.is_empty() and (hit.normal as Vector3).y > 0.6: hits[s] += 1
	if _why != Vector2.INF and Vector2(c.x, c.z).distance_to(_why) < 4.0:
		print("[rails31] why: rail at %s len %.1f h %.2f: floor hits %s of %d per side (side +%s)" % [c.snapped(Vector3.ONE * 0.1), ext[lng], h, hits, k, nrm.snapped(Vector3.ONE * 0.1)])
	var inward := Vector3.ZERO
	if hits[0] * 2 >= k and hits[1] * 4 <= k and hits[1] < hits[0]: inward = nrm
	elif hits[1] * 2 >= k and hits[0] * 4 <= k and hits[0] < hits[1]: inward = -nrm
	if inward == Vector3.ZERO:
		if P32.on("rails") and guard_on and zone_on and ext[lng] >= 4.0 and _on_fight_floor(c, base): _partial(ss, sb, gt, ax, ext, up, base, top, nrm, along, c)
		return
	edges[sb.get_instance_id()] = sb.global_basis.inverse() * inward
	if guard_on:
		var g := _add_guard(sb, gt, ax, ext, up, base, top, inward)
		if g and bar: bar_guards.append([bar, g.get_child(0)])

## polish32 (`--no-polish32-rails`): a long railing with floor beyond part of it (a bridge or a deck meets it
## there) was left alone, end to end; the yard gate's south rail had void beyond its west end, and Vesk fell off
## its top there. Such a rail round a story fight floor is looked at metre by metre: where there is deck inside and nothing outside for
## 2 m or more, that stretch gets a guard of its own (the rail itself keeps no rail-top hop, as the floor
## beyond the rest of it may be a way on).
func _partial(ss: PhysicsDirectSpaceState3D, sb: StaticBody3D, gt: Transform3D, ax: Array, ext: Array, up: int,
		base: float, top: float, nrm: Vector3, along: Vector3, c: Vector3) -> void:
	var lng_i := 0
	for i in 3: if i != up and ext[i] >= ext[3 - up - i]: lng_i = i
	var L: float = ext[lng_i]
	var n := clampi(int(L), 4, 40)
	var hit := [[], []]
	for j in n:
		var p0: Vector3 = c + along * (((j + 0.5) / n - 0.5) * L)
		for s in 2:
			var sp := p0 + nrm * SIDE * (1.0 if s == 0 else -1.0)
			_q.from = Vector3(sp.x, top + 0.3, sp.z); _q.to = Vector3(sp.x, base - DROP, sp.z)
			var h := ss.intersect_ray(_q)
			hit[s].append(not h.is_empty() and (h.normal as Vector3).y > 0.6)
	var cnt := [hit[0].count(true), hit[1].count(true)]
	var ins := 0 if cnt[0] >= cnt[1] else 1
	if cnt[ins] * 2 < n: return
	var inward := nrm if ins == 0 else -nrm
	var j := 0
	while j < n:
		if not (hit[ins][j] and not hit[1 - ins][j]): j += 1; continue
		var j0 := j
		while j < n and hit[ins][j] and not hit[1 - ins][j]: j += 1
		if j - j0 < 2: continue
		var u0 := (float(j0) / n - 0.5) * L; var u1 := (float(j) / n - 0.5) * L
		var e2: Array = ext.duplicate(); e2[lng_i] = u1 - u0
		var g2 := Transform3D(gt.basis, c + along * ((u0 + u1) * 0.5))
		var g := _add_guard(sb, g2, ax, e2, up, base, top, inward)
		if log_on and g: print("[rails31] polish32 part guard at %s len %.1f" % [g.global_position.snapped(Vector3.ONE * 0.1), u1 - u0])
		if _why != Vector2.INF and Vector2(c.x, c.z).distance_to(_why) < ext[lng_i] * 0.5 + 4.0:
			print("[rails31] why: rail at %s len %.1f: part guard %.1f..%.1f m along" % [c.snapped(Vector3.ONE * 0.1), L, u0, u1])

func _add_guard(sb: StaticBody3D, gt: Transform3D, ax: Array, ext: Array, up: int, base: float, top: float, inward: Vector3) -> StaticBody3D:
	var hg := base + GUARD_TOP - top
	if hg < 0.4: return null
	var g := StaticBody3D.new()
	g.collision_layer = ZONE_LAYER if zone_on and (sb.has_meta("rails66_zone") or _on_fight_floor(gt.origin, base)) else GUARD_LAYER
	if g.collision_layer == ZONE_LAYER: zone_n += 1
	g.collision_mask = 0
	g.set_meta("rails31_guard", true)
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	# box axes: x across, y up, z along (whatever the rail's own axes were)
	var thin_i := 0
	for i in 3: if i != up and ext[i] <= ext[3 - up - i]: thin_i = i
	var lng_i: int = 3 - up - thin_i
	bx.size = Vector3(0.25, hg, ext[lng_i])
	cs.shape = bx; g.add_child(cs)
	sb.add_child(g)
	var bz: Vector3 = ax[lng_i]; bz.y = 0.0; bz = bz.normalized()
	var bxv := Vector3.UP.cross(bz).normalized()
	g.global_transform = Transform3D(Basis(bxv, Vector3.UP, bz), Vector3(gt.origin.x, top + hg * 0.5, gt.origin.z))
	edges[g.get_instance_id()] = g.global_basis.inverse() * inward
	guards.append(g)
	return g


# ---- --rails31-crowd-test ----
func _crowd_test() -> void:
	var cr: Node = null
	var t0 := Time.get_ticks_msec()
	while cr == null or not cr.get("ready_"):
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		if Game.level: cr = Game.level.find_child("Crowd", true, false)
		if Time.get_ticks_msec() - t0 > 120000: print("[rails31-crowd] FAIL no crowd"); get_tree().quit(1); return
	var p: CharacterBody3D = Game.player
	var clip := 0; var frames := 0; var placed := 0; var mind := 9.0; var boards := 0
	var tt := 0.0; var next := 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	while tt < 60.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var dt := get_process_delta_time(); tt += dt
		if tt >= next:
			next = tt + 2.0
			# nearest walking person to the plaza's middle that has a path ahead
			# every other placement goes for someone boarding the shuttle if anyone is (the gangway clip)
			var st := "board" if placed % 2 == 1 else "walk"
			var walkers: Array = (cr.people as Array).filter(func(q): return q.state == st and not q.path.is_empty() and q.pi < q.path.size())
			if walkers.is_empty():
				walkers = (cr.people as Array).filter(func(q): return q.state == "walk" and not q.path.is_empty() and q.pi < q.path.size())
			if st == "board" and walkers.size() > 0 and walkers[0].state == "board": boards += 1
			if not walkers.is_empty():
				var w: Dictionary = walkers[rng.randi() % walkers.size()]
				var dir: Vector3 = (w.path[w.pi] as Vector3) - w.pos; dir.y = 0.0
				if dir.length() > 0.01:
					p.velocity = Vector3.ZERO
					p.global_position = w.pos + dir.normalized() * 1.0 + Vector3(0, 0.1, 0)
					placed += 1
		var pp := p.global_position
		for q in cr.people:
			if not q.active or q.state == "gone": continue
			var d := Vector2(q.pos.x - pp.x, q.pos.z - pp.z).length()
			if absf(q.pos.y - pp.y) > 1.5: continue
			mind = minf(mind, d)
			if d < 0.5: clip += 1
		frames += 1
	print("[rails31-crowd] %s: %d placements (%d in front of someone boarding), %d frames, person-frames inside 0.5 m of Vesk %d, closest %.2f m" % ["steer on" if on("crowd") else "steer off", placed, boards, frames, clip, mind])
	get_tree().quit()

## is this railing (centre c, foot y) on the edge of a story fight floor (a zone with waves or a boss)? Not
## where a way off leaves over it: within 6 m of a swing hook or 3 m of a grind rail's end (those keep the
## fight-only guard, down outside fights). Activate zones' guard decks (the turbine piers, the mast) are
## traversal routes too and keep fight-only guards.
func _on_fight_floor(c: Vector3, foot: float) -> bool:
	if level == null or not ("zones" in level): return false
	var hit := false
	for z in level.zones:
		if not (z.has("waves") or z.get("kind", "") == "boss"): continue
		var r = z.get("rect")
		if r is Rect2 and (r as Rect2).grow(2.0).has_point(Vector2(c.x, c.z)) and absf(foot - float(z.get("y", 0.0))) < 2.5: hit = true; break
	if not hit: return false
	if "hooks" in level:
		for h in level.hooks:
			if is_instance_valid(h) and h is Node3D:
				var hp := (h as Node3D).global_position
				if Vector2(hp.x - c.x, hp.z - c.z).length() < 6.0: return false
	if "rails" in level:
		for rl in level.rails:
			var cv: Curve3D = rl.get("curve")
			var pth: Node3D = rl.get("path")
			if cv == null or cv.point_count == 0: continue
			for e in [cv.get_point_position(0), cv.get_point_position(cv.point_count - 1)]:
				var ep: Vector3 = pth.global_transform * e if pth and pth.is_inside_tree() else e
				if ep.distance_to(Vector3(c.x, foot + 0.5, c.z)) < 3.5: return false
	return true
