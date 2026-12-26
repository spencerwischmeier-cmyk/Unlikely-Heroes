extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## late197 (2026-12-10): open edges on the late-zone decks (Cargo Docks piers on the way to the Wind Turbines and the
## cargo lift, the Signal Mast's cableway station / terminal, gallery, landing, Relay Pylon, pylon top and dish deck).
## A plain run (no jump) off these decks went into the clouds in the geo probe (`--geo-probe --gp-islands
## --gp-move=run`): the pylon top 13 of 32 runs, the Pier C lift stop 7 of 16, the mast landing 5, Pier B 3, Pier C 2,
## the cableway station and terminal 4. Railings (rails31's guards) only cover edges that have a railing; these had none.
## Here, once the level is up, every edge of those decks is walked in 0.5 m steps: where there is deck inside, no
## floor within 4 m below just outside, nothing standing on the edge (a railing, wall or prop) and no way on from it
## (a swing hook, a grind rail, a lift or platform stop, a bounce pad, or another deck close by), an invisible guard
## goes up: a 3 m collider on rails31's ZONE_LAYER (only Vesk collides with it), and it is handed to rails31 so a bump
## shows the railings' cyan shimmer. Drops onto a floor under 4 m down (the gallery's east edge onto the landing)
## stay open. `--no-late197` turns it off; `--late197-log` prints every segment it guards and every edge it skips (why).
const ISLANDS := ["pier_a", "pier_b", "pier_c", "mast_cable_station", "mast_terminal", "gallery",
	"mast_landing", "mast_pylon", "mast_pylon_top", "dish_deck"]
const ZONE_LAYER := 1 << 10      # rails31.ZONE_LAYER
const TOP := 3.0
const CURB := 1.1       # by a swing hook: a run off is stopped, a jump to the hook goes over
const STEP := 0.5
const MIN_SEG := 0.75
const DROP := 6.0      # a drop onto a floor this far down stays open (gallery -> landing is 5 m)
const HOOK_R := 7.0
const RAIL_R := 1.7    # grind-rail mouths stay open (edges28 cut them to 2.8 m)
const LIFTS := ["cargo_lift"]   # (the Relay Pylon lift had walls too: they slowed the pylon fight ~12 s in et-bot runs, and a fall off that 10 m shaft lands on the pylon deck)
const PAD_R := 4.0

static var _args := OS.get_cmdline_user_args()
static func on() -> bool: return not _args.has("--no-late197")

var log_on := _args.has("--late197-log")
var guards: Array = []
var skipped := {}
var _q := PhysicsRayQueryParameters3D.new()
var _sq := PhysicsShapeQueryParameters3D.new()
var _done := false
var _why := Vector2.INF     # --late197-why=x,z: why each edge sample within 1.6 m of there was (not) guarded

func _ready() -> void:
	for a in _args:
		if a.begins_with("--late197-why="):
			var v := a.substr(14).split_floats(","); _why = Vector2(v[0], v[1])
	_go.call_deferred()

func _go() -> void:
	while Game.level == null or Game.player == null or not Game.level.is_inside_tree():
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 3:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var L = Game.level
	var ss: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	_q.collision_mask = 1; _q.exclude = [Game.player.get_rid()]
	var root := Node3D.new(); root.name = "Late197Guards"; L.add_child(root)
	if log_on:
		for m in L.movers:
			var bd: Node3D = m.body
			var par: Node3D = bd.get_parent() as Node3D
			print("[late197] mover %s a %s b %s now %s" % [m.id, par.to_global(m.a) if par else m.a, par.to_global(m.b) if par else m.b, bd.global_position])
	var segs := 0; var metres := 0.0
	for nm in ISLANDS:
		if not L.islands.has(nm) or _args.has("--no-late197-edges"): continue
		var r: Rect2 = L.islands[nm]; var y: float = L.heights.get(nm, 0.0)
		if log_on: print("[late197] deck %s %s y %.1f" % [nm, r, y])
		# the four sides: start corner, direction along, outward normal
		var sides := [[Vector3(r.position.x, y, r.position.y), Vector3(1, 0, 0), Vector3(0, 0, -1), r.size.x],
			[Vector3(r.position.x, y, r.end.y), Vector3(1, 0, 0), Vector3(0, 0, 1), r.size.x],
			[Vector3(r.position.x, y, r.position.y), Vector3(0, 0, 1), Vector3(-1, 0, 0), r.size.y],
			[Vector3(r.end.x, y, r.position.y), Vector3(0, 0, 1), Vector3(1, 0, 0), r.size.y]]
		for s in sides:
			var a: Vector3 = s[0]; var along: Vector3 = s[1]; var nrm: Vector3 = s[2]; var len: float = s[3]
			var run: Array = []
			var kind := ""          # "" full guard, "curb" low curb
			var hi := y
			var n := int(len / STEP)
			for k in n + 1:
				var p: Vector3 = a + along * minf(k * STEP + STEP * 0.5, len - 0.05)
				var why := _open(ss, L, p, nrm, y)
				if _why.distance_to(Vector2(p.x, p.z)) < 1.6: print("[late197] why %s %s: %s (block top %.2f)" % [nm, p.snapped(Vector3.ONE * 0.1), why if why != "" else "OPEN", _block_top(ss, p, nrm, y)])
				var open := why == "" or why == "curb"
				if not open or why != kind:
					var c := _seal(root, run, nrm, y, nm, hi, kind)
					segs += c; if c > 0: metres += run.size() * STEP
					run = []; hi = y
				if open:
					kind = why
					run.append(p); hi = maxf(hi, _block_top(ss, p, nrm, y))
				elif log_on and why != "deck" and why != "floor" and why != "wall" and not why.begins_with("jump"):
					skipped[why] = skipped.get(why, 0) + 1
			var c2 := _seal(root, run, nrm, y, nm, hi, kind)
			segs += c2; if c2 > 0: metres += run.size() * STEP
	segs += preload("res://scripts/level/edge493/edge493.gd").seal(self, ss, root)   # edge493: pier_b's west edge past the perch (`--no-edge493`)
	segs += preload("res://scripts/level/health499/pier499.gd").seal(self, ss, root)   # health499: the same edge north of the perch (`--no-health499-pier`)
	for m in L.movers:
		if m.get("id") in LIFTS and is_instance_valid(m.get("body")) and not _args.has("--no-late197-lifts"): _lift_walls(m.body)
	Game.player.collision_mask |= ZONE_LAYER
	_done = true
	print("[late197] guards %d (%.0f m of open edge) on %d decks%s" % [segs, metres, ISLANDS.size(), (" skipped %s" % skipped) if log_on else ""])
	_hand_to_rails31()

## "" when the deck edge at p (outward nrm) is open into the clouds; else why not
func _open(ss: PhysicsDirectSpaceState3D, L, p: Vector3, nrm: Vector3, y: float) -> String:
	# deck inside (the rect can be bigger than the real deck at a corner)
	if not _floor(ss, p - nrm * 0.35, y, 0.6, 4.5): return "deck"
	# a floor just outside, under 4 m down (a step, a ledge, a bridge, another deck)
	for d in [0.6, 1.4]:
		if _floor(ss, p + nrm * d, y, DROP, 3.5): return "floor"
	# another deck a jump away (a perch, a hanging container, the next pier): within 3.5 m, up to 3.5 m higher
	var o2 := Vector2(p.x + nrm.x * 0.3, p.z + nrm.z * 0.3)
	for k in L.islands:
		var r: Rect2 = L.islands[k]
		var hy: float = L.heights.get(k, 0.0)
		if r.has_point(Vector2(p.x - nrm.x * 0.3, p.z - nrm.z * 0.3)): continue   # this deck
		if hy - y > 3.5 or y - hy > DROP: continue
		var dx := maxf(maxf(r.position.x - o2.x, 0.0), o2.x - r.end.x)
		var dz := maxf(maxf(r.position.y - o2.y, 0.0), o2.y - r.end.y)
		if Vector2(dx, dz).length() < 3.5: return "jump:" + str(k)
	# or any floor a jump away that is not a named deck (perches, ledges, hanging containers): a fan of rays out there
	var side := Vector3.UP.cross(nrm)
	for d in [2.2, 3.2]:
		for l in [-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0]:
			var q: Vector3 = p + nrm * d + side * l
			_q.from = Vector3(q.x, y + 3.5, q.z); _q.to = Vector3(q.x, y - DROP, q.z)
			var h := ss.intersect_ray(_q)
			if not h.is_empty() and (h.normal as Vector3).y > 0.6: return "jump"
	# something on the edge already (railing, wall, prop): a box from 0.35 m to 1.5 m up, straddling the edge
	# (on top of a crate or block that stands at the edge, if there is one: its top is a deck too)
	var st := _block_top(ss, p, nrm, y)
	var bx := BoxShape3D.new(); bx.size = Vector3(0.4, 1.1, 0.4)
	_sq.shape = bx; _sq.collision_mask = 1 | ZONE_LAYER | (1 << 9); _sq.exclude = [Game.player.get_rid()]
	for off in [0.0, -0.25]:
		_sq.transform = Transform3D(Basis(), Vector3(p.x, st, p.z) + nrm * off + Vector3(0, 0.95, 0))
		if not ss.intersect_shape(_sq, 1).is_empty(): return "wall"
	var p2 := Vector2(p.x, p.z)
	if hook_edge(L, p, nrm): return "curb"
	for rl in L.rails:
		var c: Curve3D = rl.get("curve")
		var path: Node3D = rl.get("path")
		if c == null: continue
		var xf: Transform3D = path.global_transform if path and path.is_inside_tree() else Transform3D()
		for q in c.get_baked_points():
			var w: Vector3 = xf * q
			if absf(w.y - y) < 4.0 and Vector2(w.x, w.z).distance_to(p2) < RAIL_R: return "rail@%s" % w.snapped(Vector3.ONE)
	for m in L.movers:
		var bd: Node3D = F1167.here(m.get("body"))
		if bd == null or not is_instance_valid(bd): continue
		var par := bd.get_parent() as Node3D
		var half := _half(bd)
		for k in ["a", "b"]:
			var v: Vector3 = par.to_global(m[k]) if par else m[k]
			# a platform stop against this edge: its footprint, 0.6 m wider, keeps the edge open
			if absf(v.y - y) < 3.0 and absf(p.x - v.x) < half.x + 0.6 and absf(p.z - v.z) < half.z + 0.6: return "mover:%s" % m.get("id")
	for bo in L.bouncers:
		var v = bo.get("pos")
		if v is Vector3 and Vector2(v.x, v.z).distance_to(p2) < PAD_R: return "pad"
	return ""

## a hook out past this edge (or over it) is a swing that leaves from here; one behind the deck is not. Such an edge gets a
## CURB, not a full guard (a run off is stopped, a jump to the hook goes over). Also used by falls192's guards (swing503), which
## pass `reach` (only a hook Vesk can take from the edge counts) and `out` (how far out past the edge line the hook must hang);
## late197's own walk passes neither, so its curbs are as they were.
static func hook_edge(L, p: Vector3, nrm: Vector3, reach := INF, out := -0.5) -> bool:
	var p2 := Vector2(p.x, p.z)
	for h in L.hooks:
		if not is_instance_valid(h): continue
		var hp: Vector3 = h.global_position
		if hp.distance_to(p + Vector3(0, 1.2, 0)) > reach: continue
		if Vector2(hp.x, hp.z).distance_to(p2) < HOOK_R and (hp - p).dot(nrm) > out: return true
	return false

static func _half(bd: Node3D) -> Vector3:
	for c in bd.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D: return ((c as CollisionShape3D).shape as BoxShape3D).size * 0.5
	return Vector3(2.25, 0.3, 2.25)

func _floor(ss: PhysicsDirectSpaceState3D, at: Vector3, y: float, down: float, up := 0.6) -> bool:
	_q.from = Vector3(at.x, y + up, at.z); _q.to = Vector3(at.x, y - down, at.z)
	var h := ss.intersect_ray(_q)
	return not h.is_empty() and (h.normal as Vector3).y > 0.6

## the highest thing Vesk could stand on just inside the edge (a crate by the edge), up to 4 m over the deck
func _top_in(ss: PhysicsDirectSpaceState3D, at: Vector3, y: float) -> float:
	_q.from = Vector3(at.x, y + 4.0, at.z); _q.to = Vector3(at.x, y - 0.5, at.z)
	var h := ss.intersect_ray(_q)
	return (h.position as Vector3).y if not h.is_empty() and (h.normal as Vector3).y > 0.6 else y

## the top of a block standing at the edge that Vesk can stand on (0.4 m deep at least: a railing's top bar is not one), else y
func _block_top(ss: PhysicsDirectSpaceState3D, p: Vector3, nrm: Vector3, y: float) -> float:
	var a := _top_in(ss, p - nrm * 0.15, y)
	if a < y + 0.3: return y
	var b := _top_in(ss, p - nrm * 0.6, y)
	return a if absf(a - b) < 0.25 else y

func _seal(root: Node3D, run: Array, nrm: Vector3, y: float, nm: String, hi := 0.0, kind := "") -> int:
	if run.size() * STEP < MIN_SEG: return 0
	var a: Vector3 = run[0]; var b: Vector3 = run[run.size() - 1]
	var along := (b - a).normalized() if b.distance_to(a) > 0.01 else Vector3.UP.cross(nrm)
	var len := a.distance_to(b) + STEP
	var g := StaticBody3D.new(); g.name = "Late197_%s" % nm
	g.collision_layer = ZONE_LAYER; g.collision_mask = 0
	g.set_meta("rails31_guard", true); g.set_meta("late197", true)
	var top := maxf(TOP, hi - y + 1.8) if kind == "" else maxf(CURB, hi - y + 1.1)   # over a crate by the edge too
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.25, top, len)
	cs.shape = bx; g.add_child(cs); root.add_child(g)
	g.global_transform = Transform3D(Basis(Vector3.UP.cross(along).normalized(), Vector3.UP, along), (a + b) * 0.5 + nrm * 0.1 + Vector3(0, top * 0.5, 0))
	guards.append([g, -nrm])
	if log_on: print("[late197] %s %s %s -> %s (%.1f m, %.1f m tall)" % ["curb" if kind == "curb" else "guard", nm, a.snapped(Vector3.ONE * 0.1), b.snapped(Vector3.ONE * 0.1), len, top])
	return 1

## rails31 shows its shimmer and hops Vesk off a guard's top for the bodies in its `edges` map: add ours once it has scanned
func _hand_to_rails31() -> void:
	var r31: Node = null
	for c in get_tree().root.find_children("*", "Node", true, false):
		if c.get_script() and str(c.get_script().resource_path).ends_with("rails31.gd"): r31 = c; break
	if r31 == null: return
	for i in 1200:
		if r31.get("level") == Game.level and (r31.get("_todo") as Array).is_empty() and float(r31.get("_wait")) <= 0.0: break
		if not is_inside_tree(): return   # quit221: the level was torn down meanwhile
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not is_inside_tree() or not is_instance_valid(r31): return
	var edges: Dictionary = r31.get("edges")
	for e in guards:
		var g: StaticBody3D = F1167.here(e[0])
		if is_instance_valid(g): edges[g.get_instance_id()] = g.global_basis.inverse() * (e[1] as Vector3)
	Game.player.collision_mask |= ZONE_LAYER

# ------------------------------------------------------------------ lift rides
## The cargo lift (the Tow Line fight rides it 80 m over the clouds): four walls round the
## platform on ZONE_LAYER, each down while there is floor right outside it (the deck it is docked against).
var lift_walls: Array = []     # [AnimatableBody3D, CollisionShape3D, outward Vector3 (local)]
var _lift_t := 0.0

func _lift_walls(bd: Node3D) -> void:
	var half := _half(bd)
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var w := AnimatableBody3D.new(); w.name = "Late197LiftWall"; w.sync_to_physics = false
		w.collision_layer = ZONE_LAYER; w.collision_mask = 0
		w.set_meta("rails31_guard", true); w.set_meta("late197", true)
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
		var along_x: bool = side.z != 0.0
		bx.size = Vector3((half.x * 2.0 + 0.5) if along_x else 0.25, TOP, 0.25 if along_x else (half.z * 2.0 + 0.5))
		cs.shape = bx; w.add_child(cs); bd.add_child(w)
		w.position = Vector3(side.x * (half.x + 0.12), half.y + TOP * 0.5, side.z * (half.z + 0.12))
		lift_walls.append([w, cs, side, half])
		guards.append([w, -side])
	if log_on: print("[late197] lift walls on ", bd.name)

func _physics_process(dt: float) -> void:
	if lift_walls.is_empty(): return
	_lift_t -= dt
	if _lift_t > 0.0: return
	_lift_t = 0.2
	var ss := get_viewport().world_3d.direct_space_state if get_viewport() and get_viewport().world_3d else null
	if ss == null: return
	for e in lift_walls:
		var w: AnimatableBody3D = F1167.here(e[0])
		if not is_instance_valid(w): continue
		var side: Vector3 = w.global_basis * (e[2] as Vector3)
		var half: Vector3 = e[3]
		var base: Vector3 = (w.get_parent() as Node3D).global_position + Vector3(0, half.y, 0)
		var ext: float = half.x if absf(side.x) > 0.5 else half.z
		var out := base + side * (ext + 0.7)
		_q.exclude = [Game.player.get_rid(), (w.get_parent() as CollisionObject3D).get_rid()] if Game.player else []
		var docked := _floor(ss, out, base.y, 1.2, 1.0)
		(e[1] as CollisionShape3D).set_deferred("disabled", docked)
