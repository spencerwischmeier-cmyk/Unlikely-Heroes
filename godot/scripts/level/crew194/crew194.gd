extends Node
## crew194: fairer early fights (level 1). `--no-crew194` turns all of it off; `--crew194-log` prints why each hit landed.
##
## 1. Work Crew bump grace. A Work-Crew Roller bumps Vesk when he walks into the crew. Before, every one of the three
##    rollers had its own 1.2 s timer, so a player pinned in the middle of the line lost a cell every ~1 s with no limit.
##    Now the whole crew shares one grace window after a bump (BUMP_GRACE, still scaled by the level curve's `bump`),
##    Vesk is shoved clear of the line with a small hop, and the roller that bumped him rolls back a step. Inside the
##    grace the crew still pushes him out of the way (no damage), so he can't stand inside it either.
## 2. No hits from off-screen in the first fights. A bot that is out of view waits its turn to wind up a shot (combat
##    claim_aim, up to 2.5 s) and then fires anyway. In the level's first three fights (GENTLE zones) an out-of-view bot
##    waits OFFSCREEN_MUL times as long, so a new player is shot by what they can see (the threat arrows still show it).
##
## Shared-file hooks (one line each): enemy_crew_roller.gd bump check calls can_bump() / bumped(); combat.gd claim_aim
## multiplies OFFSCREEN_WAIT by offscreen_mul().

const BUMP_GRACE := 2.6          # seconds between crew bumps for the whole crew (was 1.2 s per roller)
const SHOVE := 4.0               # extra push away from the line on a bump (combat's own hit push is 6)
const HOP := 2.5
const SOFT_R := 1.05             # inside the grace window the crew nudges Vesk out instead of hurting him
const GENTLE := ["junkyard", "plaza", "docks"]
const OFFSCREEN_MUL := 3.0

static var _last_bump_ms := -100000
static var _args_ok := -1
static var _log := -1

static func on() -> bool:
	if _args_ok < 0: _args_ok = 0 if OS.get_cmdline_user_args().has("--no-crew194") else 1
	return _args_ok == 1

static func logging() -> bool:
	if _log < 0: _log = 1 if OS.get_cmdline_user_args().has("--crew194-log") else 0
	return _log == 1

static func _grace_ms() -> int:
	var G := load("res://scripts/level/difficulty_curve.gd")
	return int(BUMP_GRACE * float(G.bump()) * 1000.0)

## The bump check for one roller: false while the crew's shared grace runs (it nudges Vesk out instead).
static func can_bump(m: Node3D) -> bool:
	if not on(): return true
	var now := preload("res://scripts/level/f939/f939.gd").ms()
	if now - _last_bump_ms >= _grace_ms(): return true
	_nudge(m)
	return false

## After a bump landed: start the crew's grace, shove Vesk clear and roll the roller back.
static func bumped(m: Node3D, dp: Vector3) -> void:
	if not on(): return
	_last_bump_ms = preload("res://scripts/level/f939/f939.gd").ms()
	m.set("bump_cd", BUMP_GRACE)
	m.set("backoff", 0.8)
	var pl: CharacterBody3D = Game.player
	if pl == null: return
	var out := Vector3(dp.x, 0, dp.z)
	out = out.normalized() if out.length() > 0.05 else Vector3.BACK
	pl.velocity += preload("res://scripts/level/knock318/knock318.gd").push(pl, out * SHOVE + Vector3(0, HOP, 0), "crew")   # knock318
	if logging(): print("[crew194] crew bump, grace %.1f s" % (_grace_ms() / 1000.0))

static func _nudge(m: Node3D) -> void:
	var pl: CharacterBody3D = Game.player
	if pl == null: return
	var dp := pl.global_position - m.global_position; dp.y = 0
	var d := dp.length()
	if d > SOFT_R or d < 0.01: return
	var out := dp / d
	var into := pl.velocity.dot(-out)
	if into > 0.0: pl.velocity += out * into     # cancel walking into the roller
	pl.velocity += out * 2.0

## combat.claim_aim: how much longer an out-of-view bot waits before it may shoot anyway.
static func offscreen_mul() -> float:
	if not on(): return 1.0
	var st = Game.story
	if st and st.active and st.current_id() in GENTLE: return OFFSCREEN_MUL
	return 1.0

# ---------- `--crew194-log`: why each hit landed (a node, added by the late area file) ----------
var aims := {}        # bot id -> { kind, t, seen, d }
var recent: Array = []

func _ready() -> void:
	set_physics_process(logging())
	if logging() and Game.has_signal("player_hurt"): Game.player_hurt.connect(_on_hurt)

func _physics_process(_dt: float) -> void:
	if not logging() or Game.combat == null or Game.player == null: return
	var cam := get_viewport().get_camera_3d()
	var now := Time.get_ticks_msec() / 1000.0
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead"): continue
		var id := b.get_instance_id()
		var aiming: bool = Game.combat.is_aiming(b)
		if aiming and not aims.has(id):
			var e := { kind = b.kind() if b.has_method("kind") else str(b.name), t = now,
				seen = cam != null and cam.is_position_in_frustum(b.global_position),
				d = b.global_position.distance_to(Game.player.global_position) }
			aims[id] = e; recent.append(e)
			if recent.size() > 6: recent.pop_front()
		elif not aiming: aims.erase(id)

func _on_hurt(h: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var z: String = Game.story.current_id() if Game.story else ""
	var last := ""
	for i in range(recent.size() - 1, -1, -1):
		var e: Dictionary = recent[i]
		if now - float(e.t) < 3.0: last = "%s seen=%s d=%.1f %.1fs ago" % [e.kind, e.seen, e.d, now - float(e.t)]; break
	print("[crew194] hurt hull %d zone %s last aim: %s" % [h, z, last if last != "" else "none (not a shot)"])
