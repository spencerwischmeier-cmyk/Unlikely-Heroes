extends Node
## place310 (H112, 2026-12-12): placed pickups that sat inside or behind things (place310_probe.gd: inside a mesh, how deep its
## spinning, bobbing ball reaches into drawn geometry, sight lines, collision clip, nearby movers over 20 s). Every fix is a small
## nudge of the pickup's own placement (never the scenery, never a sign), on the same route, so finds247's route cases, the
## Ping trail and prog288's counters keep working (finds are saved by id, not by spot).
##   yard_w2 washer      sat between the two caged dock bots in the last holding-pen cage, 0.4 m into both: 1 m toward the
##                       cage's front bars (still inside the cage, nearer the door that lifts on release)
##   docks sprockets     the depot trail beside the dock bot's loop: the looping bot drove through three of them and one sat
##                       in the parked bot; they step off its path (0.6-0.8 m)
##   mast ring sprockets the maintenance ring round the tower: their spin reached into the tower's corner posts; 0.35 m out
##   gardens sprocket    in a bed's leaves (only its top showed): 0.3 m up
##   crate / rail        a docks sprocket in a crate stack, a terrace sprocket in a railing post: each takes the nearest spot
##                       clear of game collision (sideways, at most 0.9 m). FREE also takes "cache" entries (Secrets caches);
##                       none is listed: the sign-slide cache's 0.26 m touch with a scrapline suitcase is left, as moving it
##                       sideways would take it out from under the sign the slide is for.
## `--no-place310` leaves it all out.
const Device := preload("res://scripts/device.gd")
const SPOTS := {   # L.pickup_spots, moved at build time
	"washer:yard_w2": Vector3(-1.0, 0.0, 0.0),
}
## [host, world spot (as placed), step]
const STEPS := [
	["DocksAnim", Vector3(100.5, 1.1, 31.0), Vector3(-0.8, 0, 0)],
	["DocksAnim", Vector3(100.5, 1.0, 34.5), Vector3(-0.8, 0, 0)],
	["DocksAnim", Vector3(100.5, 0.9, 38.0), Vector3(-0.8, 0, 0)],
	["DocksAnim", Vector3(96.0, 1.1, 30.0), Vector3(0, 0, 0.6)],
	["MastFX", Vector3(18.4, 17.0, -50.6), Vector3(-0.2, 0, -0.29)],    # radial from the tower (20, -48)
	["MastFX", Vector3(20.0, 17.1, -50.6), Vector3(0, 0, -0.35)],
	["MastFX", Vector3(21.6, 16.9, -50.6), Vector3(0.2, 0, -0.29)],
	["MastFX", Vector3(22.6, 16.8, -48.0), Vector3(0.35, 0, 0)],
	["GardenLife", Vector3(-53.0, 9.8, -24.5), Vector3(0, 0.3, 0)],
]
## [host or "cache", world spot]: the nearest spot clear of game collision
const FREE := [
	["DocksAnim", Vector3(105.0, 0.9, 39.5)],
	["TerraceLife", Vector3(-109.0, 4.4, 16.2)],
]
const NEAR := 0.5

var L: Node
var _frames := 0
var log_on := OS.get_cmdline_user_args().has("--place310-log")
var moved: Array = []

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-place310")

static func build(L) -> void:
	for s in L.pickup_spots:
		var k := "%s:%s" % [s.kind, s.id]
		if SPOTS.has(k): s.pos = (s.pos as Vector3) + SPOTS[k]
	var n := new(); n.name = "Place310"; L.add_child(n)

func _ready() -> void:
	L = get_parent()

func _physics_process(_dt: float) -> void:
	_frames += 1
	if O952.ON and _frames > 24 and _frames < 40:      # o952: one area looked up a tick, ready for 40
		var all: Array = (STEPS + FREE).map(func(e): return "Secrets" if e[0] == "cache" else e[0])
		var names := {}
		for n in all: names[n] = true
		if _frames - 25 < names.size(): O952.child(L, names.keys()[_frames - 25], _hosts)
	if _frames < 40: return   # the life passes and the Secrets node have placed theirs; collision is in the space
	set_physics_process(false)
	for e in STEPS: _step(e[0], e[1], e[2])
	for e in FREE: _free(e[0], e[1])
	_hosts.clear()
	if log_on: print("[place310] moved %d: %s" % [moved.size(), moved])

const O952 := preload("res://scripts/level/o952/o952.gd")
var _hosts := {}      # area name -> its node (all used in one tick)
func _entries(host: String) -> Array:
	var out: Array = []
	if host == "cache":
		var sec: Node = O952.child(L, "Secrets", _hosts)
		if sec and "caches" in sec:
			for c in sec.caches: out.append([c, c.node, "pos"])
		return out
	var h: Node = O952.child(L, host, _hosts)
	if h == null or not ("sprockets" in h): return out
	for s in h.sprockets:
		var nd = s.get("node", s.get("n"))
		if is_instance_valid(nd) and nd is Node3D: out.append([s, nd, "pos"])
	return out

func _find(host: String, at: Vector3) -> Array:
	for e in _entries(host):
		var nd: Node3D = e[1]
		if nd.global_position.distance_to(at) < NEAR or (host == "cache" and Vector2(nd.global_position.x - at.x, nd.global_position.z - at.z).length() < NEAR): return e
	return []

func _move(e: Array, step: Vector3) -> void:
	var s: Dictionary = e[0]; var nd: Node3D = e[1]
	var par := nd.get_parent() as Node3D
	var ls := par.global_transform.basis.inverse() * step if par else step
	nd.position += ls
	if s.has("pos"): s.pos = (s.pos as Vector3) + (step if s.has("lid") else ls)   # caches keep a world pos, sprockets a local one
	moved.append("%s %s" % [nd.name, step])

func _step(host: String, at: Vector3, step: Vector3) -> void:
	var e := _find(host, at)
	if not e.is_empty(): _move(e, step)

func _free(host: String, at: Vector3) -> void:
	var e := _find(host, at)
	if e.is_empty(): return
	var nd: Node3D = e[1]
	var space := (L as Node3D).get_world_3d().direct_space_state
	var c := nd.global_position + (Vector3(0, 0.4, 0) if host == "cache" else Vector3.ZERO)
	var r := 0.5 if host == "cache" else 0.42
	if not _hits(space, c, r): return
	for k in range(1, 7):
		var d := 0.15 * k
		for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0.7, 0, 0.7), Vector3(-0.7, 0, 0.7), Vector3(0.7, 0, -0.7), Vector3(-0.7, 0, -0.7)]:
			if not _hits(space, c + dir * d, r):
				_move(e, dir * d); return

func _hits(space: PhysicsDirectSpaceState3D, p: Vector3, r: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new(); sh.radius = r
	q.shape = sh; q.transform = Transform3D(Basis.IDENTITY, p); q.collide_with_areas = false
	for h in space.intersect_shape(q, 8):
		if h.collider is StaticBody3D: return true
	return false
