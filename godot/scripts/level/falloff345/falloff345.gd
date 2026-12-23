extends Node
## falloff345 (2026-12-13): enemies that fall off or get stuck never stall a fight, and a fall is scored fairly.
## Before: a ground bot that went over an edge without a heavy knock (or under the world) fell to y -40 and self-destructed
## (no sprockets, not Vesk's kill, the final-blow show 40 m under the deck if it was the last); one that landed on a lower
## deck, a ledge under the fight floor or inside a solid stayed there while it had a line to Vesk or was in view (unstick only
## moves unseen bots with no line; ai212.stranded only bots carried *above* the deck), and the fight waited on it.
## Now, a few times a second, for every live bot (story fights, route skirmishes, boss adds):
##   fell     falling 6 m under its fight floor: if Vesk's hit sent it (hit_react's heavy-knock fall already scores that one;
##            here: any hit in the last 2.5 s) it is his kill and its sprockets drop where it went over (as hit_react does);
##            otherwise (it slid, was shoved by a bot or landed in a gap) it drops back in on its fight floor
##   level    standing 2.5 m+ above or below its fight floor while Vesk is on it: back on the floor after 2.5 s once the
##            camera isn't on it, or after 12 s anyway (a roost it can't leave and he can't reach)
##   inside   its middle inside a solid (layer 1) for 1 s: back on the floor
##   hornets  inside a solid for 1.5 s, or under the fight floor for 3 s: back up over the floor
## "Back on the floor" is a floor-checked spot in its zone, 6-16 m from Vesk, out of the camera's view when there is one,
## with room round it, and the drop-in puff (ai212's). Counts, damage and payouts are otherwise unchanged: a bot that fell on
## its own still has to be beaten (and pays when it is). `--no-falloff345` turns it off; `--falloff345-log` prints each move.

const STEP := 0.1
const FELL := 6.0
const LEVEL := 2.5
const LEVEL_T := 2.5
const LEVEL_CAP := 12.0
const INSIDE_T := 1.0
const FLY_INSIDE_T := 1.5
const FLY_UNDER_T := 3.0
const HIT_T := 2.5

static var _args := OS.get_cmdline_user_args()
static func on() -> bool: return not _args.has("--no-falloff345")
var log_on := _args.has("--falloff345-log")
var acc := 0.0
var track := {}     # instance id -> { home, good, lv, ins, und }
var puts := 0
var kills := 0
var _ball := SphereShape3D.new()

func _ready() -> void:
	_ball.radius = 0.62
	Game.bot_hit.connect(func(b, _a): if is_instance_valid(b): b.set_meta(&"fo345_hit", _now()))

func _now() -> float:
	return preload("res://scripts/level/f939/f939.gd").sec()

func _space() -> PhysicsDirectSpaceState3D:
	return get_viewport().get_world_3d().direct_space_state

func _physics_process(dt: float) -> void:
	acc += dt
	if acc < STEP: return
	var step := acc; acc = 0.0
	var pl: Node3D = Game.player
	if pl == null or Game.input_locked: return
	var live := {}
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is CharacterBody3D) or b.dead or not b.is_inside_tree() or b.get("cable") != null: continue
		var id: int = b.get_instance_id()
		live[id] = true
		var e: Dictionary = track.get(id, {})
		if e.is_empty():
			var hy := home_y(b)
			if is_nan(hy): continue
			e = { home = hy, good = Vector3.INF, lv = 0.0, ins = 0.0, und = 0.0 }; track[id] = e
		_check(b, e, step, pl)
	for id in track.keys(): if not live.has(id): track.erase(id)

## The bot's fight floor height: its story zone's (or an activate zone guard group's, or the route skirmish's), else where it
## first stands (fliers: the floor under it). NAN while a ground bot is still dropping in.
static func home_y(b: CharacterBody3D) -> float:
	var zr: Rect2 = b.get("zone") if b.get("zone") is Rect2 else Rect2()
	var st: Node = Game.story
	if st and zr.size.x > 0.0 and st.index >= 0 and st.index < st.zones.size():
		for i in [st.index, st.index - 1]:
			if i < 0: continue
			var z: Dictionary = st.zones[i]
			if z.get("rect") == zr: return float(z.get("y", 0.0))
			for g in z.get("guards", []): if g.get("rect") == zr: return float(g.get("y", 0.0))
	var rs: Node = Game.main.get_node_or_null("RouteSkirmish") if Game.main else null
	if rs and zr.size.x > 0.0 and not (rs.get("active") as Dictionary).is_empty() and b in (rs.active.bots as Array):
		return float(rs.active.spot.get("y", b.global_position.y))
	if b.get("flier") == true:
		var q := PhysicsRayQueryParameters3D.create(b.global_position, b.global_position - Vector3(0, 40, 0)); q.collision_mask = 1; q.exclude = [b.get_rid()]
		var h := b.get_world_3d().direct_space_state.intersect_ray(q)
		return h.position.y if not h.is_empty() else NAN
	return b.global_position.y if b.is_on_floor() else NAN

func _check(b: CharacterBody3D, e: Dictionary, step: float, pl: Node3D) -> void:
	var p := b.global_position
	var home: float = e.home
	var c: Vector3 = b.center() if b.has_method("center") else p + Vector3(0, 0.5, 0)
	var inside := _solid(c, [b.get_rid()])
	var fly: bool = b.get("flier") == true
	if fly:
		e.ins = e.ins + step if inside else 0.0
		e.und = e.und + step if p.y < home - 1.5 else 0.0
		if not inside and p.y > home + 1.0: e.good = p
		if e.ins >= FLY_INSIDE_T: _put_back(b, e, pl, "inside", true)
		elif e.und >= FLY_UNDER_T: _put_back(b, e, pl, "under", true)
		return
	var on_f := b.is_on_floor()
	if on_f and not inside and absf(p.y - home) < 1.2: e.good = p
	# fell: well under its floor and still going
	if not on_f and p.y < home - FELL:
		if float(b.get("knocked_t")) > 0.0 and b.get("ledge_pos") != Vector3.INF and not _args.has("--no-hit-react"): return   # hit_react's ledge fall scores it
		if _now() - float(b.get_meta(&"fo345_hit", -99.0)) < HIT_T:
			_kill(b, e); return
		_put_back(b, e, pl, "fell", true); return
	# inside a solid
	e.ins = e.ins + step if inside else 0.0
	if e.ins >= INSIDE_T: _put_back(b, e, pl, "inside", true); return
	# on the wrong level, with Vesk on the fight floor (a fight that spreads over raised decks follows him up there)
	# (a fight that spreads over raised decks has bots follow him up there: never while Vesk is on its level; his jumps and its
	# hops neither count nor reset)
	var vy := pl.global_position.y
	if absf(p.y - vy) < LEVEL - 0.5 or (on_f and absf(p.y - home) < 1.2): e.lv = 0.0
	elif on_f and absf(p.y - home) > LEVEL and absf(p.y - vy) > LEVEL:
		e.lv += step
		if e.lv >= LEVEL_CAP or (e.lv >= LEVEL_T and not _seen(b, pl)): _put_back(b, e, pl, "level", e.lv >= LEVEL_CAP)

## Vesk's hit sent it over: his kill, sprockets where it went over (as hit_react's ledge fall).
func _kill(b: CharacterBody3D, e: Dictionary) -> void:
	var at: Vector3 = e.good if e.good != Vector3.INF else b.global_position
	if b.combat and int(b.nuts) > 0:
		b.combat.drop_nuts(at + Vector3(0, 0.6, 0), b.nuts); b.nuts = 0
	b.set("death_mode", "pop")
	kills += 1
	if log_on: print("[falloff345] %s knocked off by Vesk at %s: his kill, sprockets at the edge" % [b.kind(), at.snapped(Vector3(0.1, 0.1, 0.1))])
	b.die()

func _put_back(b: CharacterBody3D, e: Dictionary, pl: Node3D, why: String, force: bool) -> void:
	var q := _spot(b, e, pl, force)
	if q == Vector3.INF: return
	var from := b.global_position
	if b.get("flier") == true: q += Vector3(0, randf_range(3.5, 5.0), 0)
	b.global_position = q + Vector3(0, 0.3, 0)
	b.velocity = Vector3.ZERO
	for k in ["knocked_t", "tumble", "wall_t", "slide_t"]: if k in b: b.set(k, 0.0)
	if "ledge_pos" in b: b.ledge_pos = Vector3.INF
	if b.has_meta("hr_fell"): b.remove_meta("hr_fell")
	e.lv = 0.0; e.ins = 0.0; e.und = 0.0
	puts += 1
	FX.puff(q + Vector3(0, 0.1, 0), Color(1, 0.75, 0.7))
	if log_on: print("[falloff345] %s %s at %s: back in at %s (%.1f m from vesk)" % [b.kind(), why, from.snapped(Vector3(0.1, 0.1, 0.1)), q.snapped(Vector3(0.1, 0.1, 0.1)), q.distance_to(pl.global_position)])

## A floor-checked open spot on its fight floor in its zone, 6-16 m from Vesk, out of view if there is one (`force`: in view
## will do when none is). INF when there is none yet.
func _spot(b: CharacterBody3D, e: Dictionary, pl: Node3D, force: bool) -> Vector3:
	var home: float = e.home
	var zr: Rect2 = b.get("zone") if b.get("zone") is Rect2 and (b.get("zone") as Rect2).size.x > 0.0 else Rect2()
	if zr.size.x <= 0.0:
		var g: Vector3 = e.good if e.good != Vector3.INF else pl.global_position
		zr = Rect2(g.x - 10, g.z - 10, 20, 20)
	var inner := zr.grow(-1.5) if zr.size.x > 4.0 and zr.size.y > 4.0 else zr
	var pp := pl.global_position
	var cam := get_viewport().get_camera_3d()
	var shown := Vector3.INF
	var ex := [b.get_rid(), pl.get_rid()]
	var tries: Array = []
	if e.good != Vector3.INF: tries.append(e.good)
	for i in 24: tries.append(Vector3(randf_range(inner.position.x, inner.end.x), home, randf_range(inner.position.y, inner.end.y)))
	for k in tries.size():
		var q: Vector3 = tries[k]
		var d := Vector2(q.x - pp.x, q.z - pp.z).length()
		if (d < 6.0 or d > 16.0) and k > 0 and k < 16: continue
		if d < (6.0 if k == 0 else 4.0): continue
		var h := _ray(Vector3(q.x, home + 7.0, q.z), Vector3(q.x, home - 1.5, q.z), ex)
		if h.is_empty() or absf(h.position.y - home) > 0.8 or h.normal.y < 0.8: continue
		q.y = h.position.y
		var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = _ball
		sq.transform = Transform3D(Basis(), q + Vector3(0, 0.8, 0)); sq.collision_mask = 1 | 4; sq.exclude = ex
		if not _space().intersect_shape(sq, 1).is_empty(): continue
		if cam and _in_view(cam, q, ex):
			if shown == Vector3.INF: shown = q
			continue
		return q
	return shown if force else Vector3.INF

func _in_view(cam: Camera3D, q: Vector3, ex: Array) -> bool:
	for up in [0.6, 1.4]:
		var p := q + Vector3(0, up, 0)
		if cam.is_position_in_frustum(p) and _ray(cam.global_position, p, ex).is_empty(): return true
	return false

func _seen(b: CharacterBody3D, pl: Node3D) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return false
	var c: Vector3 = b.center() if b.has_method("center") else b.global_position
	return cam.is_position_in_frustum(c) and _ray(cam.global_position, c, [b.get_rid(), pl.get_rid()]).is_empty()

func _ray(a: Vector3, b: Vector3, ex: Array = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; q.exclude = ex
	return _space().intersect_ray(q)

func _solid(p: Vector3, ex: Array) -> bool:
	var q := PhysicsPointQueryParameters3D.new(); q.position = p; q.collision_mask = 1; q.exclude = ex
	return not _space().intersect_point(q, 1).is_empty()
