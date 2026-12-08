extends Node
## dodger119: Dodger's quiet idle life between fights (a layer on dodger_life.gd; `--no-dodger119` leaves it out).
##   Looks      when Vesk has stood a while, Dodger drifts a little toward something living or working nearby: a citizen,
##              a bird on a perch, a gull, a hauler bot or the patch-up welder (the life43/48/70/77 items), turns his nose
##              to it and tilts his head. The next look pick of dodger_life.gd takes it (`ext_poi`).
##   Glances    a big jump or drop landing, and a fight clearing, make him slide in close and look at Vesk for a moment.
##   Idling     once Vesk has idled ~9 s in the open he eases into a slow lazy orbit and a deeper bob; in tight spaces he
##              settles in closer and stays still.
## Body motion, tilt, distance and timing only: never his eye colour, no new lines, no new nodes. Silent in fights.
## All motion goes through `life.nudge` (added to the follow goal BEFORE the camera/line-of-fire/wall clamps, so he
## never ends up in front of the muzzle, the lens or inside a wall). Decisions at 5 Hz; the group scan runs once a second.

const Device := preload("res://scripts/device.gd")

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-dodger119")

var d: Node = null
var life: RefCounted = null
var _dec := 0.0
var _scan := 0.0
var _cands: Array = []          # Node3D candidates near Vesk
var _tgt := Vector3.INF
var _look_t := 0.0
var _glance_t := 0.0
var _glance_cd := 0.0
var _peak := 0.0
var _air := 0.0
var _was_ground := true
var _was_fight := false
var _want := Vector3.ZERO
var _n := Vector3.ZERO
var _orbit := 0.0
var _orb_k := 0.0
var _quiet := false
var stats := {look = 0, glance = 0, orbit = 0}

func _process(dt: float) -> void:
	if d == null or not is_instance_valid(d):
		d = Game.main.get_node_or_null("Dodger") if Game.main else null
		if d == null: return
	life = d.get("life")
	var pl: Node3D = Game.player
	if life == null or pl == null or d.state != "follow": return
	# landing tracking is cheap enough per frame (no allocation)
	var g: bool = pl.get("grounded") == true
	if not g:
		_air += dt; _peak = maxf(_peak, pl.global_position.y)
		if _was_ground: _peak = pl.global_position.y; _air = dt
	elif not _was_ground:
		var drop := _peak - pl.global_position.y
		if (drop > 4.5 or _air > 1.4) and not _quiet and _glance_cd <= 0.0 and not Game.input_locked:
			_start_glance(1.6)
	_was_ground = g
	_glance_t -= dt; _glance_cd -= dt; _look_t -= dt
	_dec -= dt
	if _dec <= 0.0: _dec = 0.2; _decide(pl)
	# ease the offset in and out (never snaps)
	_orbit += dt * 0.45
	_n = _n.lerp(_want, 1.0 - exp(-2.2 * dt))
	life.nudge = _n

func _start_glance(secs: float) -> void:
	_glance_t = secs; _glance_cd = 8.0
	stats.glance += 1

func _decide(pl: Node3D) -> void:
	var fr: Node = Game.main.get_node_or_null("FightReward") if Game.main else null
	var in_fight: bool = fr != null and fr.get("in_fight") == true
	_quiet = in_fight or is_instance_valid(life._bot) or life.hide_t > 0.0 or life.act in ["flinch", "duck", "peek"] \
		or Game.input_locked
	if _was_fight and not in_fight and not _quiet: _start_glance(1.8)
	_was_fight = in_fight
	var head: Vector3 = pl.global_position + Vector3(0, 1.55, 0)
	if _quiet:
		_want = Vector3.ZERO; life.ext_poi = Vector3.INF; _tgt = Vector3.INF; return
	var cam: Node3D = Game.cam
	var right := Vector3.RIGHT
	if cam and cam.get("yaw") != null: right = life._right()
	var fwd := Vector3(right.z, 0, -right.x)
	# a glance at Vesk: in close, a bit up, nose to him
	if _glance_t > 0.0:
		life.poi = head; life.poi_on = true; life.hold_t = 0.4; life._poi_t = maxf(life._poi_t, 1.0)
		_want = (-right * life.side) * 0.18 + Vector3(0, 0.12, 0) - fwd * 0.1
		return
	# looks: only after Vesk has idled; pick something nearby and hold it
	var idle: float = life.idle_t
	_scan -= 0.2
	if idle > 2.5 and _scan <= 0.0:
		_scan = 1.0
		_gather(pl.global_position)
		_tgt = _pick(pl.global_position, head)
		life.ext_poi = _tgt
		if _tgt != Vector3.INF: stats.look += 1
	elif idle <= 2.5:
		life.ext_poi = Vector3.INF; _tgt = Vector3.INF
	var w := Vector3.ZERO
	var reach: float = life.reach
	# drifts toward what he is looking at (a bit further than the base look drift), mostly sideways of the aim line
	if _tgt != Vector3.INF and life.poi_k > 0.2:
		var to := _tgt - head; to.y = 0.0
		if to.length() > 1.0: w += to.normalized() * 0.5 * life.poi_k * reach
	# long idle in the open: a slow orbit and a deeper bob; in tight spaces he settles in closer
	var oi := clampf((idle - 9.0) / 4.0, 0.0, 1.0) * reach
	if oi > 0.02:
		w += (right * cos(_orbit) * 0.4 + fwd * sin(_orbit) * 0.3) * oi + Vector3(0, sin(_orbit * 2.3) * 0.12 * oi, 0)
		if oi > 0.9 and _orb_k < 0.5: _orb_k = 1.0; stats.orbit += 1
	elif idle < 1.0: _orb_k = 0.0
	if reach < 0.45: w += (-right * life.side) * 0.12 * (0.45 - reach) / 0.45
	_want = w

func _gather(me: Vector3) -> void:
	_cands.clear()
	var tree := get_tree()
	for n in tree.get_nodes_in_group("ambient_citizens"):
		if n is Node3D and (n as Node3D).is_visible_in_tree():
			var p := (n as Node3D).global_position
			if p.distance_squared_to(me) < 196.0: _cands.append(n)
	var lvl: Node = Game.level
	if lvl == null: return
	var l48: Node = lvl.get_node_or_null("Life48")
	if l48 and l48.get("items") is Array:
		for it in l48.items:
			if it is Dictionary and it.has("n") and is_instance_valid(it.n) and it.get("k", "") in ["bot", "bird", "weld"]:
				var nn := it.n as Node3D
				if nn.is_visible_in_tree() and nn.global_position.distance_squared_to(me) < 196.0: _cands.append(nn)
	var l70: Node = lvl.get_node_or_null("Life70Sky")
	if l70 and l70.get("gulls") is Array:
		for gl in l70.gulls:
			if gl is Dictionary and gl.has("n") and is_instance_valid(gl.n) and (gl.n as Node3D).global_position.distance_squared_to(me) < 400.0:
				_cands.append(gl.n)

## the nearest candidate that is in front of Vesk's sides rather than behind the camera line (and not straight down the aim)
func _pick(me: Vector3, head: Vector3) -> Vector3:
	if _cands.is_empty(): return Vector3.INF
	# keep the current one while it is still a candidate
	var best: Node3D = null
	var bd := 1e9
	for n in _cands:
		var p: Vector3 = (n as Node3D).global_position
		var dd := p.distance_squared_to(me) + randf() * 9.0
		if dd < bd: bd = dd; best = n
	if best == null: return Vector3.INF
	return best.global_position + Vector3(0, 1.0, 0)
