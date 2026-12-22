extends RefCounted
## o696 (`--no-o696` = off): what the enemies' scripts cost a tick, cut without changing where they go, what they do or when they hit.
## The o637 way: a small function that can do nothing right now is not called, and nothing is written that is already so.
##   REST   enemy.tick_common: the hit glow, flinch, cable, dash and eye-flash helpers are called only while there is a hit, a cable, a
##          fresh dash; roller helpers (patrol, pinned, stranded, zone clamp) only where they could act.
##   SOUND  ears326 went through all 32 sound players every tick; now only the ones that were started (`shape`, `again`). A hornet's
##          hum is eased once a drawn frame.
##   SEAT   eground328: each ball piece's reach and shape table are kept with it instead of being looked up per tick.
##   LAYERS botmove355 / tell259 / incoming413: which layer a bot type needs is worked out once per bot, not every tick.
##   HIDDEN a ball out of the picture (behind the camera, `hidden`) is not rolled or seated on the floor: drawn motion only, right again
##          on the first tick it could be seen. The Crew Chief is left alone (his panel leans on it).
##   MAP    fly339 blocked_at: the seven look-ups share columns of the map; its and ai212's hornet shape query is made once and kept.
##   CRANE  cranebot / crane_finale: glows and ring paints are written only when they change; phase 2 parts wait for phase 2.
## `--o696-check` works out the old answer beside the new one on the same tick and prints "[o696-check] N checks, M differ" at the end
## and every 20 s.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o696")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o696-check")
static var _rows := {}             # part -> [checks, differing]
static var _next := 0

static func note(part: String, same: bool, what := "") -> void:
	if _rows.is_empty():
		var tree := Engine.get_main_loop() as SceneTree
		if tree: tree.root.tree_exiting.connect(report)
	var r: Array = _rows.get(part, [0, 0])
	r[0] += 1
	if not same:
		r[1] += 1
		if r[1] <= 3: print("[o696-check] DIFFERS %s %s" % [part, what])
	_rows[part] = r
	var now := Time.get_ticks_msec()
	if now > _next: _next = now + 20000; report()

static func report() -> void:
	var n := 0; var d := 0; var s := ""
	for k in _rows:
		n += _rows[k][0]; d += _rows[k][1]; s += "  %s %d/%d" % [k, _rows[k][1], _rows[k][0]]
	print("[o696-check] %d checks, %d differ |%s" % [n, d, s])

## is a bot-sized thing at `p` surely out of the picture? More than 78 degrees off the view (the widest screen's corner is 68) and 4 m off.
static var _f := -1
static var _cam: Camera3D
static var _at := Vector3.ZERO
static var _fwd := Vector3.FORWARD
static func hidden(p: Vector3) -> bool:
	var f := Engine.get_physics_frames()
	if f != _f:
		_f = f
		_cam = (Engine.get_main_loop() as SceneTree).root.get_camera_3d()
		if _cam: _at = _cam.global_position; _fwd = -_cam.global_basis.z.normalized()
	if not is_instance_valid(_cam): return false
	var d := p - _at
	var l := d.length()
	if l < 4.0 or d.dot(_fwd) > l * 0.2: return false
	if CHECK:
		var seen := false
		for x: float in [-1.0, 1.0]:
			for y: float in [-0.3, 1.8]:
				for z: float in [-1.0, 1.0]:
					if _cam.is_position_in_frustum(p + Vector3(x, y, z)): seen = true
		note("hidden", not seen, str(p))
	return true

## (copied from the parked o621, which this batch doesn't carry) seconds since the owner's last drawn-frame step, 0 between
const P193 := preload("res://scripts/level/perf193/perf193.gd")
static var _dt := {}              # owner's instance id -> seconds since its last visual step
static func step(o: Object, dt: float) -> float:
	var id := o.get_instance_id()
	var s: float = _dt.get(id, 0.0) + dt
	var now := P193.first_step(-id)          # (its own key: docks/anim.gd asks under its plain id)
	_dt[id] = 0.0 if now else s
	return s if now else 0.0
