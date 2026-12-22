extends Node
## occl363 (H162, 2026-12-13): sounds behind walls sound behind walls. `--no-occl363` = off (and on phones it is off).
## See /mnt/project-files/manager/occl363/report.md.
##
## Godot has no occlusion: a world sound on the far side of a building, a deck or a container stack was heard at full
## clarity. This pass casts a ray from the listener (the camera) to each audible 3D world sound at a low rate; when
## the line is blocked by level geometry (layer 1) it casts two more, offset, to tell "round a corner" from "behind
## a wall". The player is then moved to one of two muffle buses that send into its own bus, so every existing
## setting (unit size, reach, ducking, reverb, audio_space cover low-pass on Amb) still applies on top:
##   lite  (partly blocked):  low-pass 2.8 kHz, -2.5 dB
##   heavy (fully blocked):   low-pass 1.0 kHz, -7 dB
## Nothing ever cuts out: a blocked sound is only filtered and lowered. A level change needs two reads in a row
## (no flutter when the camera grazes an edge) and a one-shot from Snd's pool is judged the moment it starts.
## Enemy warnings and enemy hums (ears326's list, anything riding a bot) never go past "lite": they stay readable.
## Players are found once and then through SceneTree.node_added (no tree scans); about 8 players are checked a
## frame, nearest first, and a check is one ray unless that ray is blocked.
const P501 := preload("res://scripts/level/perf501/perf501.gd")
const Device := preload("res://scripts/device.gd")
const E326 := preload("res://scripts/level/ears326/ears326.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-occl363")
static var inst: Node = null

const BUSES := {
	"World": ["World363L", "World363H"],
	"Amb": ["Amb363L", "Amb363H"],
}
const LITE := [2800.0, -2.5]
const HEAVY := [1000.0, -7.0]
const PER_FRAME := 8
const EVERY := 0.25           # s between checks of one player
const OFFS := [Vector3(0.9, 0.5, 0.0), Vector3(-0.9, 0.5, 0.0)]   # side rays, across the line of sight (see _side)
const NEAR_END := 0.8         # the last bit of the line (the emitter's own housing) does not count

var players: Array = []       # AudioStreamPlayer3D
var st := {}                  # instance id -> [level, want, reads, next_t, orig bus]
var _i := 0
var _t := 0.0
var cost_us := 0
var frames := 0
var rays := 0
var changes := 0
var cost_on := false

static func usable() -> bool:
	return ON and not Device.phone()

func _ready() -> void:
	inst = self
	process_priority = 200
	cost_on = OS.get_cmdline_user_args().has("--occl363-cost")
	for b in BUSES:
		var src := AudioServer.get_bus_index(b)
		if src < 0: continue
		_bus(BUSES[b][0], b, LITE)
		_bus(BUSES[b][1], b, HEAVY)
	for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): players.append(p)
	get_tree().node_added.connect(_added)

func _exit_tree() -> void:
	if inst == self: inst = null
	# leave no player on a bus that may go away with us
	for p in players:
		if is_instance_valid(p): _bus_to(p, 0)

func _bus(name_: String, send: String, fx: Array) -> void:
	var i := AudioServer.get_bus_index(name_)
	if i < 0:
		AudioServer.add_bus(AudioServer.bus_count); i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, name_)
		var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = fx[0]; lp.resonance = 0.3
		AudioServer.add_bus_effect(i, lp)
		var am := AudioEffectAmplify.new(); am.volume_db = fx[1]
		AudioServer.add_bus_effect(i, am)
	AudioServer.set_bus_send(i, send)

func _added(n: Node) -> void:
	if n is AudioStreamPlayer3D: players.append(n)

var _heard := {}      # perf501: players (instance ids) whose record may need clearing once they stop
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_t += dt
	var cam := get_viewport().get_camera_3d()
	if cam != null and not players.is_empty():
		var ear := cam.global_position
		var space := cam.get_world_3d().direct_space_state
		var done := 0
		var tries := 0
		while done < PER_FRAME and tries < mini(players.size(), 40):
			tries += 1
			_i = (_i + 1) % players.size()
			var p = players[_i]
			if not is_instance_valid(p) or not (p as Node).is_inside_tree():
				players.remove_at(_i); st.erase(p.get_instance_id() if is_instance_valid(p) else 0)
				if players.is_empty(): break
				_i = _i % players.size(); continue
			var a := p as AudioStreamPlayer3D
			if P501.ON and not a.playing and not _heard.has(a.get_instance_id()): continue      # perf501: silent since its record was cleared
			var s: Array = st.get(a.get_instance_id(), [0, 0, 0, 0.0, false, Vector3.INF])
			if not a.playing:
				if int(s[0]) != 0: _bus_to(a, 0); s[0] = 0; s[1] = 0; s[2] = 0
				s[4] = false
				st[a.get_instance_id()] = s
				_heard.erase(a.get_instance_id())
				continue
			_heard[a.get_instance_id()] = true
			if _t < float(s[3]): continue
			s[3] = _t + EVERY
			# a sound that has just started (a flyby, another system's one-shot pool) is judged at once
			# ... and so is one on the move (a passing ship, a lift): its line changes faster than two reads
			var fresh := not bool(s[4]) or (s[5] as Vector3).distance_to(a.global_position) > 3.0
			s[4] = true
			s[5] = a.global_position
			st[a.get_instance_id()] = s
			_judge(a, s, ear, space, fresh)
			done += 1
	if cost_on:
		cost_us += Time.get_ticks_usec() - t0
		frames += 1

## Snd._play3 calls this as a pooled one-shot starts: judged now, applied at once (no two-read wait)
static func at_play(p: AudioStreamPlayer3D) -> void:
	if inst == null or not is_instance_valid(inst) or not usable(): return
	var cam := p.get_viewport().get_camera_3d() if p.is_inside_tree() else null
	if cam == null: return
	var s: Array = inst.st.get(p.get_instance_id(), [0, 0, 0, 0.0, false, Vector3.INF])
	s[3] = inst._t + EVERY
	s[4] = true
	inst.st[p.get_instance_id()] = s
	inst._heard[p.get_instance_id()] = true
	inst._judge(p, s, cam.global_position, cam.get_world_3d().direct_space_state, true)

func _judge(a: AudioStreamPlayer3D, s: Array, ear: Vector3, space: PhysicsDirectSpaceState3D, now: bool) -> void:
	var src := a.global_position
	var d := ear.distance_to(src)
	var want := 0
	if d < a.max_distance or a.max_distance <= 0.0:
		want = level(space, ear, src, own_body(a))
		rays += 1 if want == 0 else 3
	if want > 1 and _warning(a): want = 1
	if now or want == int(s[1]):
		s[2] = int(s[2]) + 1
	else:
		s[1] = want; s[2] = 1
	if (now or int(s[2]) >= 2) and want != int(s[0]):
		_bus_to(a, want); s[0] = want; changes += 1
	s[1] = want

## 0 clear, 1 partly blocked, 2 fully blocked: the centre line first; the two side lines only when it is blocked
static func level(space: PhysicsDirectSpaceState3D, ear: Vector3, src: Vector3, own: Array = []) -> int:
	if not _blocked(space, ear, src, own): return 0
	var side := _side(ear, src)
	var n := 1
	for o in OFFS:
		var off: Vector3 = side * (o as Vector3).x + Vector3(0, (o as Vector3).y, 0)
		if _blocked(space, ear + off, src + off, own): n += 1
	return 2 if n >= 3 else 1

static func _side(ear: Vector3, src: Vector3) -> Vector3:
	var f := src - ear; f.y = 0.0
	if f.length() < 0.01: return Vector3.RIGHT
	return f.normalized().cross(Vector3.UP)

static func _blocked(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, own: Array = []) -> bool:
	var v := b - a
	var l := v.length()
	if l <= NEAR_END + 0.3: return false
	var q := PhysicsRayQueryParameters3D.create(a, a + v * ((l - NEAR_END) / l), 1)
	q.hit_back_faces = false
	var ex: Array[RID] = []
	for r in own: ex.append(r)
	if Game.player != null and is_instance_valid(Game.player): ex.append(Game.player.get_rid())
	q.exclude = ex
	return not space.intersect_ray(q).is_empty()

## the body a sound rides on (a lift's deck, a machine's housing) never hides its own sound
static func own_body(a: Node) -> Array:
	var q: Node = a.get_parent()
	for i in 4:
		if q == null: break
		if q is CollisionObject3D: return [(q as CollisionObject3D).get_rid()]
		q = q.get_parent()
	return []

func _warning(a: AudioStreamPlayer3D) -> bool:
	var k := String(a.get_meta("n", ""))
	if k != "":
		for w in E326.WARN: if k.begins_with(w): return true
	# anything riding an enemy (a hornet's hum, a one-shot ears326 put on its bot)
	var q: Node = a.get_parent()
	for i in 3:
		if q == null: break
		if q.is_in_group(&"bots") or q.is_in_group(&"boss"): return true
		q = q.get_parent()
	return false

func _bus_to(a: AudioStreamPlayer3D, lv: int) -> void:
	var o: String = String(a.get_meta("o363", ""))
	if o == "":
		if lv == 0: return
		o = String(a.bus)
		if not BUSES.has(o): return          # a player on another bus (UI, A308Probe, Voice) is left alone
		a.set_meta("o363", o)
	a.bus = StringName(o) if lv == 0 else StringName(BUSES[o][lv - 1])
