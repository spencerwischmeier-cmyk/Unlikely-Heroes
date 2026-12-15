extends Node
## flow432 dev logger (`--flow432-log`, run WITH `--repeat271-log=<out.tsv>`, `--story-auto --flow-pace`): what is new
## for the player on the walks between fights. repeat271's logger already writes what is heard and seen (cast lines,
## one-shots, cards, Dodger beats, citizens' canned clips); this adds, into the SAME table and clock, rows for:
##   state   fight 1/0 (bots up within 30 m, or a fight/boss/set-piece zone running), cut 1/0 (a cutscene), and
##           zone <id> when the story moves on (so the analyzer can cut the run into walks)
##   find    a washer/page/gripe found (Game.collectible_found); nuts: bolts picked up (once per 3 s)
##   move    a traversal thing on the walk: Vesk passes within MOVE_R of a swing hook, a rail, a bounce pad or a
##           moving platform (the ghost walk floats, so a real player would use it here); once per thing per 40 s
##   view    the view opens: the open distance ahead (median of 9 rays in a 70 deg fan along the way Vesk goes) jumps
##           from under SHUT m to over OPEN m (stepping out of a lane onto a vista), or Vesk arrives in a new area
## The analysis (stretches, 5 s windows, flattest gaps) is tools/flow432_sum.py.

const MOVE_R := 4.0
const SHUT := 35.0
const OPEN := 70.0
var rlog: Node
var t := 0.0
var _fight := false
var _cut := false
var _zone := -2
var _nuts_t := -99.0
var _moved := {}         # thing key -> t last logged
var _things: Array = []  # [key, kind, Array of Vector3 sample points]
var _prev := Vector3.INF
var _dir := Vector3.FORWARD
var _view_t := 0.0
var _shut_for := 0.0
var _open := 0.0
var _area := ""
var _areas_seen := {}
var _move_t := 0.0
## `--flow432-slow=<k>`: trips take k times flow34's first-timer time (a player who looks round, an explorer)
var slow := 1.0
var _f34: Node
var _f34_k := ""
## with --flow-pace, an "activate" zone's walk between its switches is a real walk too (flow34 only holds the clock
## there and story-auto throws the switch from wherever Vesk stands): carry him to the next switch at walking pace
var _pace := OS.get_cmdline_user_args().has("--flow-pace")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1001
	Game.collectible_found.connect(func(kind, id): _row("find", str(kind), str(id)))
	Game.nuts_changed.connect(func(_n):
		if t - _nuts_t > 3.0: _nuts_t = t; _row("find", "nuts", ""))
	_build_things.call_deferred()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--flow432-slow="): slow = float(a.substr(15))

func _row(kind: String, key: String, variant := "", extra := "") -> void:
	if rlog == null or not is_instance_valid(rlog):
		rlog = Game.level.get_node_or_null("Repeat271Log") if Game.level else null
		if rlog == null: return
	var p: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
	rlog._row(kind, key, variant, p, extra)

func _build_things() -> void:
	var L = Game.level
	if L == null: return
	var i := 0
	for h in L.hooks:
		if h is Node3D and is_instance_valid(h): _things.append(["hook%d" % i, "swing", [(h as Node3D).global_position]])
		i += 1
	i = 0
	for r in L.rails:
		var c: Curve3D = r.get("curve")
		var path: Node3D = r.get("path")
		if c == null: i += 1; continue
		var pts := []
		var n := maxi(2, int(c.get_baked_length() / 3.0))
		for k in n + 1:
			var p := c.sample_baked(c.get_baked_length() * k / n)
			pts.append(path.global_transform * p if path and path.is_inside_tree() else p)
		_things.append(["rail%d" % i, "rail", pts])
		i += 1
	i = 0
	for b in L.bouncers:
		_things.append(["pad%d" % i, "bounce", [b.get("pos", Vector3.INF)]]); i += 1
	i = 0
	for m in L.movers:
		var body: Node3D = m.get("body")
		if body: _things.append(["lift%d" % i, "ride", [body]])
		i += 1

func _process(dt: float) -> void:
	if get_tree().paused or Game.player == null or Game.story == null: return
	t += dt
	var st = Game.story
	if st.index < 0 or st.index >= st.zones.size(): return
	var pp: Vector3 = Game.player.global_position
	if slow != 1.0: _slow()
	if _pace and st.active and st.zones[st.index].get("kind", "") == "activate": _switch_walk(st, dt)
	if st.index != _zone:
		_zone = st.index
		_row("state", "zone", str(st.zones[st.index].id))
	# fight / cutscene state (flow34's definition of fighting)
	var fight := false
	if st.active:
		fight = st.zones[st.index].get("kind", "") in ["", "boss", "setpiece", "relay"]
	if not fight:
		for b in get_tree().get_nodes_in_group("bots"):
			if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(pp) < 30.0: fight = true; break
	if fight != _fight: _fight = fight; _row("state", "fight", "1" if fight else "0")
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	var cut: bool = cs != null and str(cs.get("playing")) != ""
	if cut != _cut: _cut = cut; _row("state", "cut", "1" if cut else "0")
	# which way Vesk is going (the ghost walk moves him; a player looks where they go)
	if _prev != Vector3.INF:
		var d := pp - _prev; d.y = 0.0
		if d.length() > 0.02: _dir = _dir.lerp(d.normalized(), clampf(dt * 4.0, 0.0, 1.0)).normalized()
	_prev = pp
	_move_t += dt
	if _move_t > 0.2: _move_t = 0.0; _moves(pp)
	_view_t += dt
	if _view_t > 0.5: _view(pp, _view_t); _view_t = 0.0

func _switch_walk(st, dt: float) -> void:
	var tgt: Node3D = null
	for sw in st.switches:
		if is_instance_valid(sw) and not sw.dead: tgt = sw; break
	if tgt == null: return
	var pp: Vector3 = Game.player.global_position
	var to := tgt.global_position - pp; to.y = 0.0
	if to.length() < 2.0: return
	var step := minf(to.length() - 2.0, 5.0 / slow * dt)
	var np := pp + to.normalized() * step
	var q := PhysicsRayQueryParameters3D.create(np + Vector3(0, 4.0, 0), np + Vector3(0, -6.0, 0), 1)
	var hit := Game.level.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty(): np.y = (hit.position as Vector3).y
	Game.player.global_position = np + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO

func _slow() -> void:
	if _f34 == null:
		for c in Game.main.get_children():
			if c.get_script() and (c.get_script() as Script).resource_path.ends_with("flow34.gd"): _f34 = c
		if _f34 == null: return
	var k := "%d%s" % [int(_f34.get("_p_index")), _f34.get("_p_active")]
	if k != _f34_k and not bool(_f34.get("_p_active")) and int(_f34.get("_p_index")) >= 0:
		_f34_k = k
		_f34.set("_p_hold", float(_f34.get("_p_hold")) * slow)
		_row("state", "slow", "%.1f" % float(_f34.get("_p_hold")))
	elif k != _f34_k: _f34_k = k

func _moves(pp: Vector3) -> void:
	for th in _things:
		if t - float(_moved.get(th[0], -99.0)) < 40.0: continue
		for p in th[2]:
			var q: Vector3 = (p as Node3D).global_position if p is Node3D else p
			if absf(q.y - pp.y) < 6.0 and Vector2(q.x - pp.x, q.z - pp.z).length() < MOVE_R:
				_moved[th[0]] = t
				_row("move", th[1], th[0])
				break

func _view(pp: Vector3, dt: float) -> void:
	var ad: Node = Game.main.get_node_or_null("AudioDirector") if Game.main else null
	var a := str(ad.get("area")) if ad else ""
	if a != "" and a != _area:
		_area = a
		if not _areas_seen.has(a): _areas_seen[a] = true; _row("view", "area", a)
	var ss := Game.level.get_world_3d().direct_space_state
	var eye := pp + Vector3(0, 1.6, 0)
	var ds: Array = []
	for k in 9:
		var ang := deg_to_rad(-35.0 + 70.0 * k / 8.0)
		var dir := _dir.rotated(Vector3.UP, ang)
		var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 150.0, 1)
		var hit := ss.intersect_ray(q)
		ds.append(150.0 if hit.is_empty() else eye.distance_to(hit.position))
	ds.sort()
	var open: float = ds[4]
	if open < SHUT: _shut_for += dt
	elif open > OPEN:
		if _shut_for > 3.0: _row("view", "opens", "%.0f" % open)
		_shut_for = 0.0
	_open = open
