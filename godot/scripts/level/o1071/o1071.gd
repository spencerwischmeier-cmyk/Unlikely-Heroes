extends RefCounted
## o1071 (PC, `--no-o1071` = off): life107, the script that has the townsfolk near Vesk turn, lean, breathe and look about, for less.
## Everybody moves as before; only the sums are done with fewer steps (life107.gd _loop71 / _step71 / _pose71):
##   far people     only those due within the next tenth of a second are gone through, not the whole list of about 110 every frame
##                  and those just out of reach are asked again after the shortest time they could take to get in, as o836 did from 12 m on
##   at rest        someone who stands and has stopped turning is left where they are until somebody moves or turns them
##   easing         the exp() of each easing is worked out once a frame, not once a person
##   looking about  the way to what they look at only while they look at something; nods and gestures only for people who chat
## `--o1071-check` does every step the old way too, from the same start and the same dice, and prints the largest differences.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1071") and Device.tier() == "pc"
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o1071-check")
const SOON := 0.1            # s between two looks through everybody

static var _worst := {}
static var _n := 0
static var _t := 0
const POSE := ["lean", "bank", "sway", "gaze_yaw", "gaze_pitch", "tilt", "gest", "twist"]

static func _state(r: Dictionary) -> Dictionary:
	var o := { pos = r.n.position, rot = r.n.rotation.y, speed = r.p.speed if r.p != null else 0.0, clip_speed = r.ap.speed_scale if r.ap != null else 0.0 }
	if r.mod != null:
		o.active = 1.0 if r.mod.active else 0.0
		for k: String in POSE: o["pose " + k] = float(r.mod.get(k))
	for k in ["sy", "om", "v", "hy", "hp", "lean", "bank", "sw_a", "gt", "gy", "gp", "nod", "gest"]: o[k] = float(r[k])
	return o

static func _back(r: Dictionary, was: Dictionary, o: Dictionary) -> void:
	for k in was: r[k] = was[k]
	r.n.position = o.pos; r.n.rotation.y = o.rot
	if r.p != null: r.p.speed = o.speed
	if r.ap != null: r.ap.speed_scale = o.clip_speed
	if r.mod != null and o.has("active"):
		r.mod.active = o.active > 0.5
		for k: String in POSE: r.mod.set(k, o["pose " + k])

## (--o1071-check) one person's step both ways; the new one stays
static func both(old: Callable, new: Callable, r: Dictionary, L: Node) -> void:
	var dice := randi(); var was := r.duplicate(); var o := _state(r); var made: int = L.n_mod; var had: bool = r.mod != null
	seed(dice); old.call()
	var a := _state(r); var made2: int = L.n_mod
	if not had and r.mod != null: seed(dice); return      # its pose layer was made just now
	_back(r, was, o); L.n_mod = made
	seed(dice); new.call()
	var b := _state(r)
	for k: String in a: 
		var d: float = (a[k] as Vector3).distance_to(b[k]) if k == "pos" else absf(angle_difference(a[k], b[k])) if k in ["rot", "sy"] else absf(float(a[k]) - float(b.get(k, INF)))
		note(k, d)
	if made2 != L.n_mod: note("layers on", 1.0)
	_n += 1
	if Time.get_ticks_msec() - _t > 5000:
		_t = Time.get_ticks_msec(); print("[o1071-check] ", _n, " steps, largest differences: ", _worst)

static func note(k: String, d: float) -> void:
	if d > float(_worst.get(k, 0.0)): _worst[k] = d
