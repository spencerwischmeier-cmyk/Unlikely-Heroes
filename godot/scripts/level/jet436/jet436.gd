extends RefCounted
## jet436: the first jump after a rail exit puffs Vesk's jets like a ground jump (beta pass 60).
## player._update_jets only puffs a jump when jumps goes 0 -> >=1 with 4 < vy < 11.5. Two rail exits missed it:
##  - jumping off a rail that climbs: the jump adds JUMP (9.4) to the rail's own upward speed, so vy is over 11.5;
##  - riding off a rail's end: the exit already sets jumps = 1, so the jump inside the rail's coyote time goes
##    1 -> 1 and never counts as a new jump.
## The two jump sites (the rail jump in player._physics_process and the coyote jump just after a rail end) note the
## jump here, and _update_jets adds the ground jump's 0.6 puff when its own check didn't. Movement is unchanged.
## Off with --no-jet436.

static var ON := not OS.get_cmdline_user_args().has("--no-jet436")
const PUFF := 0.6   # the ground jump's puff (player._update_jets)

static var _pending := ""
## probe counters: why the plain check missed, per exit kind
static var log_on := false
static var events: Array = []

## the jump off a rail (player: riding and jump pressed)
static func rail_jump(_p) -> void:
	_pending = "rail_jump"

## a grounded/coyote jump: only counts when it is the coyote jump just after riding off a rail's end
static func coyote_jump(p) -> void:
	if not p.grounded and p.jumps >= 1 and p.last_rail_t > 0.0 and p.last_rail != null:
		_pending = "rail_end"

## called in _update_jets after its own jump check and before _prev_jumps is updated
static func burst(p) -> float:
	if _pending == "": return 0.0
	var kind := _pending
	_pending = ""
	var vy: float = p.velocity.y
	var plain: bool = p.jumps >= 1 and p._prev_jumps == 0 and vy > 4.0 and vy < 11.5 and not p.riding and p.swing_hook == null
	var why := "ok"
	if not plain:
		if p._prev_jumps != 0: why = "jumps_already_%d" % p._prev_jumps
		elif vy >= 11.5: why = "vy_high"
		elif vy <= 4.0: why = "vy_low"
		else: why = "other"
	if log_on: events.append({ kind = kind, vy = vy, why = why, frame = Engine.get_physics_frames() })
	if plain or not ON: return 0.0
	return PUFF
