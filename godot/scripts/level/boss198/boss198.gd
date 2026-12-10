extends RefCounted
## boss198: Crane Bot readability (level 1). Timing and tells only: no health, intro or new mechanics.
## `--no-boss198` turns it off; `--boss198-log` (boss198_log.gd) prints which attack each hit on Vesk came from.
##
## Rivet fan from off-screen: the fan's aim lines and the volley used to run on a fixed clock wherever the camera
##   looked, so a player facing away from the crane took rivets from behind (5 of 11 fan hits in the before runs).
##   Now, just before the aim lines would show, a volley waits while the cab is out of view (up to SPRAY_HOLD s per
##   volley): the riveter charge sound plays again as it waits, and the volley goes once the cab is in view or the
##   wait runs out, so the aim lines are always on screen for their full beat when they can be.
## Magnet slam lock: the red ring stops tracking Vesk 0.4 s before the drop (it goes solid). That moment, the cue to
##   step out, was visual only: now a heavy latch clunk plays at the ring and a small ring pops there.
##
## Crate drops: during the fight a crate slips off the arena's overhead crane every 9-15 s (yard_life.gd), half the
##   time right over Vesk. It could land in the middle of a slam, a sweep or a rivet fan, so two red rings at once,
##   or after the crane was already beaten. Now a drop waits until the crane is between attacks (idle, stunned or
##   with its jib stuck) and stops once it is dying.
##
## Shared-file hooks (one line each): cranebot.gd's slam and spray branches call slam_tick() / spray_tick();
## yard_life.gd's crate drop asks hold_drop().

const SPRAY_HOLD := 1.2        # most a volley waits for the cab to come into view
const HOLD_AT := 0.62          # spray timer held here (the aim lines start at 0.6)

static var _on := -1
static func on() -> bool:
	if _on < 0: _on = 0 if OS.get_cmdline_user_args().has("--no-boss198") else 1
	return _on == 1

## Magnet slam: the lock moment gets a sound and a pop.
static func slam_tick(b: Node3D, st_t: float, dt: float) -> void:
	if not on(): return
	if st_t <= 0.4 and st_t + dt > 0.4:
		var at: Vector3 = b.get("lock")
		at.y = b.global_position.y + 0.06
		Snd.at("hook_lock", at, 4, 0.05, 0.1)
		Snd.at("hz_cargo_latch", at, 0, 0.05, 0.1)
		FX.ring(at, Color(1, 0.3, 0.2) * (0.55 if preload("res://scripts/level/a11y217/a11y217.gd").on() else 1.0), 0.9)   # a11y217: dimmer with reduced flashing

## Rivet fan: hold the volley's timer just before the aim lines while the cab is off-screen (returns the timer).
static func spray_tick(b: Node3D, st_t: float, dt: float) -> float:
	if not on(): return st_t
	var n: int = int(b.get("sprays"))
	if int(b.get_meta("b198_volley", -1)) != n:
		b.set_meta("b198_volley", n); b.set_meta("b198_held", 0.0); b.set_meta("b198_cued", false)
	if st_t > HOLD_AT or st_t <= 0.3: return st_t
	var held: float = b.get_meta("b198_held", 0.0)
	if held >= SPRAY_HOLD: return st_t
	var cam := b.get_viewport().get_camera_3d()
	if cam == null or cam.is_position_in_frustum(b.call("center")): return st_t
	b.set_meta("b198_held", held + dt)
	if not b.get_meta("b198_cued", false):
		b.set_meta("b198_cued", true)
		Snd.at("enemy_windup_charge", b.call("center"), 2.0, 0.04, 0.3)
		if Engine.has_meta("et_log"): print("[boss198] rivet fan held: cab off-screen")
	return HOLD_AT

## yard_life.gd: hold the overhead crane's crate drop while the boss is mid-attack or dying.
const DROP_OK := ["idle", "stunned", "jib_stuck"]
static func hold_drop() -> bool:
	if not on(): return false
	var tree := Engine.get_main_loop() as SceneTree
	var b: Node = tree.get_first_node_in_group("boss") if tree else null
	if b == null: return false
	if b.get("dead"): return true
	return not (String(b.get("state")) in DROP_OK)
