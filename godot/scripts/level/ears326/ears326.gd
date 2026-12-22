extends Node
## ears326: hearing enemies you can't see (level 1). `--no-ears326` turns it off; `--ears326-log` (ears326_log.gd)
## books every off-screen hit / close-in and whether that enemy's own sound reached the player first.
##
## Found with the logger (every fight, Vesk standing still with the view turned a third of the way round every 5 s):
##  - HUM    the hornets' hover hum (audio_director, drone_hum -14 dB, unit 2.5 m, gone at 22 m) was 12-25 dB under the
##           music/voice bed at the 7-10 m they shoot from: most off-screen hornet hits came with nothing to hear.
##           The hum keeps its level up close but rolls off gentler (unit 5 m, range 30 m): about +7 dB at 8 m.
##  - FOLLOW Snd.at one-shots stay where they started: a roller's roll / rev / hop and a hornet's buzz were left
##           behind as the bot moved on (a roller closing from behind sounded 4 m back, then nothing). An enemy's own
##           movement and warning sounds now ride on it until they end (hits on it, its death and Vesk's shots stay put).
##  - WARN   an enemy's warning/approach one-shot (aim buzz, lock, wind-up, roll, fuse...) that starts off screen (or hugging the
##           frame edge) rolls off
##           gentler (unit 12 m) and is lifted up to 8 dB, capped so no file goes past -20 dB RMS + level (the loud
##           hornet shot and fuse get no lift). On screen everything plays exactly as before.
##  - HUM+   a hornet off screen and within 20 m hums 6 dB up (eased), back to normal once in view.
## Not changed: no enemy sound was cut by the 32-voice one-shot pool and none is 2D; walls don't muffle anything
## (Godot has no occlusion), which keeps enemies behind cover audible - left so.

const HUM_UNIT := 5.0
const HUM_MAX := 30.0
const RIDE := 1.6          # a one-shot that starts within this of a bot rides on it
const STAY := ["explode", "chars_bot_break", "melee_hit", "bolt_hit", "debris", "nut_", "armor_", "crate_break", "hr_", "impact_", "blaster", "bot_chat", "crane_"]

## an enemy's warning and approach sounds (Snd.at one-shots): off screen they roll off gentler and sit WARN_DB up
const WARN := ["hornet_buzz", "hornet_shot", "hook_lock", "enemy_windup_", "roller_fuse", "roller_roll", "chars_roller_wake", "chars_roller_hop",
	"a35_roller_rev", "chars_hornet_dive", "crew_whistle", "chars_crew_grumble", "crane_warn", "patch_chirp", "patch_tape_shoot", "welder_torch_flare", "bot_spawn"]
const POOL_UNIT := 8.0      # Snd's pool default
const WARN_UNIT := 12.0
const WARN_DB := 8.0        # most a warning is lifted off screen...
const WARN_CAP := -20.0     # ...but never past this file-RMS + level (hornet_shot, roller_fuse are loud already: no lift)
const WARN_UNKNOWN := 3.0   # a sound mix233 has no RMS for
const HUM_OFF_DB := 6.0     # a hornet's hum, off screen and within HUM_NEAR m, sits this much up (eased)
const HUM_NEAR := 20.0
## each warning file's active RMS (mix233 rms.json, quietest variant), kept here so builds need no json
const RMS := {"a35_roller_rev": -21.0, "bot_spawn": -19.5, "chars_crew_grumble": -13.2, "chars_hornet_dive": -21.6, "chars_roller_hop": -15.9, "chars_roller_wake": -16.6, "crane_warn": -12.1, "crew_whistle": -17.9, "enemy_windup_charge": -14.7, "enemy_windup_hornet": -16.2, "enemy_windup_lunge": -15.9, "enemy_windup_rivet": -16.3, "enemy_windup_slam": -15.8, "enemy_windup_throw": -19.3, "hook_lock": -19.3, "hornet_buzz": -28.1, "hornet_shot": -14.6, "patch_chirp": -20.0, "patch_tape_shoot": -22.3, "roller_fuse": -9.7, "roller_roll": -24.3, "welder_torch_flare": -17.6}

static var _on := -1
static func on() -> bool:
	if _on < 0: _on = 0 if OS.get_cmdline_user_args().has("--no-ears326") else 1
	return _on == 1

var ride := {}            # pool player id -> [player, bot, offset, stream]
var _pos := {}
var _stream := {}
var scan_t := 0.0
var hums: Array = []      # [player, base dB, hornet]

## Snd._play3 calls this for every 3D one-shot (after it set the stream and level): an enemy warning sound that starts
## off screen gets the gentler roll-off and WARN_DB; everything else (and anything on screen) plays as before.
static func shape(p: AudioStreamPlayer3D, key: String) -> void:
	p.unit_size = POOL_UNIT
	if not on(): return
	var id := p.get_instance_id()      # o696: started: the follower looks at it
	if _live.has(id): _live[id][1] = true; _live[id][3] = Engine.get_physics_frames()
	else: _live[id] = [p, true, false, Engine.get_physics_frames(), 0.0]
	var warn := false
	for k in WARN: if key.begins_with(k): warn = true; break
	if not warn: return
	var cam := p.get_viewport().get_camera_3d() if p.is_inside_tree() else null
	if cam == null or seen(cam, p.global_position): return
	p.unit_size = WARN_UNIT
	var base := key
	if not RMS.has(base) and base.length() > 2 and base[-2] == "_": base = base.left(-2)
	var lift := WARN_UNKNOWN
	if RMS.has(base): lift = clampf(WARN_CAP - (float(RMS[base]) + p.volume_db), 0.0, WARN_DB)
	p.volume_db += lift

## o696: a pool player begun outside Snd._play3 (boom368 starts far and stacked hits late)
static func again(p: AudioStreamPlayer3D) -> void:
	var l = _live.get(p.get_instance_id())
	if l != null: l[1] = true; l[3] = Engine.get_physics_frames()

## on screen = in front and inside the middle of the frame (an enemy hugging the frame edge is easy to miss: it counts as off)
const EDGE := 0.08
static func seen(cam: Camera3D, at: Vector3) -> bool:
	if not cam.is_position_in_frustum(at): return false
	var r := cam.get_viewport().get_visible_rect().size
	var s := cam.unproject_position(at)
	return s.x > r.x * EDGE and s.x < r.x * (1.0 - EDGE) and s.y > r.y * EDGE and s.y < r.y * (1.0 - EDGE)

func _ready() -> void:
	if not on(): set_physics_process(false); return
	process_priority = 800

func _physics_process(dt: float) -> void:
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 0.5
		for b in get_tree().get_nodes_in_group("bots"):
			if b.has_meta("e326") or not is_instance_valid(b): continue
			var p: Node = b.get_node_or_null("SndLoop")
			if p is AudioStreamPlayer3D and b.get_script() and String(b.get_script().resource_path).ends_with("enemy_hornet.gd"):
				b.set_meta("e326", true)
				(p as AudioStreamPlayer3D).unit_size = HUM_UNIT; (p as AudioStreamPlayer3D).max_distance = HUM_MAX
				hums.append([p, (p as AudioStreamPlayer3D).volume_db, b])
	var hdt := O621.step(self, dt) if O696.ON else dt      # o696: the hum's level eases once a drawn frame
	var cam := get_viewport().get_camera_3d() if hdt > 0.0 and not hums.is_empty() else null
	for i in range(hums.size() - 1 if hdt > 0.0 else -1, -1, -1):
		var h: Array = hums[i]
		if not is_instance_valid(h[0]) or not is_instance_valid(h[2]): hums.remove_at(i); continue
		var hp: AudioStreamPlayer3D = h[0]
		var want: float = h[1]
		if cam and not h[2].get("dead") and not seen(cam, hp.global_position) and cam.global_position.distance_to(hp.global_position) < HUM_NEAR:
			want += HUM_OFF_DB
		hp.volume_db = move_toward(hp.volume_db, want, hdt * 12.0)
	if O696.ON:
		_follow_new()
		if O696.CHECK: _shadow()
		return
	_follow(Snd.pool3, _pos, _stream, ride, true)

const O621 := preload("res://scripts/level/o621/o621.gd")
const O696 := preload("res://scripts/level/o696/o696.gd")
## o696: the pool's 32 players were all looked at every tick. A sound can only be new on a player that was handed to shape()
## since: `_live` keeps those, from their start until they have been still for 2 s (a far blast starts late, a sound under the
## pause menu waits), as [player, started and not yet seen playing, was playing last tick, still since (physics frame), how far
## it had played].
static var _live := {}
func _follow_new() -> void:
	var f := Engine.get_physics_frames()
	for id: int in _live.keys():
		var l: Array = _live[id]
		if not is_instance_valid(l[0]): _live.erase(id); ride.erase(id); continue
		var p: AudioStreamPlayer3D = l[0]
		if not p.playing:
			if l[2]: l[2] = false; l[3] = f; l[4] = 0.0; ride.erase(id)
			elif f - int(l[3]) > 240: _live.erase(id)
			continue
		if l[1]:
			l[1] = false
			# (the rule there always was: another sound than its last one, or the same one begun again without a gap)
			if (l[2] and p.get_playback_position() + 0.01 < float(l[4])) or _stream.get(id) != p.stream: _attach(p, id)
			_stream[id] = p.stream; l[4] = 0.0
		if l[4] < 0.25: l[4] = p.get_playback_position()      # (past that any restart is one)
		l[2] = true
	for id: int in ride.keys():
		var r: Array = ride[id]
		var b = r[1]
		if not is_instance_valid(b) or b.dead: ride.erase(id); continue
		(r[0] as Node3D).global_position = (b as Node3D).global_position + r[2]

func _attach(p: AudioStreamPlayer3D, id: int) -> void:
	ride.erase(id)
	var nm := str(p.get_meta("n", ""))
	for k in STAY: if nm.begins_with(k): return
	var best: Node3D = null; var bd := RIDE
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead"): continue
		var d: float = (b as Node3D).global_position.distance_to(p.global_position)
		if d < bd: bd = d; best = b
	if best: ride[id] = [p, best, p.global_position - best.global_position]

var _c_pos := {}
var _c_stream := {}
var _c_ride := {}
## `--o696-check`: the old way beside it, in lists of its own, moving nothing
func _shadow() -> void:
	_follow(Snd.pool3, _c_pos, _c_stream, _c_ride, false)
	var same: bool = ride.size() == _c_ride.size()
	for id in ride: if same: same = _c_ride.has(id) and _c_ride[id][1] == ride[id][1]
	var odd := ""
	if not same:
		for id in Snd.pool3.map(func(p): return p.get_instance_id()):
			if ride.has(id) != _c_ride.has(id) or (ride.has(id) and ride[id][1] != _c_ride[id][1]):
				var p := instance_from_id(id) as AudioStreamPlayer3D
				odd += " | %s now %s old %s at %.3f s, %s" % [p.get_meta("n", ""), ride.has(id), _c_ride.has(id), p.get_playback_position(), _live.get(id)]
	O696.note("sound", same, "%d riding, %d the old way%s" % [ride.size(), _c_ride.size(), odd])

func _follow(pool: Array, _pos: Dictionary, _stream: Dictionary, ride: Dictionary, own: bool) -> void:
	var bots: Array = []
	for p: AudioStreamPlayer3D in pool:
		var id := p.get_instance_id()
		if not p.playing:
			_pos.erase(id); ride.erase(id)
			continue
		var at := p.get_playback_position()
		var fresh: bool = _stream.get(id) != p.stream or at + 0.01 < float(_pos.get(id, 0.0))
		_pos[id] = at; _stream[id] = p.stream
		if fresh:
			ride.erase(id)
			var nm := str(p.get_meta("n", ""))
			var stay := false
			for k in STAY: if nm.begins_with(k): stay = true
			if not stay:
				if bots.is_empty(): bots = get_tree().get_nodes_in_group("bots")
				var best: Node3D = null; var bd := RIDE
				for b in bots:
					if not is_instance_valid(b) or b.get("dead"): continue
					var d: float = (b as Node3D).global_position.distance_to(p.global_position)
					if d < bd: bd = d; best = b
				if best: ride[id] = [p, best, p.global_position - best.global_position]
		if ride.has(id):
			var r: Array = ride[id]
			var b = r[1]
			if not is_instance_valid(b) or b.get("dead"): ride.erase(id); continue
			if own: p.global_position = (b as Node3D).global_position + r[2]
