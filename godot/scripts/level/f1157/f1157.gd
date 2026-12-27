extends RefCounted
## f1157 (`--no-f1157`, PC only): Vesk's moves without the one-frame jerks. Looks only: no speed, jump, ledge or hit change.
## Found by playing every move in every area by key presses and watching each joint 120 times a second (manager/f1157):
##   SLIDE    at the end of every slide his body tipped back by 0.5 rad for a moment (his head 0.4 m in one tick): the tip meant for
##            the old slide clip came in while the slide pose was still easing out
##   LOOP     clips that repeat did not end where they begin: running, his left hand skipped 15 cm once a stride; in a long flight
##            after a hook or a long jump his whole body skipped 24 cm every half second. The last part of the loop now leads into
##            its start.
##   STEP     setting off, the swinging foot skipped 0.3 m: his speed changes the shape of the stride faster than a foot can move
##   LAND     coming down past an edge onto something higher, the run and the fall took turns every tick
##   SWING    a clip's blend runs at the clip's own speed, so the 0.04 s into a wrench swing was over in under 0.02 s
const F1040 := preload("res://scripts/level/f1040/f1040.gd")
const LATE_MIN := 0.1       # m in one tick
const LATE_MOST := 1.2
const LATE_OUT := 12.0      # 1/s
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1157") and preload("res://scripts/device.gd").tier() == "pc"

const LOOPS := ["run", "dash", "glide", "idle", "swing", "fall", "grind"]
const LEAD := 0.12             # s before the end of a loop in which it turns toward its start
const FOOT := 0.09             # m a swinging foot may move in one tick, seen from him ...
const FOOT_V := 0.4            # ... plus this share of the way he moves himself

## player.gd, before the first clip plays: his own copies of the repeating clips, with the seam closed
static func loops(anim: AnimationPlayer) -> void:
	if not ON: return
	var lib := AnimationLibrary.new()
	var old := anim.get_animation_library("")
	for n in old.get_animation_list():
		var a: Animation = old.get_animation(n)
		if LOOPS.has(String(n)): a = _closed(a)
		lib.add_animation(n, a)
	anim.remove_animation_library(""); anim.add_animation_library("", lib)

static func _closed(src: Animation) -> Animation:
	var a: Animation = src.duplicate(true)
	var l := a.length; var w := minf(LEAD, l * 0.3)
	for i in a.get_track_count():
		var ty := a.track_get_type(i)
		if ty != Animation.TYPE_POSITION_3D and ty != Animation.TYPE_ROTATION_3D: continue
		var turn := ty == Animation.TYPE_ROTATION_3D
		var s = src.rotation_track_interpolate(i, 0.0) if turn else src.position_track_interpolate(i, 0.0)
		var e = src.rotation_track_interpolate(i, l) if turn else src.position_track_interpolate(i, l)
		var keys := []; var n := maxi(6, ceili(w * 60.0))
		for k in n + 1:
			var x := float(k) / n; var t := l - w + w * x; var f := smoothstep(0.0, 1.0, x)
			if turn:
				var q: Quaternion = src.rotation_track_interpolate(i, t)
				keys.append([t, (q * Quaternion.IDENTITY.slerp((e.inverse() * s).normalized(), f)).normalized()])
			else: keys.append([t, src.position_track_interpolate(i, t) + (s - e) * f])
		for k in range(a.track_get_key_count(i) - 1, -1, -1):
			if a.track_get_key_time(i, k) >= l - w: a.track_remove_key(i, k)
		for k in keys:
			if turn: a.rotation_track_insert_key(i, k[0], k[1])
			else: a.position_track_insert_key(i, k[0], k[1])
	return a

## player.gd _animate: how far the slide tips him back. The slide clip's own small tip holds while he gets up; stuck low under
## something once the slide is over, he eases into the deep one he runs bent with
static var _tip := 0.2
static func slide_tip(p, was: float, dt: float) -> float:
	if not ON or not p.apol or not p.apol.ok: return was
	if p.slide_vis < 0.01: _tip = 0.2
	else: _tip = lerpf(_tip, 0.75 if p.low and not p.sliding else 0.2, 1.0 - exp(-14.0 * dt))
	return _tip

## move495.gd _stride: how far a foot in the air may go this tick
static func reach(at: Vector3, to: Vector3, speed: float, dt: float) -> Vector3:
	return at + (to - at).limit_length(FOOT + speed * dt * FOOT_V)

## camera_rig.gd: a corner coming between him and the pivot cuts it in towards him in one tick (it must not sit behind a wall), and the
## whole view jumped 0.25-0.8 m sideways with it. The lens has nothing in its own way there, so it follows over about a quarter of a second.
## `now` = what is left of the last step, `cut` = how far the limiters moved the pivot this tick, `before` = how far they did the tick before
static func late(now: Vector3, cut: Vector3, before: float, swinging: bool, dt: float) -> Vector3:
	var next := now * exp(-LATE_OUT * dt)
	var c := cut.length()
	if not swinging and c - before > LATE_MIN and c < LATE_MOST:      # on a hook swing471 has the pivot slide already
		next = (next - cut).limit_length(LATE_MOST)
	return next if next.length_squared() > 1e-5 else Vector3.ZERO

## the part of `now` that this tick's cut added to `was` (t1173)
static func step(now: Vector3, was: Vector3, dt: float) -> Vector3: return now - was * exp(-LATE_OUT * dt)

## how much of it the lens may take now
static func late_free(rig: Node3D, boom: float, off: Vector3, ex: Array[RID]) -> Vector3:
	off *= clampf(boom - F1040.SHORT * 0.5, 0.0, 1.0)       # none of it with the lens right by him: w723 and f1040 look after that
	return off * F1040._free(rig, rig.global_position + (rig.pitch_node as Node3D).global_basis.z * boom, off, ex)
