extends RefCounted
## l1065 (PC, `--no-l1065` = off): townsfolk right after an area is freed.
##   KID HOME   the child who runs after Vesk goes home the way it came and then round its loop. It ran straight back to where the
##              loop was by then, through the plaza fountain in the middle of it. And it first stands where nobody looks: l949
##              asked for the middle and four points of its loop, and it could appear in plain view between them.
##   QUEUE      evacuees from the causeway joined the shuttle queue on the docks, though no floor leads there from it: their path
##              ended at the causeway's edge, there they counted as in the queue, and slid to their place in it over 80 m of
##              open air, crates and railings. Only somebody who can walk to the queue joins it; the others stay about home.
##   GONE       people with no way out of a coming fight were taken away in plain view, 1 to 8 m from Vesk. They keep their
##              heads down until nobody looks. New evacuees don't appear in view either.
##   FIRST      workers who come back once their area is freed (life70, life102) showed up in the same frame, 4 to 5 m from Vesk
##              at the foot of the mast. They wait until nobody looks, WAIT s at most.
##   TIP        the citizen with a tip who tries again (o742) is moved near Vesk; that spot is out of sight now, like a new one's.
##   SPOTS      two talkers sent out of a fight could get the same clear spot and stood inside each other.

const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l1065") and Device.tier() == "pc"

const L949 := preload("res://scripts/level/l949/l949.gd")
const L916 := preload("res://scripts/level/l916/l916.gd")
const APART := 1.2       # m between two people at their clear spots
const AT_SLOT := 4.0     # m from their place in the queue: near enough to stand in it
const WAIT := 40.0       # s
const NEAR := 38.0       # m: further off nobody would notice
const CRUMB := 0.8       # m between two points of the way out

## the way out, one point every CRUMB metres (`pos` in the loop's own space)
static func out(kid: Dictionary, pos: Vector3) -> void:
	var way: Array = kid.get_or_add("way", [])
	if way.is_empty() or (way[-1] as Vector3).distance_to(pos) > CRUMB: way.append(pos)

## where to run to next on the way home: back along the way out, then round the loop to `home`
static func back(kid: Dictionary, cur: Vector3, home: Vector3) -> Vector3:
	var way: Array = kid.get("way", [])
	while not way.is_empty() and Vector2(way[-1].x - cur.x, way[-1].z - cur.z).length() < 0.3: way.pop_back()
	if not way.is_empty(): return way[-1]
	var rad := Vector2(home.x, home.z).length()
	var a := atan2(cur.z, cur.x)
	var left := angle_difference(a, atan2(home.z, home.x))
	if absf(left) * rad < 1.5: return home
	if not kid.has("turn"): kid.turn = signf(left)          # one way round, also when home runs past the far side
	a += float(kid.turn) * 1.2 / rad
	return Vector3(cos(a) * rad, 0.0, sin(a) * rad)

## life._b_kids: the start angle of a child's loop round `c`, out of sight if there is one
static func start(c: Vector3, rad: float, a: float) -> float:
	if not ON: return a
	for i in 16:
		var b := a + TAU * i / 16.0
		if not L949.seen(c + Vector3(cos(b), 0, sin(b)) * rad): return b
	return a

## crowd._go, crowd._respawn: does floor lead from here to the shuttle queue? (yes while the walk grid isn't final: not known)
static func to_queue(c, ly: Dictionary, from: Vector2i, slot: int) -> bool:
	if not ON: return true
	var a := L916.piece(ly, from)
	var b := L916.piece(ly, c._nearest_walk(ly, c.queue_slots[slot]))
	return a == 0 or b == 0 or a == b

## crowd._follow: the path of an evacuee ended; is that at the queue?
static func at_slot(c, p: Dictionary) -> bool:
	return not ON or (p.pos as Vector3).distance_to(c.queue_slots[p.slot]) < AT_SLOT

## may somebody be taken away, or put, here now?
static func unseen(at: Vector3) -> bool:
	return not ON or not L949.seen(at)

## life70: may this worker, in an area just freed, be shown for the first time? (at once after a load)
static func first(it: Dictionary, at: Vector3) -> bool:
	if not ON or Time.get_ticks_msec() - _loaded() < 20000: return true
	var now := Time.get_ticks_msec()
	if not it.has("l1065_t"): it.l1065_t = now
	if now < int(it.get("l1065_n", 0)): return false      # four looks a second
	it.l1065_n = now + 250
	return now - int(it.l1065_t) > WAIT * 1000.0 or at.distance_to((Game.player as Node3D).global_position) > NEAR or not L949.seen(at)

static var _level := 0
static var _since := 0
static func _loaded() -> int:
	var id := Game.level.get_instance_id() if Game.level else 0
	if id != _level: _level = id; _since = Time.get_ticks_msec()
	return _since

## crowd123._escape: is this clear spot, or the way to it, already somebody's?
static func spot_free(leavers: Array, q: Vector3) -> bool:
	if not ON: return true
	for e in leavers:
		if e.to != Vector3.INF and Vector2(e.to.x - q.x, e.to.z - q.z).length() < APART: return false
	return true
