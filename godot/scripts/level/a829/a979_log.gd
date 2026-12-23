extends Node
## a979 dev tool (`--a979=<abs tsv>`): runs beside anything that plays the game (a job test, a City Run probe, the boss bot) and writes every
## looping sound that is on: from when to when, what was going on then, and for how long its owner was hidden or its hero loop held a frozen Vesk.
## One-shots longer than 3 s are written too (kind "long"). Read by manager/a979/hang.py.
var f: FileAccess
var t := 0.0
var tick := 0.0
var on := {}          # player instance id -> open row
var gone_ctx := ""
var boss: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 90000
	for a in OS.get_cmdline_user_args(): if a.begins_with("--a979="): f = FileAccess.open(a.substr(7), FileAccess.WRITE)
	f.store_line("kind\tname\tpath\tt0\tt1\tctx0\tctx1\thidden\tfrozen\tmaxdb\tend\thidden_nearest")
	get_tree().node_added.connect(func(n): if n.get_script() and n.get_script().resource_path == "res://scripts/cranebot.gd": boss = n)
	tree_exiting.connect(func(): for id in on.keys(): _close(id, "quit"))

static func looped(s: AudioStream) -> bool:
	if s == null: return false
	if s is AudioStreamWAV: return s.loop_mode != AudioStreamWAV.LOOP_DISABLED
	return s.get("loop") == true

func _ctx() -> String:
	var o: Array = []
	var J: Node = Game.main.get_node_or_null("SideJobs") if Game.main else null
	if J and not J.run.is_empty(): o.append("job:%s/%s" % [J.run.id, J.run.phase])
	var R = load("res://scripts/level/roam496/roam496.gd").inst
	if R and is_instance_valid(R) and not R.run.is_empty(): o.append("run:%s/%s" % [R.run.id, R.run.phase])
	if boss and is_instance_valid(boss) and boss.visible and boss.state != "off": o.append("boss:%s" % boss.state)
	if Game.input_locked: o.append("locked")
	return "+".join(o) if not o.is_empty() else "-"

func _physics_process(dt: float) -> void:
	t += dt; tick += dt
	if OS.get_cmdline_user_args().has("--a979-jam") and boss and is_instance_valid(boss): _jam(dt)
	if tick < 0.1 or Game.level == null or Game.player == null: return
	var step := tick; tick = 0.0
	var c := _ctx()
	if c != gone_ctx: f.store_line("ctx\t%s\t\t%.1f" % [c, t]); f.flush(); gone_ctx = c
	var frozen: bool = not Game.player.can_process() and not get_tree().paused
	var seen := {}
	for k in ["AudioStreamPlayer3D", "AudioStreamPlayer"]:
		for p in _players(k):
			if not is_instance_valid(p) or not p.playing or p.stream_paused or p.volume_db < -35.0: continue
			var lp := looped(p.stream)
			if not lp and p.stream.get_length() < 3.0: continue
			if p is AudioStreamPlayer and (String(p.bus).begins_with("Music") or String(p.bus) == "Voice"): continue
			if p is AudioStreamPlayer3D and p.global_position.y > 5000.0: continue
			var id: int = p.get_instance_id(); seen[id] = true
			var nm := _name(p)
			if on.has(id) and on[id].nm != nm: _close(id, "other sound")
			if not on.has(id): on[id] = {k = ("loop" if lp else "long"), nm = nm, path = str(p.get_path()).trim_prefix("/root/"), t0 = t, c0 = c, hid = 0.0, near = 999.0, fro = 0.0, db = -99.0}
			var r: Dictionary = on[id]
			r.t1 = t; r.c1 = c; r.db = maxf(r.db, p.volume_db)
			if not _shown(p):
				r.hid += step
				var cam := get_viewport().get_camera_3d()
				if p is AudioStreamPlayer3D and cam: r.near = minf(r.near, cam.global_position.distance_to(p.global_position))
			if frozen: r.fro += step
	for id in on.keys():
		if not seen.has(id): _close(id, "stopped" if is_instance_id_valid(id) else "freed")

var _lists := {}; var _next := {}
func _players(k: String) -> Array:      # searched once a second, new ones come in through node_added
	if not _next.has(k):
		_next[k] = true; _lists[k] = get_tree().root.find_children("*", k, true, false)
		if _next.size() == 1: get_tree().node_added.connect(func(n): if n is AudioStreamPlayer3D or n is AudioStreamPlayer: _lists.get_or_add(n.get_class(), []).append(n))
	_lists[k] = _lists[k].filter(func(n): return is_instance_valid(n))
	return _lists[k]

func _name(p: Node) -> String:
	if p.stream.resource_path != "": return p.stream.resource_path.get_file().get_basename()
	for n in Snd.loops: if Snd.loops[n] == p: return n
	for n in Snd._loop_streams: if Snd._loop_streams[n] == p.stream: return n
	return "?%.2fs" % p.stream.get_length()

func _shown(p: Node) -> bool:
	var q := p.get_parent()
	while q:
		if q is Node3D: return q.is_visible_in_tree()
		q = q.get_parent()
	return true

func _close(id: int, how: String) -> void:
	var r: Dictionary = on[id]; on.erase(id)
	f.store_line("%s\t%s\t%s\t%.1f\t%.1f\t%s\t%s\t%.1f\t%.1f\t%.0f\t%s\t%.1f" % [r.k, r.nm, r.path, r.t0, r.t1, r.c0, r.c1, r.hid, r.fro, r.db, how, r.near]); f.flush()

## --a979-jam (with --enemy-test=boss): the jib jams in the deck three times: let go in its own time, cut short by a stun, cut short by the last hit
var jam := 0
var jam_t := 0.0
func _jam(dt: float) -> void:
	jam_t += dt
	if boss.state == "jib_stuck":
		if jam_t > 1.5 and jam == 2: boss._kit_stun(1.0) if boss.has_method("_kit_stun") else boss.set("state", "stunned")
		elif jam_t > 1.5 and jam == 3: boss.damage(99999.0, boss.global_position + Vector3.UP * 3.0, Vector3.RIGHT)
	elif boss.state == "idle" and jam < 3 and jam_t > 4.0:
		jam += 1; jam_t = 0.0; boss.phase = 2; boss._after_sweep(1.0); print("[a979] jam %d, state %s" % [jam, boss.state])
