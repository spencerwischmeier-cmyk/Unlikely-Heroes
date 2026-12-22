extends Node
## finds495 (`--no-finds495` = off): exploring pays off, and the hidden finds get a fair cue. finds495_probe.gd walks the level's
## walk graph out from the recorded routes and lists every far end a curious player reaches with what is there to find.
## Totals are unchanged: no crate, washer, page, nib or sprocket is added or taken away, and no find is moved.
##   CRATES  whole decks off the route had nothing on them (the cable station, the balloon barge, the freight approach, a junkyard
##           corner, the terrace's back corner), while crates stood in twos and threes a step apart elsewhere. One of each such
##           group moves to one of those places; its neighbour stays, so the old place still pays. Same order in crate_spots,
##           so every crate keeps its size and turn. None goes into a fight's floor.
##   FLUE    Dodger's Signal Flue line only came once Vesk stood in the flue; it now comes on the freight approach beside it
##   NOSE    a hidden find with no chalk near it (most washers) had no cue until it was on screen. When Vesk has stayed within
##           NOSE_R of one for a moment, in peace and with nothing in sight, Dodger turns and looks its way: no line, no marker, no
##           sound, and at most NOSE_MAX times a find. (Once it is seen, find442's "spotted" beat takes over.)
## Dev: `--finds495-probe=<out>`, `--finds495-shots=<dir>`, `--finds495-nose` (each find's look), `--finds495-log`.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-finds495")

const CRATES := [      # [from (as placed, final world coordinates), to]
	[Vector3(-32.0, 3.6, 87.4), Vector3(-29.6, 6.6, -42.7)],     # Sorting Works gantry (3 in a row) -> the cable station
	[Vector3(61.3, 3.0, 43.0), Vector3(57.0, 3.0, -38.8)],       # Pier A's pair -> the balloon barge
	[Vector3(-20.2, 2.4, 57.6), Vector3(3.5, 0.0, -18.0)],       # the plaza's south-west pair -> Checkpoint 7's far corner, under the flue
	[Vector3(11.4, 0.0, 133.4), Vector3(-3.4, 0.0, -39.4)],      # home yard pair -> the causeway's end on the freight approach
	[Vector3(13.2, 0.0, 119.4), Vector3(31.0, 0.0, 114.5)],      # junkyard pair -> its empty north-east corner
	[Vector3(20.2, 12.2, 22.6), Vector3(-107.5, 0.0, 48.0)],     # the arch top's pair -> the terrace's back corner
]
const FLUE_AT := Vector3(-3.0, 0.0, -25.0)
const FLUE_R := 6.0

const NOSE_R := 13.0
const STAY := 3.0
const REST := 14.0
const NOSE_MAX := 3
var log_on := OS.get_cmdline_user_args().has("--finds495-log") or OS.get_cmdline_user_args().has("--finds495-nose")
var stats := { looks = 0 }
var looked := {}               # find id -> times
var last := ""                 # the last find he looked at
var _near := ""
var _stay := 0.0
var _rest := 0.0
var _tick := 0.0
var _hold := 0.0               # s left of the look that is on
var _rq := PhysicsRayQueryParameters3D.new()

static func apply(L) -> int:
	var n := 0
	for m in CRATES:
		for i in L.crate_spots.size():
			if (L.crate_spots[i] as Vector3).distance_to(m[0]) < 0.3: L.crate_spots[i] = m[1]; n += 1; break
	var sec: Node = L.get_node_or_null("Secrets")
	if sec:
		for l in sec.lines: if l.key == "flue": l.pos = FLUE_AT; l.r = FLUE_R
	return n

func _ready() -> void:
	_rq.collision_mask = 1

func _process(dt: float) -> void:
	_rest -= dt; _tick += dt
	if _hold > 0.0: _keep(dt)
	if _tick < 0.25: return
	var step := _tick
	_tick = 0.0
	if Game.main == null or Game.player == null or Game.input_locked: return
	var col: Node = Game.main.get_node_or_null("Collectibles")
	if col == null: return
	var head: Vector3 = (Game.player as Node3D).global_position + Vector3(0, 1.5, 0)
	var best: Dictionary = {}
	var bd := NOSE_R
	for it in col.items:
		if not is_instance_valid(it.node) or int(looked.get(it.id, 0)) >= NOSE_MAX: continue
		var d := head.distance_to((it.node as Node3D).global_position)
		if d < bd: bd = d; best = it
	if best.is_empty(): _near = ""; _stay = 0.0; return
	if best.id != _near: _near = best.id; _stay = 0.0
	_stay += step
	if _stay < STAY or _rest > 0.0 or not _calm(): return
	var p: Vector3 = (best.node as Node3D).global_position
	if _in_sight(head, p): return
	var dodger: Node = Game.main.get_node_or_null("Dodger")
	var life = dodger.get("life") if dodger else null
	if life == null or not life._ok(): return
	life.poi = p; life.poi_on = true; life.hold_t = 2.4
	life.react("curious")
	_hold = 2.4; life.keep_poi = p; life.keep_t = 2.4
	_rest = REST
	looked[best.id] = int(looked.get(best.id, 0)) + 1
	last = best.id; stats.looks += 1
	if log_on: print("[finds495] look %s from %.1f m" % [best.id, bd])

## his other idle glances (dodger_life's own picks, flow432, dodger119, dodger495) come due on their own clocks and took his head in the
## middle of the hint, which was then spent without the player having seen it: he keeps it for its 2.4 s. A fight or a cutscene ends it.
func _keep(dt: float) -> void:
	_hold -= dt
	var dodger: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	var life = dodger.get("life") if dodger else null
	if life == null: _hold = 0.0; return
	if Game.input_locked or not life._ok() or preload("res://scripts/level/find290/find290.gd").fight(): _hold = 0.0; life.keep_t = 0.0

## no fight, no bot about, nobody talking, no cutscene
func _calm() -> bool:
	if preload("res://scripts/level/find290/find290.gd").fight() or Snd.talking() or not Snd.voice_queue.is_empty(): return false
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	if cs != null and str(cs.get("playing")) != "": return false
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b.get("dead") != true and (b as Node3D).global_position.distance_to(Game.player.global_position) < 30.0: return false
	return true

## on screen through a clear line: he sees it himself
func _in_sight(head: Vector3, p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.is_position_in_frustum(p): return false
	return _clear(cam.global_position, p) and _clear(head, p)

func _clear(a: Vector3, b: Vector3) -> bool:
	_rq.from = a; _rq.to = b - (b - a).normalized() * 0.5
	_rq.exclude = [(Game.player as CollisionObject3D).get_rid()]
	return Game.player.get_world_3d().direct_space_state.intersect_ray(_rq).is_empty()
