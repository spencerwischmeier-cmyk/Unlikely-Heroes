extends RefCounted
## foes498 (`--no-foes498`, PC only): Tin Hornets in the Roof Gardens fly a different pass between bolts. Before, every
## hornet kept to its circle round Vesk (foes495 only changes that circle's height, speed and width).
## After a bolt it picks one of these, never the one it just did; the bolt, its tell and its timing stay as they are:
##   circle   round him as before
##   cross    dives low past his front to the other side
##   weave    swings out one way and up, then back across and down
##   stoop    climbs, hangs a beat, then plunges to eye height on the other side
## A pass ends where he can see the hornet, so its next aim line starts in view. Badly hurt, stunned or without a clear
## line it drops the pass and does what it always did. Called from enemy_hornet.gd (one line in its flight, one after a bolt).
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-foes498") and not Device.phone()
static var rng := RandomNumberGenerator.new()     # its own numbers, so nothing else's dice change
const PASSES := ["circle", "cross", "weave", "stoop"]
const SECS := 1.9          # a pass, done before the next aim line (bolts are 2.4-3.6 s apart, the last 0.95 s aiming)
const LOW := 1.7           # never lower over Vesk's feet than the hornet's own floor
const NEAR := 8.0          # nor closer to him than this: passes at 6.6 m that ended mid-view got it scrapped sooner by a good shot

static func here() -> bool:
	var st = Game.story
	return ON and st != null and st.active and st.current_id() == "gardens"

## a bolt has just left: choose the way to the next one
static func next(h: Node3D) -> void:
	if not here(): return
	var last: String = h.get_meta("f498", {}).get("last", "")
	var pool := PASSES.filter(func(p): return p != last)
	var p: String = pool[rng.randi() % pool.size()]
	var d := { "last": p, "p": p, "k": 0.0 }
	h.set_meta("f498", d); h.set_meta("move498", p)
	if p == "circle": d.p = ""; return
	var pp: Vector3 = h.player.global_position
	var o := h.global_position - pp
	d.a = atan2(o.z, o.x)
	d.r = clampf(Vector2(o.x, o.z).length() + 1.5, 9.0, 13.0)
	# to the other side of what the camera looks at, out by the edge of the view
	var end: float = float(d.a) + (1.0 if rng.randf() < 0.5 else -1.0) * 1.4
	var cam := h.get_viewport().get_camera_3d()
	if cam:
		var f := -cam.global_basis.z
		var fa := atan2(f.z, f.x)
		end = fa - signf(angle_difference(fa, float(d.a))) * rng.randf_range(0.7, 1.0)
	d.turn = angle_difference(float(d.a), end)

## where it wants to be this tick: its circle's point, or the pass's
static func fly(h: Node3D, want: Vector3, pp: Vector3, dt: float) -> Vector3:
	if not h.has_meta("f498"): return want
	var d: Dictionary = h.get_meta("f498")
	if d.p == "": return want
	d.k = float(d.k) + dt / SECS
	var k: float = d.k
	if k >= 1.0 or h.blocked or h.retreat_t > 0.0 or h.stun > 0.0 or not here():
		d.p = ""
		if k < 1.0: h.set_meta("move498", "%s_cut%s%s%s" % [d.last, "_blocked" if h.blocked else "", "_hurt" if h.retreat_t > 0.0 else "", "_stun" if h.stun > 0.0 else ""])
		var o := h.global_position - pp      # its circle goes on from where it is
		h.orbit_a = atan2(o.z, o.x)
		return Vector3(pp.x + cos(h.orbit_a) * h.orbit_r, want.y, pp.z + sin(h.orbit_a) * h.orbit_r)
	# it steers with a lag of about 0.4 s, so it is sent to where the pass will be by then, at the pass's own speed
	var k2 := minf(k + 0.4 / SECS, 1.0)
	var y := want.y - pp.y
	var at := _path(h, d, k2, y)
	d.v = ((_path(h, d, minf(k2 + 0.03, 1.0), y) - at) / (0.03 * SECS)).limit_length(12.0)
	return pp + at

## the pass's own speed, added to its steering (none outside a pass)
static func push(h: Node3D) -> Vector3:
	if not h.has_meta("f498"): return Vector3.ZERO
	var d: Dictionary = h.get_meta("f498")
	return d.get("v", Vector3.ZERO) if d.p != "" else Vector3.ZERO

## the point of the pass at k (0-1), from Vesk's feet; y = the height its circle has now
static func _path(h: Node3D, d: Dictionary, k: float, y: float) -> Vector3:
	var a: float = d.a
	var r: float = d.r
	match String(d.p):
		"cross":
			a += float(d.turn) * smoothstep(0.0, 0.8, k)
			r = lerpf(r, NEAR, sin(PI * k)); y = lerpf(y, LOW, sin(PI * k))
		"weave":
			a += float(d.turn) * k - signf(float(d.turn)) * 0.45 * sin(k * TAU)      # shows one way first, then swings over
			y += 1.3 * sin(k * TAU)
		"stoop":
			a += float(d.turn) * smoothstep(0.4, 1.0, k)
			y = lerpf(y, h.MAX_ABOVE + 0.8, smoothstep(0.0, 0.35, k)) if k < 0.5 else lerpf(h.MAX_ABOVE + 0.8, LOW + 0.3, smoothstep(0.5, 0.85, k))
	return Vector3(cos(a) * r, maxf(y, LOW), sin(a) * r)
