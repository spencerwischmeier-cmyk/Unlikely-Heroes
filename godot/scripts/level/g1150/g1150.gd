extends RefCounted
## g1150 (2026-12-25, `--no-g1150` = off, PC only): what looked wrong on townsfolk filmed up close on Forward+.
##   BACK    backing off from Vesk (l1147) was the walk clip in reverse, and that clip leans 28 degrees forward: they ran away bent
##           toward him, face in his jet. "run2b" is the same walk with the body upright: hips, legs and timing are untouched, so the
##           feet land where they did. Made with each species' clips while the level loads: nothing per frame.
##   CASE    an evacuee's suitcase vanished the moment they reached the shuttle queue and came back in their hands when they boarded;
##           in between they shuffled forward hugging nothing. Now they stand it on the floor beside them while they wait and
##           have it in their hands whenever they walk.
##   BENCH   somebody getting up from a bench with Vesk in front of it was shoved up to 3 m along the floor in the getting-up clip.
##           They finish rising where they sat, and once they are on their feet they step back like anybody else.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1150") and Device.tier() == "pc"
const WALK := "run2"
const BACK := "run2b"
## degrees each bone is turned back from the walk's lean, and how much of its side to side twist it keeps
const UP := { "Spine02": [-20.0, 0.6], "Spine01": [-10.0, 1.0], "neck": [20.0, 1.0], "Head": [6.0, 1.0] }

## citlook496._lib: a species' clips in one gait, just gathered; its strides and heights over the floor go along
static func clips(lib: AnimationLibrary, strides: Dictionary, offs: Dictionary) -> void:
	if not ON or not lib.has_animation(WALK): return
	var a: Animation = lib.get_animation(WALK).duplicate()
	for t in a.get_track_count():
		var b := String(a.track_get_path(t).get_concatenated_subnames())
		if a.track_get_type(t) != Animation.TYPE_ROTATION_3D or not UP.has(b): continue
		var up := Quaternion(Vector3.RIGHT, deg_to_rad(UP[b][0]))
		for k in a.track_get_key_count(t):
			var e := (a.track_get_key_value(t, k) as Quaternion).get_euler()
			a.track_set_key_value(t, k, up * Quaternion.from_euler(Vector3(e.x, e.y * float(UP[b][1]), e.z)))
	lib.add_animation(BACK, a)
	if strides.has(WALK): strides[BACK] = strides[WALK]
	if offs.has(WALK): offs[BACK] = offs[WALK]

## l1147: the clip for legs that step this way
static func walk(ap: AnimationPlayer, back: bool) -> String:
	return BACK if ON and back and ap.has_animation(BACK) else WALK

static func is_walk(c: String) -> bool: return c == WALK or c == BACK

## start it, or change from one to the other with the same foot down
static func play(ap: AnimationPlayer, back: bool) -> void:
	var c := walk(ap, back); var cur := String(ap.current_animation)
	if cur == c: return
	var at: float = ap.current_animation_position if is_walk(cur) else -1.0
	ap.play(c, 0.1)
	if at >= 0.0: ap.seek(at, false)

# ------------------------------------------------------------------ the suitcase in the shuttle queue
const T_CASE := 0.35            # s, from the hands to the floor or back
const BESIDE := Vector3(0.52, 0.0, 0.12)

## crowd.gd: just arrived at their place in the queue
static func queued(p: Dictionary) -> void:
	if p.luggage: p.luggage.visible = ON

## crowd.gd, once a frame while they queue or board: held in the walking clip, on the floor beside them otherwise
static func case(p: Dictionary, dt: float) -> void:
	var b: Node3D = p.luggage
	if not ON or b == null or not b.visible: return
	var down: bool = p.state == "queue" and p.anim != "carry"
	if not p.has("g1150"):
		if not down: return
		var h := INF
		for m in b.get_children(): if m is MeshInstance3D: h = minf(h, (m.transform * m.get_aabb()).position.y)
		p.g1150 = {k = 0.0, at = b.position, low = -h}
	var c: Dictionary = p.g1150
	var k := move_toward(c.k, 1.0 if down else 0.0, dt / T_CASE)
	if k == c.k: return
	c.k = k
	var e := smoothstep(0.0, 1.0, k)
	b.position = (c.at as Vector3).lerp(Vector3(BESIDE.x, c.low, BESIDE.z), e)
	b.rotation.y = e * PI / 2

## crowd.gd: off to somewhere, or the case is put away
static func in_hand(p: Dictionary) -> void:
	if not p.has("g1150"): return
	p.luggage.position = p.g1150.at; p.luggage.rotation.y = 0.0; p.erase("g1150")

# ------------------------------------------------------------------ getting up from a bench
const RISEN := 0.12             # how much of the way to the seat is left when they count as standing

## crowd.gd, Vesk is about to push them: true while they are still on the seat or on the way up from it
static func seated(c, p: Dictionary) -> bool:
	if not ON or not p.has("sl"): return false
	var sl: Dictionary = p.sl
	if sl.mode != "sit" or not (sl.ph == "in" or sl.ph == "on" or sl.ph == "out"): return false
	if sl.ph != "out" or 1.0 - smoothstep(float(sl.rise.x), float(sl.rise.y), float(sl.pt)) > RISEN: return true
	const U371 := preload("res://scripts/level/use371/use371.gd")
	U371.SL().clear(p); U371._release(p)
	c._react(p, "look", 0.5)
	return false
