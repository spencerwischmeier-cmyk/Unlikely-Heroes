extends Node
## reach418 (H218, `--no-reach418` = off): every pickup, washer and find in level 1 can be reached, is seen from the route and
## lets Vesk back out (reach418_probe.gd; logs in /mnt/project-files/manager/reach418/report.md).
##   SPOTS   small moves of placed finds (Game.level.pickup_spots), applied at build time before the collectibles are placed;
##           the id is the save key, so the totals and a save that already holds a find are unchanged.
##   DROPS   a repair cell or ammo canister a bot drops comes to rest where Vesk can get it. Drops only fall (one ray down), so
##           one could slide into a prop's base, roll off a deck's edge to the level below, or land on a roof with no way up
##           (a hornet shot over a stall). When one first comes to rest inside solid level collision, under something with no
##           room to stand over it, or with no floor Vesk fits on within 2.5 m, it is set down on the nearest open floor at its
##           own level; 2 m+ below the floor it was dropped over and 2.5 m+ below Vesk's, or 3.8 m+ up over Vesk's floor, with
##           no way there from Vesk in the Ping's walk graph (or no graph yet), on the nearest open floor at Vesk's level (within 6 m). One falling off the
##           island with nothing under it is caught the same way before it is lost.
##           Sprockets are left as they are: they fly in to Vesk after 2.2 s from anywhere (they get there through anything).
const SPOTS := {}
const P461 := preload("res://scripts/level/pick461/pick461.gd")
## GLINT   laid sprockets in side pockets (the depot's back rooms, the terrace's chime perch / wash nook / loft stairs / tea house
##         roof, the gardens' upper beds) that the route never shows and that 3 or fewer of 12 walk-ups see (reach418_probe.gd's
##         HIDDEN): each gets the washers' own sparkle (collectibles.gd's soft gold motes, fewer and smaller) so the pocket
##         catches the eye once he is in it: it only sparkles with Vesk within 10 m (never a marker across the zone).
##         [host, world spot as placed]; matched to the nearest sprocket within 0.6 m. Not on phones.
const GLINT := [
	["DocksAnim", Vector3(111.5, 8.9, 35.8)],   # DocksAnim_19 near 2
	["MastFX", Vector3(18.1, 18.5, -41.6)],   # MastFX_ledge4b near 0
	["DocksAnim", Vector3(107.5, 8.1, 35.8)],   # DocksAnim_17 near 3
	["DocksAnim", Vector3(111.5, 8.9, 35.8)],   # DocksAnim_19 near 2
	["DocksAnim", Vector3(99.7, 1.0, 31.0)],   # DocksAnim_24 near 3
	["DocksAnim", Vector3(105.8, 1.0, 39.5)],   # DocksAnim_27 near 3
	["DocksAnim", Vector3(97.0, 2.1, 55.5)],   # DocksAnim_30 near 3
	["DocksAnim", Vector3(98.5, 2.1, 55.5)],   # DocksAnim_31 near 3
	["DocksAnim", Vector3(101.5, 2.1, 55.5)],   # DocksAnim_33 near 3
	["DocksAnim", Vector3(135.5, 5.9, 23.5)],   # DocksAnim_34 near 3
	["DocksAnim", Vector3(138.2, 5.9, 23.5)],   # DocksAnim_36 near 3
	["DocksAnim", Vector3(79.9, 4.2, 3.5)],   # DocksAnim_52 near 2
	["DocksAnim", Vector3(81.3, 4.5, 1.8)],   # DocksAnim_53 near 2
	["TerraceLife", Vector3(-121.7, 13.5, 23.5)],   # TerraceLife_0 near 2
	["TerraceLife", Vector3(-122.3, 13.6, 24.5)],   # TerraceLife_1 near 2
	["TerraceLife", Vector3(-123.7, 13.6, 24.5)],   # TerraceLife_2 near 2
	["TerraceLife", Vector3(-124.3, 13.6, 23.5)],   # TerraceLife_3 near 3
	["TerraceLife", Vector3(-89.5, -2.4, 58.2)],   # TerraceLife_12 near 2
	["TerraceLife", Vector3(-87.5, -2.4, 58.2)],   # TerraceLife_13 near 1
	["TerraceLife", Vector3(-85.5, -2.4, 58.2)],   # TerraceLife_14 near 3
	["TerraceLife", Vector3(-83.5, -2.2, 58.2)],   # TerraceLife_15 near 2
	["TerraceLife", Vector3(-109.0, 4.5, 14.8)],   # TerraceLife_16 near 2
	["TerraceLife", Vector3(-109.0, 4.6, 15.8)],   # TerraceLife_17 near 2
	["TerraceLife", Vector3(-109.2, 0.9, 32.6)],   # TerraceLife_18 near 1
	["TerraceLife", Vector3(-100.8, 10.5, 19.5)],   # TerraceLife_19 near 2
	["TerraceLife", Vector3(-102.0, 10.4, 19.7)],   # TerraceLife_20 near 2
	["TerraceLife", Vector3(-101.0, 10.5, 18.3)],   # TerraceLife_22 near 2
	["GardenLife", Vector3(-85.6, 11.7, -43.0)],   # GardenLife_10 near 2
	["GardenLife", Vector3(-89.0, 13.6, -47.9)],   # GardenLife_11 near 1
	["GardenLife", Vector3(-94.8, 15.6, -46.3)],   # GardenLife_12 near 1
	["GardenLife", Vector3(-95.3, 17.6, -40.4)],   # GardenLife_13 near 3
	["GardenLife", Vector3(-82.3, 19.0, -36.5)],   # GardenLife_14 near 2
	["GardenLife", Vector3(-78.0, 17.9, -32.5)],   # GardenLife_15 near 1
	["GardenLife", Vector3(-74.1, 16.7, -28.1)],   # GardenLife_16 near 0
	["GardenLife", Vector3(-91.0, 19.7, -50.4)],   # GardenLife_25 near 2
	["GardenLife", Vector3(-91.0, 19.9, -52.6)],   # GardenLife_26 near 2
	["GardenLife", Vector3(-91.0, 19.9, -54.8)],   # GardenLife_27 near 2
]
## STEPS   laid sprockets right at the lip of a perch with a lethal drop (reach418_probe.gd RISK: 4-6 of 12 bearings 1 m out are
##         sky): the P2 storm perch's four (a 1.2 m square round the perch's middle) close in 0.5 m to the middle, and the
##         helix's top one steps 0.75 m in off the edge, so a grab no longer means standing on the lip. Still on the same perch,
##         still a risky perch: only the last step to the edge is gone. [host, world spot (as placed), step]
const STEPS := [
	["MastFX", Vector3(56.1, 25.3, -72.7), Vector3(0.35, 0, 0.35)],
	["MastFX", Vector3(57.3, 25.4, -72.7), Vector3(-0.35, 0, 0.35)],
	["MastFX", Vector3(56.1, 25.3, -71.5), Vector3(0.35, 0, -0.35)],
	["MastFX", Vector3(57.3, 25.4, -71.5), Vector3(-0.35, 0, -0.35)],
	["MastFX", Vector3(29.2, 29.1, -56.1), Vector3(-0.29, 0, -0.69)],
]
const Device := preload("res://scripts/device.gd")
const C94 := preload("res://scripts/level/card94/card94.gd")
static var _gmat: StandardMaterial3D
static var _gmesh: QuadMesh
var glints := 0
const GLINT_NEAR := 10.0     # the sparkle shows only with Vesk this close (a find stays a find, not a trail across the zone)
var _glint_nodes: Array = []
var _gt := 0.0

static func apply(L) -> int:
	var n := 0
	for s in L.pickup_spots:
		var k := "%s:%s" % [s.kind, s.id]
		if SPOTS.has(k): s.pos = (s.pos as Vector3) + SPOTS[k]; n += 1
	return n

var moved := 0
var checked := 0
var _ex: Array[RID] = []
var _cap := CapsuleShape3D.new()
var _ball := SphereShape3D.new()

func _ready() -> void:
	process_physics_priority = 150     # after combat has moved the drops this tick
	_cap.radius = 0.4; _cap.height = 1.6
	_ball.radius = 0.06
	if not Device.phone(): get_tree().create_timer(1.0).timeout.connect(_glints)   # (the hosts lay their sprockets during the build)

func _process(dt: float) -> void:
	_gt -= dt
	if _gt > 0.0 or _glint_nodes.is_empty() or Game.player == null: return
	_gt = 0.25
	var pp: Vector3 = (Game.player as Node3D).global_position
	for i in range(_glint_nodes.size() - 1, -1, -1):
		var g = _glint_nodes[i]
		if not is_instance_valid(g): _glint_nodes.remove_at(i); continue
		var near: bool = (g as Node3D).global_position.distance_to(pp) < GLINT_NEAR
		if (g as CPUParticles3D).emitting != near: (g as CPUParticles3D).emitting = near

func _glints() -> void:
	var L: Node = get_parent()
	var hosts := {}
	for g in GLINT:
		if not hosts.has(g[0]): hosts[g[0]] = L.find_child(g[0], true, false)
		var h: Node = hosts[g[0]]
		if h == null or not ("sprockets" in h): continue
		var best: Node3D = null; var bd := 0.6
		for sp in h.sprockets:
			var n = sp.get("node", sp.get("n"))
			if not is_instance_valid(n) or not (n is Node3D): continue
			var d: float = (n as Node3D).global_position.distance_to(g[1])
			if d < bd: bd = d; best = n
		if best == null or best.has_node("Glint418"): continue
		var spk := _sparkle(); best.add_child(spk); _glint_nodes.append(spk); glints += 1
	if OS.get_cmdline_user_args().has("--reach418-debug"): print("[reach418] glints %d of %d" % [glints, GLINT.size()])

const O952 := preload("res://scripts/level/o952/o952.gd")
var _hosts := {}
func _steps() -> void:
	var hosts := _hosts
	for e in STEPS:
		var h: Node = O952.child(get_parent(), e[0], hosts)
		if h == null or not ("sprockets" in h): continue
		for sp in h.sprockets:
			var nd = sp.get("node", sp.get("n"))
			if not is_instance_valid(nd) or not (nd is Node3D) or (nd as Node3D).global_position.distance_to(e[1]) > 0.4: continue
			var par := (nd as Node3D).get_parent() as Node3D
			var ls: Vector3 = par.global_transform.basis.inverse() * (e[2] as Vector3) if par else e[2]
			(nd as Node3D).position += ls
			if sp.has("pos"): sp.pos = (sp.pos as Vector3) + ls
			break

## the washers' sparkle (collectibles.gd), smaller: soft gold motes drifting up round the sprocket
static func _sparkle() -> CPUParticles3D:
	if _gmat == null:
		_gmesh = QuadMesh.new(); _gmesh.size = Vector2(0.1, 0.1)
		_gmat = StandardMaterial3D.new(); _gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_gmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; _gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; _gmat.vertex_color_use_as_albedo = true
		_gmat.albedo_color = Color(2.5, 2.0, 1.0)
		if C94.on(): _gmat.albedo_texture = C94.soft()
	var sp := CPUParticles3D.new(); sp.name = "Glint418"
	sp.mesh = _gmesh; sp.material_override = _gmat
	sp.amount = 6; sp.lifetime = 1.1; sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; sp.emission_sphere_radius = 0.35
	sp.direction = Vector3.UP; sp.spread = 180; sp.initial_velocity_min = 0.1; sp.initial_velocity_max = 0.4; sp.gravity = Vector3(0, 0.4, 0)
	var cr := Curve.new(); cr.add_point(Vector2(0, 0)); cr.add_point(Vector2(0.3, 1)); cr.add_point(Vector2(1, 0)); sp.scale_amount_curve = cr
	sp.local_coords = false
	sp.emitting = false     # (on only with Vesk within GLINT_NEAR, see _process)
	return sp

var _frames := 0
func _physics_process(_dt: float) -> void:
	_frames += 1
	if O952.ON and _frames > 40 and _frames < 50 and _frames - 41 < STEPS.size(): O952.child(get_parent(), STEPS[_frames - 41][0], _hosts)      # one area looked up a tick, ready for 50
	if _frames == 50: _steps(); _hosts.clear()   # (after place310's own moves at 40)
	var cb = Game.combat
	if cb == null or Game.player == null or cb.pickups.is_empty(): return
	if _ex.is_empty(): _ex = [Game.player.get_rid()]
	var ss := (Game.player as Node3D).get_world_3d().direct_space_state
	for p in cb.pickups:
		if p.kind == "nut" or p.has("r418"): continue
		var n: Node3D = p.node
		if not is_instance_valid(n): continue
		if not p.has("r418_sf"): p.r418_sf = _floor_y(ss, n.global_position, 30.0)   # the floor it was dropped over
		var sf: float = float(p.r418_sf)
		if (p.vel as Vector3).y < -1.0 and sf > -1e8 and n.global_position.y < sf - 1.0 and _floor_y(ss, n.global_position, 40.0) < -1e8:
			# going over the edge of the island: nothing under it but sky
			var vy0 := _floor_y(ss, _vesk_at(p) + Vector3(0, 1.0, 0), 4.0)
			var to0 = _spot(ss, n.global_position, sf if vy0 < -1e8 else vy0)
			if to0 != null:
				n.global_position = (to0 as Vector3) + Vector3(0, 0.12, 0); p.vel = Vector3.ZERO
				p.r418 = "moved VOID"; moved += 1; checked += 1
			continue
		var v: Vector3 = p.vel
		var rested := float(p.t) >= 0.4 and v.length() < 1.5 and _floor_y(ss, n.global_position, 0.35) > -1e8
		# (or still not settled after 3 s and not falling, or inside a prop: its floor ray starts inside the collision and it
		# bounces about in there)
		if not rested and (float(p.t) < 3.0 or (absf(v.y) >= 3.0 and not _inside(ss, n.global_position))): continue
		p.r418 = "ok"
		checked += 1
		var at := n.global_position
		var vp := _vesk_at(p)
		var vy := _floor_y(ss, vp + Vector3(0, 1.0, 0), 4.0)
		var why := _bad(ss, at, sf, vy, vp)
		if why == "": continue
		var ref: float = vy if (why == "HIGH" or why == "EDGE") else at.y
		if ref == at.y and vy > -1e8 and at.y - vy > 3.8 and not _graph_ok(vp, at): ref = vy   # (in a prop up on a roof: down at Vesk's level)
		if ref < -1e8: ref = at.y
		var to = _spot(ss, at, ref, 6.0, P461.top(why))
		if to == null: p.r418 = "no spot (%s)" % why; continue
		n.global_position = (to as Vector3) + Vector3(0, 0.12, 0); p.vel = Vector3.ZERO
		p.r418 = "moved %s %.1fm" % [why, at.distance_to(to)]
		moved += 1

## why a resting drop cannot be had where it is ("" = fine)
func _inside(ss: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _ball; q.transform = Transform3D(Basis(), at + Vector3(0, 0.08, 0)); q.collision_mask = 1; q.exclude = _ex
	return not ss.intersect_shape(q, 1).is_empty()

func _bad(ss: PhysicsDirectSpaceState3D, at: Vector3, sf: float, vy: float, vp: Vector3) -> String:
	if _inside(ss, at): return "INSIDE"
	var up := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.15, 0), at + Vector3(0, 1.7, 0)); up.collision_mask = 1; up.exclude = _ex
	if not ss.intersect_ray(up).is_empty(): return "UNDER"
	# off the deck it was dropped over, below Vesk's level too, and no way down there from Vesk
	if sf > -1e8 and vy > -1e8 and sf - at.y > 2.0 and vy - at.y > 2.5 and not _graph_ok(vp, at): return "EDGE"
	if vy > -1e8 and at.y - vy > 3.8 and not _graph_ok(vp, at): return "HIGH"
	if _spot(ss, at, at.y, 2.5) == null: return "NOSTAND"
	return ""

## where Vesk stands (the guard puts a drop back at his level); the drop sweep gives it as r418_ref (he is parked elsewhere)
func _vesk_at(p: Dictionary) -> Vector3:
	if p.has("r418_ref"): return p.r418_ref
	return (Game.player as Node3D).global_position

## the floor under p within `down` m (-1e9: none)
func _floor_y(ss: PhysicsDirectSpaceState3D, p: Vector3, down: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.25, 0), p - Vector3(0, down, 0)); q.collision_mask = 1; q.exclude = _ex
	var h := ss.intersect_ray(q)
	return (h.position as Vector3).y if not h.is_empty() else -1e9

## the nearest open floor to `at` (xz) at about height y: Vesk fits standing on it, nothing over it, not inside anything
## (top: highest floor over y that counts, pick461: an UNDER drop is not set up on what it was under)
func _spot(ss: PhysicsDirectSpaceState3D, at: Vector3, y: float, rmax := 6.0, top := INF) -> Variant:
	var r := 0.0
	while r <= rmax + 0.01:
		var nk := 1 if r == 0.0 else int(maxf(8.0, r * 6.0))
		for k in nk:
			var a := TAU * k / nk
			var c := Vector3(at.x + sin(a) * r, y, at.z + cos(a) * r)
			var rq := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.2, 0), c - Vector3(0, 1.2, 0)); rq.collision_mask = 1; rq.exclude = _ex
			var h := ss.intersect_ray(rq)
			if h.is_empty() or (h.normal as Vector3).y < 0.7: continue
			var fp: Vector3 = h.position
			if fp.y - y > top: continue
			var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = _cap; sq.transform = Transform3D(Basis(), fp + Vector3(0, 0.95, 0)); sq.collision_mask = 1; sq.exclude = _ex
			if not ss.intersect_shape(sq, 1).is_empty(): continue
			return fp
		r += 0.5
	return null

## the Ping's walk graph (ping273) has a way from the floor at `from` up to the surface at `to` (true when there is no graph)
func _graph_ok(from: Vector3, to: Vector3) -> bool:
	var g: Node = preload("res://scripts/level/ping273/ping273.gd").inst
	if g == null or not g.get("ready_"): return false
	if int(g.get("_task")) >= 0: return false   # a Ping search may be running on its worker thread (it shares the search arrays)
	var b: int = g.call("node_near", to, 1, 1.0, 1.0)
	if b < 0: return false
	var a: int = g.call("node_near", from, 3, 2.0, 2.0)
	if a < 0: return true
	var path: PackedInt32Array = g.call("find_path", a, b, 20000, true)
	return path.size() > 0 and not bool(g.get("partial"))
