extends Node
## ears326 logger (`--ears326-log`, with `--enemy-test=zone --story-from=<zone> --et-bot` or a story run): every enemy that
## hits Vesk or closes in on him (inside CLOSE m) while it is off screen is an event. For each, the WIN s before it are
## searched for that enemy's own sounds (Snd's 3D one-shot pool and any 3D player riding on the enemy):
##   heard    one of them reached the listener ABOVE dB over the music + voice + ambience bed (estimate: volume, bus chain,
##            the file's active RMS from mix233's rms.json, inverse-distance roll-off, as mix233_log)
##   quiet    it played, but under that line (too far, too soft, or masked by the bed)
##   stolen   it was cut before its end by another sound taking its pool player (the 32-voice one-shot pool)
##   elsewhere it played, but from more than AWAY m from where the enemy now is (a pool one-shot left behind by a mover)
##   silent   nothing at all
## Prints one "[ears326] event" line each and, at exit or `--ears326-secs`, "[ears326] summary" per kind of enemy.
## `--ears326-trace=<name>` prints every start of that sound with its estimate.

const WIN := 2.5
const CLOSE := 4.0
const ABOVE := -6.0      # dB over the bed (music + voice + ambience) still counted as heard
const FLOOR := -48.0     # and never below this at the listener
const AWAY := 5.0
const BED := ["Music", "Voice", "Amb"]

var rms := {}
var t := 0.0
var secs := -1.0
var trace := ""
var hist := {}           # bot id -> Array of [t, name, est_db, margin, pos, stolen]
var near := {}           # bot id -> was inside CLOSE
var cool := {}           # bot id -> t of its last close-in event
var pool_own := {}          # pool player id -> [bot id, name, t0, length]
var _pos := {}
var _stream := {}
var bed_db := -80.0
var bed_t := -1.0
var events: Array = []
var recent: Array = []   # every enemy-own pool start: [t, name, est, margin, pos, ""]
var hit_from := Vector3.INF
var per := {}
var margins: Array = []            # kind -> {heard, quiet, stolen, elsewhere, silent}
var zone := ""
var done := false
var hold := false        # `--ears326-hold`: the zone autoplayer stands still (camera fixed), so bots come from every side
var et: Node = null
var spin_t := 0.0
const SPIN := 5.0
const OWN_SKIP := ["explode_small", "explode_sub", "chars_bot_break", "melee_hit", "bolt_hit", "debris", "nut_", "armor_tink", "armor_crack", "crate_break", "hr_", "impact_", "blaster"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 900
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ears326-secs="): secs = float(a.get_slice("=", 1))
		if a.begins_with("--ears326-trace="): trace = a.get_slice("=", 1)
		if a.begins_with("--story-from="): zone = a.substr(13)
		if a == "--ears326-hold": hold = true
	var f := FileAccess.open("res://scripts/level/mix233/rms.json", FileAccess.READ)
	if f: rms = JSON.parse_string(f.get_as_text())
	Game.player_hit_from.connect(_hit)

static func _bus_db(bus: StringName) -> float:
	var db := 0.0
	var i := AudioServer.get_bus_index(bus)
	var guard := 0
	while i >= 0 and guard < 8:
		db += AudioServer.get_bus_volume_db(i)
		if AudioServer.is_bus_mute(i): return -200.0
		for k in AudioServer.get_bus_effect_count(i):
			var e := AudioServer.get_bus_effect(i, k)
			if e is AudioEffectAmplify and AudioServer.is_bus_effect_enabled(i, k): db += (e as AudioEffectAmplify).volume_db
		if i == 0: break
		i = AudioServer.get_bus_index(AudioServer.get_bus_send(i)); guard += 1
	return db

static func top_bus(bus: StringName) -> String:
	var i := AudioServer.get_bus_index(bus)
	var guard := 0
	while i > 0 and guard < 8:
		var nm := String(AudioServer.get_bus_name(i))
		if nm in ["Music", "SFX", "Amb", "World", "Voice"]: return nm
		i = AudioServer.get_bus_index(AudioServer.get_bus_send(i)); guard += 1
	return "Master"

func _ear() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else Game.player.global_position

func est(p: Node, nm: String) -> float:
	var r: Array = rms.get(nm, [-22.0, -10.0, 1.0])
	var db: float = p.volume_db + _bus_db(p.bus) + float(r[0])
	if p is AudioStreamPlayer3D:
		var q := p as AudioStreamPlayer3D
		var d: float = maxf(_ear().distance_to(q.global_position), 0.1)
		if q.max_distance > 0.0 and d > q.max_distance: return -200.0
		var g := q.unit_size / d
		if q.max_distance > 0.0: g *= maxf(0.0, 1.0 - d / q.max_distance)
		if g <= 0.0: return -200.0
		if q.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED: db += minf(linear_to_db(g), 0.0)
	return db

func _file(s: AudioStream) -> String:
	return s.resource_path.get_file().get_basename() if s and s.resource_path != "" else ""

func _bed() -> void:
	var pw := 0.0
	for p in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		if not p.playing or p.stream == null: continue
		if not (top_bus(p.bus) in BED): continue
		if p.stream is AudioStreamWAV and top_bus(p.bus) == "Voice": continue
		var nm := _file(p.stream)
		if nm == "" and p.has_meta("n"): nm = str(p.get_meta("n"))
		pw += pow(10.0, est(p, nm) / 10.0)
	bed_db = 10.0 * log(maxf(pw, 1e-12)) / log(10.0)

func _bots() -> Array:
	return get_tree().get_nodes_in_group("bots").filter(func(b): return is_instance_valid(b) and not b.get("dead")) \
		+ get_tree().get_nodes_in_group("boss").filter(func(b): return is_instance_valid(b) and b is Node3D)

func _kind(b: Node) -> String:
	if b.is_in_group("boss"): return "crane_bot"
	var k := String(b.get_script().resource_path.get_file().get_basename()).trim_prefix("enemy_") if b.get_script() else b.get_class()
	if k == "roller" and b.get("armor") != null and float(b.get("armor")) > 0.0: k = "plated"
	return k

func _center(b: Node3D) -> Vector3:
	return b.center() if b.has_method("center") else b.global_position + Vector3(0, 0.8, 0)

func _physics_process(dt: float) -> void:
	if done or Game.player == null: return
	t += dt
	if secs > 0.0 and t >= secs: _summary(); get_tree().quit(); return
	if t - bed_t > 0.25: bed_t = t; _bed()
	if hold and Game.story and Game.story.active: _hold()
	var bots := _bots()
	# one-shot pool: fresh starts are booked to the bot they were played on
	for p: AudioStreamPlayer3D in Snd.pool3:
		var id := p.get_instance_id()
		if not p.playing:
			_pos.erase(id); continue
		var pos := p.get_playback_position()
		var fresh: bool = _stream.get(id) != p.stream or pos + 0.01 < float(_pos.get(id, 0.0))
		_pos[id] = pos; _stream[id] = p.stream
		if not fresh: continue
		var nm: String = str(p.get_meta("n", _file(p.stream)))
		# the sound it replaced, if that one had not finished
		if pool_own.has(id):
			var o: Array = pool_own[id]
			if t - float(o[2]) < float(o[3]) - 0.05:
				var h: Array = hist.get(o[0], [])
				for e in h: if e[1] == o[1] and absf(float(e[0]) - float(o[2])) < 0.01: e[5] = nm
			pool_own.erase(id)
		var skip := false
		for k in OWN_SKIP: if nm.begins_with(k): skip = true
		var best: Node3D = null; var bd := 2.5
		for b: Node3D in ([] if skip else bots):    # (hits on it, its death, Vesk's shots: not the enemy's own warning)
			var d := b.global_position.distance_to(p.global_position)
			var d2 := _center(b).distance_to(p.global_position)
			if minf(d, d2) < bd: bd = minf(d, d2); best = b
		var e := est(p, _file(p.stream) if _file(p.stream) != "" else nm)
		if trace != "" and nm.begins_with(trace): print("[ears326] trace %.2f %s est %.1f bed %.1f at %.1f m" % [t, nm, e, bed_db, _ear().distance_to(p.global_position)])
		if not skip: recent.append([t, nm, e, e - bed_db, p.global_position, ""])
		if best == null: continue
		var bid := best.get_instance_id()
		var l: Array = hist.get(bid, [])
		l.append([t, nm, e, e - bed_db, p.global_position, ""])
		hist[bid] = l
		pool_own[id] = [bid, nm, t, p.stream.get_length() / maxf(p.pitch_scale, 0.1) if p.stream else 0.5]
	# 3D players riding on the bots (loops, hums)
	for b: Node3D in bots:
		for c in b.find_children("*", "AudioStreamPlayer3D", true, false):
			var q := c as AudioStreamPlayer3D
			if not q.playing or q.stream == null: continue
			var nm := _file(q.stream)
			if nm == "": nm = "loop:" + String(q.name)
			var e := est(q, nm)
			var l: Array = hist.get(b.get_instance_id(), [])
			l.append([t, nm, e, e - bed_db, q.global_position, ""])
			hist[b.get_instance_id()] = l
	while recent.size() > 0 and t - float(recent[0][0]) > WIN + 0.5: recent.pop_front()
	# trim, close-in events
	var cam := get_viewport().get_camera_3d()
	var pp: Vector3 = Game.player.global_position
	for b: Node3D in bots:
		var bid := b.get_instance_id()
		var l: Array = hist.get(bid, [])
		while l.size() > 0 and t - float(l[0][0]) > WIN + 0.5: l.pop_front()
		var d := b.global_position.distance_to(pp)
		var was: bool = near.get(bid, true)
		near[bid] = d < CLOSE
		if d < CLOSE and not was and t - float(cool.get(bid, -99.0)) > 5.0 and not _on_screen(cam, b):
			cool[bid] = t
			_event("close", b)

func _hold() -> void:
	if et == null:
		for c in get_tree().root.find_children("*", "Node", true, false):
			if c.get_script() and String(c.get_script().resource_path).ends_with("zz_enemy_test.gd"): et = c; break
		if et == null: return
	if et.process_mode != Node.PROCESS_MODE_DISABLED:
		et.process_mode = Node.PROCESS_MODE_DISABLED
		for a in InputMap.get_actions():
			if not String(a).begins_with("ui_") and Input.is_action_pressed(a): Input.action_release(a)
	if Game.combat and Game.combat.hull < Game.combat.max_hull: Game.combat.hull = Game.combat.max_hull
	# turn the view a third of the way round every SPIN s: the fight ends up behind and beside him in turn
	spin_t += get_physics_process_delta_time()
	if spin_t >= SPIN and Game.cam and "yaw" in Game.cam:
		spin_t = 0.0
		Game.cam.yaw = wrapf(float(Game.cam.yaw) + TAU / 3.0, -PI, PI)
		Game.player.face_yaw = Game.cam.yaw

func _on_screen(cam: Camera3D, b: Node3D) -> bool:
	if cam == null: return true
	var c := _center(b)
	if not cam.is_position_in_frustum(c): return false
	var v := cam.unproject_position(c)
	var r := get_viewport().get_visible_rect()
	return r.grow(-r.size.x * 0.04).has_point(v)

func _hit(from: Vector3) -> void:
	if done or Game.input_locked: return
	var best: Node3D = null; var bd := 25.0
	for b: Node3D in _bots():
		var d := minf(b.global_position.distance_to(from), _center(b).distance_to(from))
		if b.is_in_group("boss"): d = minf(d, 6.0)   # (the boss's hits come from its arms, metres from its centre)
		if d < bd: bd = d; best = b
	if best == null: return
	if _on_screen(get_viewport().get_camera_3d(), best): _book(_kind(best), "on_screen"); return
	hit_from = from
	_event("hit", best)
	hit_from = Vector3.INF

func _where(b: Node3D) -> String:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return "?"
	var to := _center(b) - cam.global_position
	var fwd := -cam.global_transform.basis.z
	var flat := Vector3(to.x, 0, to.z)
	if to.y > 3.0 and flat.length() < to.y * 1.5: return "above"
	var dot := Vector3(fwd.x, 0, fwd.z).normalized().dot(flat.normalized())
	if dot < -0.3: return "behind"
	return "side" if dot < 0.7 else "edge"

func _walled(b: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(_ear(), _center(b)); q.collision_mask = 1
	q.exclude = [Game.player.get_rid()]
	var h := Game.player.get_world_3d().direct_space_state.intersect_ray(q)
	return not h.is_empty() and h.collider != b and not (h.collider is Node and b.is_ancestor_of(h.collider))

func _event(kind: String, b: Node3D) -> void:
	var l: Array = (hist.get(b.get_instance_id(), []) as Array).duplicate()
	if hit_from != Vector3.INF:   # a shot: its own sound started where it was fired from
		for e in recent: if (e[4] as Vector3).distance_to(hit_from) < 2.5: l.append(e)
	var res := "silent"
	var best: Array = []
	var any := false
	for e in l:
		if t - float(e[0]) > WIN: continue
		any = true
		if best.is_empty() or float(e[3]) > float(best[3]): best = e
	if any:
		var heard_ok: bool = float(best[3]) >= ABOVE and float(best[2]) >= FLOOR
		if str(best[5]) != "" : res = "stolen"
		elif heard_ok and _left_behind(best, b): res = "elsewhere"
		elif heard_ok: res = "heard"
		else: res = "quiet"
	var k := _kind(b)
	_book(k, res)
	if any: margins.append(float(best[3]))
	var row := "[ears326] event %s %s %s %s d %.1f m %s%s | best %s" % [zone, kind, k, _where(b), b.global_position.distance_to(Game.player.global_position), res,
		" walled" if _walled(b) else "",
		("%s est %.1f dB, %+.1f over bed %.1f, %.1f s before, %.1f m from it%s" % [best[1], best[2], best[3], bed_db, t - float(best[0]), (best[4] as Vector3).distance_to(_center(b)), (" cut by " + str(best[5])) if str(best[5]) != "" else ""]) if any else "nothing in %.1f s (bed %.1f)" % [WIN, bed_db]]
	print(row)
	events.append(row)

## a pool one-shot still sounding at the event, from where the enemy was, AWAY m or more from where it is now
func _left_behind(e: Array, b: Node3D) -> bool:
	for p: AudioStreamPlayer3D in Snd.pool3:
		if not p.playing: continue
		if str(p.get_meta("n", "")) != str(e[1]): continue
		if p.global_position.distance_to(_center(b)) > AWAY and p.global_position.distance_to(e[4]) < 0.5: return true
	return false

func _book(k: String, res: String) -> void:
	var d: Dictionary = per.get(k, {})
	d[res] = int(d.get(res, 0)) + 1
	per[k] = d

func _summary() -> void:
	if done: return
	done = true
	var tot := {}
	for k in per:
		print("[ears326] summary %s %s: %s" % [zone, k, per[k]])
		for r in per[k]: tot[r] = int(tot.get(r, 0)) + int(per[k][r])
	margins.sort()
	print("[ears326] summary %s all: %s | best margin over bed: median %.1f dB, quartiles %.1f / %.1f (n %d)" % [zone, tot,
		margins[margins.size() / 2] if margins.size() > 0 else -99.0, margins[margins.size() / 4] if margins.size() > 0 else -99.0, margins[margins.size() * 3 / 4] if margins.size() > 0 else -99.0, margins.size()])

func _exit_tree() -> void:
	_summary()
