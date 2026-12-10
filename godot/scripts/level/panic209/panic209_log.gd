extends Node
## panic209 `--panic209-log`: watches the citizens near a running fight (use with --enemy-test=zone --story-from=<zone> --et-bot)
## and counts, 4 times a second, for every shown person within WATCH_R m of Vesk:
##   bot      a person within 1.1 m of a live bot (ran into / through it)
##   vesk     within 0.55 m of Vesk
##   toward   walking, a bot within 8 m, and the person's own last ~0.5 m of travel heading at it (within ~45 deg)
##   stuck    walking (with a path) the whole last 1.5 s but moved under 0.25 m and at least 15 crowd frames (slow headless frames don't count)
##   jitter   walking and turned more than 100 deg one way, then more than 100 deg back, within 1 s
##   circle   walking and turned more than ~240 deg the same way within 1 s (circling a spot)
##   wall     standing on a cell the walk grid calls blocked, for over 0.5 s (queue slots left out)
##   inside   inside the fight's keep-clear area (docks105) for over 6 s (a run out of the 24 m zone can take ~5 s)
## Prints a "[panic209] tally" line when the zone clears or the run ends, with examples.

const WATCH_R := 40.0
const D105 := preload("res://scripts/level/docks105/fight_clear.gd")
var crowd: Node
var t := 0.0
var tick := 0.0
var tally := {"bot": 0, "vesk": 0, "toward": 0, "stuck": 0, "jitter": 0, "circle": 0, "wall": 0, "inside": 0, "samples": 0}
var ex := {}
var mem := {}      # person id -> { pos, hist: [[t, pos]], yaw_hist, wall_t, in_t, flags }
var done := false
var zone_id := ""
var zt := 0.0     # time in the zone; the first WARM s are skipped (loading frames are slow)
const WARM := 4.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--story-from="): zone_id = a.substr(13)
	Game.zone_cleared.connect(func(id): if id == zone_id: _report("zone cleared"))

func _exit_tree() -> void:
	_report("exit")

func _find() -> void:
	for n in get_tree().root.find_children("Crowd", "", true, false):
		if n.get("people") != null: crowd = n; return

func _physics_process(dt: float) -> void:
	if done: return
	t += dt
	if crowd == null:
		_find(); return
	var st = Game.story
	if st == null or not st.active or st.current_id() != zone_id: return
	zt += dt
	if zt < WARM: return
	tick -= dt
	if tick > 0.0: return
	tick = 0.25
	var pp: Vector3 = Game.player.global_position
	var bots: Array = crowd.bots
	for p in crowd.people:
		if p.state == "gone" or not p.node.visible: continue
		var pos: Vector3 = p.pos
		if pos.distance_to(pp) > WATCH_R: continue
		tally.samples += 1
		var id: int = p.node.get_instance_id()
		var m: Dictionary = mem.get(id, {})
		if m.is_empty(): m = {hist = [], yaws = [], wall_t = 0.0, in_t = 0.0, f = {}}; mem[id] = m
		(m.hist as Array).append([t, pos, Engine.get_process_frames(), p.state == "walk" and not p.want_path]); while (m.hist as Array).size() > 8: (m.hist as Array).pop_front()
		(m.yaws as Array).append([t, float(p.yaw)]); while (m.yaws as Array).size() > 5: (m.yaws as Array).pop_front()
		var nb := Vector3.INF; var nd := 1e9
		for b in bots:
			var d: float = (b as Vector3).distance_to(pos)
			if d < nd: nd = d; nb = b
		_flag(m, "bot", nd < 1.1 and absf(nb.y - pos.y) < 1.5, p, "d %.1f" % nd)
		_flag(m, "vesk", Vector2(pos.x - pp.x, pos.z - pp.z).length() < 0.55 and absf(pos.y - pp.y) < 1.5, p, "")
		var walking: bool = p.state == "walk"
		var h: Array = m.hist
		if walking and h.size() >= 3 and nd < 8.0:
			var old: Array = h[h.size() - 3]
			var mv: Vector3 = pos - (old[1] as Vector3); mv.y = 0.0
			var tb: Vector3 = nb - pos; tb.y = 0.0
			_flag(m, "toward", mv.length() > 0.5 and tb.length() > 0.01 and mv.normalized().dot(tb.normalized()) > 0.7, p, "bot %.1f m" % nd)
		else: _flag(m, "toward", false, p, "")
		var walked_all := h.size() >= 7
		if walked_all:
			for k in range(h.size() - 7, h.size()): if not h[k][3]: walked_all = false
		if walking and walked_all and Engine.get_process_frames() - int(h[h.size() - 7][2]) >= 15:
			var o: Array = h[h.size() - 7]
			var nxt := "-"
			if p.pi < (p.path as PackedVector3Array).size():
				var ly0: Dictionary = crowd.layers[p.layer]
				var np0: Vector3 = p.path[p.pi]
				var stepv: Vector3 = (np0 - pos); stepv.y = 0
				var probe: Vector3 = pos + stepv.normalized() * 0.3
				nxt = "next %.1f m walk %d hold %s" % [stepv.length(), crowd._walk_at(ly0, crowd._cell(ly0, probe)), (not crowd.d105.is_empty() and D105.hold(crowd, p, probe))]
			var crowdn := ""
			for q in crowd.people:
				if q != p and q.state != "gone" and (q.pos as Vector3).distance_to(pos) < 1.3: crowdn += "%s:%.1f " % [q.state, (q.pos as Vector3).distance_to(pos)]
			_flag(m, "stuck", (o[1] as Vector3).distance_to(pos) < 0.25, p, "nb[%s] want %s pi %d/%d %s" % [crowdn, p.want_path, p.pi, (p.path as PackedVector3Array).size(), nxt])
		else: _flag(m, "stuck", false, p, "")
		var y: Array = m.yaws
		var jit := false
		if walking and y.size() >= 5:
			var a0: float = y[0][1]; var a2: float = y[2][1]; var a4: float = y[4][1]
			var t1 := angle_difference(a0, float(y[1][1])) + angle_difference(float(y[1][1]), a2)
			var t2 := angle_difference(a2, float(y[3][1])) + angle_difference(float(y[3][1]), a4)
			jit = absf(t1) > deg_to_rad(100) and absf(t2) > deg_to_rad(100) and signf(t1) != signf(t2)
		var circ := false
		if walking and y.size() >= 5:
			var tot := 0.0
			for k in range(1, 5): tot += angle_difference(float(y[k - 1][1]), float(y[k][1]))
			circ = absf(tot) > 4.2
		_flag(m, "circle", circ, p, "")
		_flag(m, "jitter", jit, p, "yaw %s pi %d/%d want %s spd %.1f flee %s" % [str(y.map(func(e): return snappedf(e[1], 0.1))), p.pi, (p.path as PackedVector3Array).size(), p.want_path, p.speed, p.flee_from != Vector3.ZERO])
		var ly: Dictionary = crowd.layers[p.layer]
		var blocked: bool = crowd._walk_at(ly, crowd._cell(ly, pos)) == 0
		if blocked:     # queue slots are fixed spots, some on cells the grid calls blocked (not steering): left out
			for q in crowd.queue_slots:
				if _flat_d(q, pos) < 1.5: blocked = false; break
		if p.state == "queue": m.q_t = t
		if t - float(m.get("q_t", -99.0)) < 3.0: blocked = false     # just left the queue (its way to a slot is not on the grid)
		m.wall_t = m.wall_t + 0.25 if blocked else 0.0
		_flag(m, "wall", m.wall_t > 0.5, p, "")
		var inside: bool = not crowd.d105.is_empty() and D105.blocked(crowd, pos)
		m.in_t = m.in_t + 0.25 if inside else 0.0
		_flag(m, "inside", m.in_t > 6.0, p, "state %s" % p.state)

static func _flat_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## counts each person once per episode (the flag going on), with a few example spots
func _flag(m: Dictionary, k: String, on: bool, p: Dictionary, extra: String) -> void:
	var was: bool = m.f.get(k, false)
	m.f[k] = on
	if on and not was:
		tally[k] += 1
		if not ex.has(k): ex[k] = []
		if (ex[k] as Array).size() < 10: (ex[k] as Array).append("%s %s %s" % [(p.pos as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), p.state, extra])

func _report(why: String) -> void:
	if done: return
	done = true
	print("[panic209] tally %s (%s, %.0f s watched, frames %d phys %d): %s" % [zone_id, why, t, Engine.get_process_frames(), Engine.get_physics_frames(), tally])
	print("[panic209] steering ", load("res://scripts/level/panic209/panic209.gd").stats, " on ", load("res://scripts/level/panic209/panic209.gd").ON)
	for k in ex: print("[panic209]   %s e.g. %s" % [k, ex[k]])
