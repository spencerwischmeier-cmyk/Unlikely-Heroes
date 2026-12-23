extends RefCounted
## l827 (2026-12-23, `--no-l827` = off): the docks and the gardens in the first five minutes after the Crane Bot. Found with
## l763_log.gd on a live boss kill (`--l763-at=` traces everyone round a point). Existing people, clips and paths only.
##   GAP      the gardens' walkway narrows to 2 m at (-52, -31) and (-52, -26). People chose spots in there to stand about, and
##            calm172's 1.15 m between any two left nobody room to pass: they shoved each other back and forth, up to 3.4 s at
##            a time. Nobody picks a place 2 cells wide or less to stop in, and in one people pass at PASS_GAP.
##   VESK     a walker with Vesk in the way went round him to the side away from him, also when that side was a wall, and the
##            side flipped as they were pushed about; a path point under his feet could never be reached. They keep to a side
##            that is open floor, skip points he stands on, give up on him sooner (AT_VESK_S), and the next goal is not
##            straight through him.
##   PROP     spots by one prop can be nearer than 1.15 m to each other: the second one to arrive was pushed off for 6 s. A
##            walker passes someone at a prop, or someone next to Vesk, at PASS_GAP, and nobody heads for a spot with somebody right beside it.
##   TIPPER   the grateful citizen reached Vesk, but he or somebody else was talking: they jogged on the spot until it was
##            quiet. They stand and look at him.
##   GESTURE  one wave, hop or shout went on for up to 17 s when a long stop (a chat partner on the way, a prop) had begun in
##            it. After GEST_S they stand easy.
##   PACE     (l883, `--no-l883`) with goals picked at random, now and then someone walked to and fro between the same two
##            places: nobody goes straight back to within BACK_R of where they stood before.
## Calm or freed people only; the panic is untouched. Phones keep the old behaviour.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l827") and not Device.phone()
static var BACK_ON: bool = not OS.get_cmdline_user_args().has("--no-l883")
const PASS_GAP := 0.8
const BACK_R := 2.5
const GEST_S := 4.0
const GEST := ["hop", "wave", "shout"]
const ON_POINT := 1.25       # m from Vesk: a path point nobody can stand on
const BESIDE := 0.95         # m: too near for somebody else to stand
const AT_VESK_S := 1.3
const SIDE_S := 1.5          # a side round Vesk is kept this long

static func _calm(c, p: Dictionary) -> bool:
	return (c.calm or p.get("lib", false)) and p.flee_from == Vector3.ZERO and p.role != "evac"

## a walkable cell with walls on both sides, at most 2 cells apart
static func narrow(c, ly: Dictionary, at: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(0, 1)]:
		var n := 1
		var k := 1
		while n < 3 and c._walk_at(ly, at + d * k) != 0: n += 1; k += 1
		k = 1
		while n < 3 and c._walk_at(ly, at - d * k) != 0: n += 1; k += 1
		if n < 3: return true
	return false

## crowd._go: another cell of their home when the first one is in a gap
static func pick(c, p: Dictionary, ly: Dictionary, area: Rect2, to: Vector2i) -> Vector2i:
	if not ON or to.x < 0 or not _calm(c, p): return to
	var last: Vector3 = p.get("l827_at", Vector3.INF)
	p.l827_at = p.pos
	for k in 6:
		var w: Vector3 = c._world(ly, to)
		var back := BACK_ON and last != Vector3.INF and Vector2(w.x - last.x, w.z - last.z).length() < BACK_R
		if not back and not narrow(c, ly, to) and not _through_vesk(p, w, c._pp): return to
		var n: Vector2i = c._random_cell(ly, area)
		if n.x < 0: return to
		to = n
	return to

static func _through_vesk(p: Dictionary, to: Vector3, pp: Vector3) -> bool:
	var a := Vector2(p.pos.x, p.pos.z)
	var v := Vector2(pp.x, pp.z)
	if absf(p.pos.y - pp.y) > 2.0 or a.distance_to(v) > 4.0: return false
	return Geometry2D.get_closest_point_to_segment(v, a, Vector2(to.x, to.z)).distance_to(v) < 1.0 and (v - a).dot(Vector2(to.x, to.z) - a) > 0.0

## l763.stalled: how long a walker tries before they pick somewhere else
static func patience(c, p: Dictionary, was: float) -> float:
	if not ON: return was
	return AT_VESK_S if Vector2(p.pos.x - c._pp.x, p.pos.z - c._pp.z).length() < 1.6 and absf(p.pos.y - c._pp.y) < 2.0 else was

## ... and nearer to a path point only counts for someone who has got anywhere: shoved to and fro with a new path each time, the
## clock never ran out
static func gained(p: Dictionary, w: Dictionary) -> bool:
	return not ON or (p.pos as Vector3).distance_to(w.at) > 0.5

## use371._pick: somebody is standing beside this spot, or in its cell on the way there (not for the drinks machines' lines)
static func taken(c, p: Dictionary, s: Dictionary) -> bool:
	if not ON or s.kind == "vending": return false
	var mid: Vector3 = c._world(c.layers[int(s.layer)], s.cell)
	for q in c.people:
		if q.state != "react" or q.layer != s.layer or is_same(q, p): continue
		if minf(Vector2(q.pos.x - s.pos.x, q.pos.z - s.pos.z).length(), Vector2(q.pos.x - mid.x, q.pos.z - mid.z).length()) < BESIDE: return true
	return false

## calm172: how far apart these two keep (they are closer than `was` now)
static func gap(c, a: Dictionary, b: Dictionary, was: float) -> float:
	if not ON or not _calm(c, a) or not _calm(c, b): return was
	if a.state == "walk" or b.state == "walk":
		if a.get("u371_on", false) or b.get("u371_on", false): return PASS_GAP
		if Vector2(a.pos.x - c._pp.x, a.pos.z - c._pp.z).length() < 2.4: return PASS_GAP
	var ly: Dictionary = c.layers[a.layer]
	return PASS_GAP if narrow(c, ly, c._cell(ly, a.pos)) or narrow(c, ly, c._cell(ly, b.pos)) else was

## crowd._follow: true when Vesk stands on this path point (and the walker is at him already)
static func under_vesk(c, p: Dictionary, tgt: Vector3, pp: Vector3) -> bool:
	var at: Vector3 = p.pos
	if not ON or absf(at.x - pp.x) > ON_POINT + 0.6 or absf(at.z - pp.z) > ON_POINT + 0.6: return false     # o922: nearly everybody is far off, ask that first
	if not _calm(c, p) or p.get("tipper", false) or absf(at.y - pp.y) > 2.0: return false
	return Vector2(tgt.x - pp.x, tgt.z - pp.z).length() < ON_POINT and Vector2(at.x - pp.x, at.z - pp.z).length() < ON_POINT + 0.6

## crowd._steer: the side to go round Vesk on (`side` is the one away from him)
static func side(c, p: Dictionary, was: Vector3, dir: Vector3) -> Vector3:
	if not ON or not _calm(c, p): return was
	var right := Vector3(-dir.z, 0.0, dir.x)
	var s := 1.0 if right.dot(was) > 0.0 else -1.0
	if c.t < float(p.get("l827_to", -1.0)): s = p.l827_s
	if not _open(c, p, right * s, dir) and _open(c, p, -right * s, dir): s = -s
	if c.t >= float(p.get("l827_to", -1.0)) or s != float(p.l827_s): p.l827_to = c.t + SIDE_S
	p.l827_s = s
	return right * s

static func _open(c, p: Dictionary, sd: Vector3, dir: Vector3) -> bool:
	var ly: Dictionary = c.layers[p.layer]
	return c._walk_at(ly, c._cell(ly, p.pos + sd * 0.9)) != 0 and c._walk_at(ly, c._cell(ly, p.pos + sd * 0.9 + dir * 0.7)) != 0

## crowd._step, someone standing: a gesture ends
static func ease_off(c, p: Dictionary, dt: float) -> void:
	if not ON: return
	if not (p.anim in GEST) or p.anim != p.get("l827_g", ""):
		p.l827_g = p.anim; p.l827_t = 0.0
		return
	p.l827_t = float(p.l827_t) + dt
	if p.l827_t > GEST_S and _calm(c, p): c._play(p, "idle", 0.35)

## liberation._tip_step: at Vesk, but somebody is talking
static func tip_wait(c, p: Dictionary) -> bool:
	if not ON: return false
	if p.state != "react" or p.t < 0.3: c._react(p, "idle", 1.5)
	return true
