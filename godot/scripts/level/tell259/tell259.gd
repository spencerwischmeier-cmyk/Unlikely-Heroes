extends Node
## tell259 (H64, `--no-tell259` = off): enemy attack tells in level 1. The logger (tell259_log.gd, `--tell259-log`) records
## every hit Vesk takes and what told it was coming. In the arena and story-zone fights the aimed attacks were all told
## (Hornet aim 0.95 s with a buzz, a lock click and its eyes charging; the Riveter's 0.6 s cock with its lamp and the
## glint; the Chief's beacon, fan wind-up, rev lane; the Roller's 0.8 s fuse with blink, warning ring and hiss; the Crane
## Bot's wind-ups). The hits that came with NO tell were the Work Crew's body bumps (Riveters and the Chief): walk into a
## crewmate, or one shoulders into Vesk while the crew marches, and the hit landed the same frame they touched.
## So the bump gets a short wind-up of its own, made of the cues the crew already has:
##  - when a crewmate comes within CLOSE_R of Vesk it grumbles (its own chars_crew_grumble, louder than its chatter) and
##    its lamp flicks up (Game.glow: the reduce-flash limiter applies), the way its rivet cock lights it
##  - the bump lands only after Vesk has been that close for GRACE s (enemy_crew_roller.gd asks bump_ok(), one line);
##    step back out and it resets. Same damage, same shove, same crew194 grace after it.
## The other untold hits in the Crane Bot fight were the Crane Yard trolley's crates (yard_life.gd): one slips off the gantry
## hook every 9-15 s, half the time over Vesk, with a red warning ring on the floor for 1.4 s and nothing to hear until it
## lands; looking at the boss, the ring behind or under Vesk goes unseen. Now its chains rattle (the existing a35_rattle) up at
## the hook when it starts to slip, so the drop is heard wherever the camera looks.
## Nothing else changes: the other attacks' timings stay as they are (level 1 stays gentle; hard249's boss untouched).
const CLOSE_R := 1.7
const GRACE := 0.35
const FLICK := 0.35

static var inst: Node = null
var close := {}     # crewmate id -> seconds Vesk has been within CLOSE_R
var flick := {}     # crewmate id -> flick seconds left
var _drops_seen := {}
var _yl: Node = null

func _ready() -> void:
	inst = self
	process_physics_priority = 100    # after the crewmates set their lamps this frame: the flick wins

func _exit_tree() -> void:
	if inst == self: inst = null

## enemy_crew_roller.gd: may this crewmate's bump land now?
static func bump_ok(m: Node) -> bool:
	if inst == null: return true
	# while Vesk is still invulnerable from another hit, let the bump go now (it does no damage, as before):
	# holding it back would only let it land once invuln runs out, making crew fights harder than before.
	var c = m.get("combat")
	if c != null and float(c.invuln) > 0.0: return true
	return float(inst.close.get(m.get_instance_id(), 0.0)) >= GRACE

const O696 := preload("res://scripts/level/o696/o696.gd")
static var _crew_s := {}      # o696: script instance id -> is it a crew bot's
static func _is_crew(b: Node) -> bool:
	if not O696.ON: return _is_crew_old(b)
	var s = b.get_script()
	if s == null: return false
	var id: int = s.get_instance_id()
	var r = _crew_s.get(id)
	if r == null: r = _is_crew_old(b); _crew_s[id] = r
	return r

static func _is_crew_old(b: Node) -> bool:
	var s: Script = b.get_script()
	if s == null: return false
	var f := s.resource_path.get_file()
	return f == "enemy_crew_roller.gd" or f == "enemy_chief.gd"

func _physics_process(dt: float) -> void:
	var p: Node3D = Game.player
	if p == null: return
	var pp := p.global_position
	var live := {}
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") or not _is_crew(b): continue
		var id: int = b.get_instance_id()
		var dp: Vector3 = pp - (b as Node3D).global_position
		if Vector2(dp.x, dp.z).length() < CLOSE_R and absf(dp.y) < 1.2:
			live[id] = true
			if not close.has(id):
				close[id] = 0.0
				_cue(b)
			close[id] = float(close[id]) + dt
		if flick.has(id):
			flick[id] = float(flick[id]) - dt
			var k := clampf(float(flick[id]) / FLICK, 0.0, 1.0)
			for m in b.get("lamp_mats"): Game.glow(m, 6.0 + 14.0 * k)
			if float(flick[id]) <= 0.0: flick.erase(id)
	if not close.is_empty(): for id in close.keys(): if not live.has(id): close.erase(id)
	_crate_drops()

## the yard trolley's crate drops: a chain rattle at the hook as one starts to slip
func _crate_drops() -> void:
	if _yl == null or not is_instance_valid(_yl):
		_yl = preload("res://scripts/level/spike532/spike532.gd").named(Game.level, "YardLife") if Game.level else null
		if _yl == null: return
	var drops = _yl.get("drops")
	if not (drops is Array): return
	if O696.ON:      # o696: a crate that starts to slip is put on the end of the list
		if drops.is_empty(): return
		var ln = drops.back().get("node")
		if is_instance_valid(ln) and _drops_seen.has(ln.get_instance_id()): return
	for d in drops:
		var n = d.get("node")
		if not is_instance_valid(n): continue
		var id: int = n.get_instance_id()
		if _drops_seen.has(id): continue
		_drops_seen[id] = true
		var at: Vector3 = (n as Node3D).global_position
		Snd.at("a35_rattle" if Snd.has_sound("a35_rattle") else "docks_rope_creak", at, 2.0, 0.08, 0.05)
	if _drops_seen.size() > 64: _drops_seen.clear()

func _cue(b: Node) -> void:
	var id: int = b.get_instance_id()
	if b.get("bump_cd") != null and float(b.get("bump_cd")) > GRACE: return   # it can't bump yet anyway (crew194 grace): no false alarm
	flick[id] = FLICK
	var c: Vector3 = b.call("center") if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 1.0, 0)
	Snd.at("chars_crew_grumble", c, -2, 0.1, 0.15)
