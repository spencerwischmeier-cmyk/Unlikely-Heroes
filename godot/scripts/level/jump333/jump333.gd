extends Node
## jump333: every jump press does what the player meant (`--no-jump333` = everything as before).
## Found with jump333_probe.gd (`--jump333-probe`: human-timed key / pad presses at 60 / 144 / 240 fps, a tap or a full
## hold, a few frames early or late, in every awkward spot):
##   HOLD     how high a jump goes was read from the button on each physics tick: let go and the rise is cut (once it is
##            0.09 s old). A jump that fires later than its press (kept by the buffer for the landing, or a press
##            through a hit-stop freeze, which stops game time but not the thumb) had part of the hold used up before
##            it started, so a full hold came out as a short hop. Now the cut waits as long as the button was really
##            held (wall clock, press to release): the same hold gives the same jump wherever it fires.
##   LANDING  input292 keeps a press in the last ~0.13 s of a fall for the landing jump, measured as a height. On a
##            fast fall that let the double jump burn a hand over the floor for a press inside the 0.14 s buffer, and
##            on a slower one it kept a press the buffer could no longer carry to the floor (nothing at all). Now a
##            press within the buffer of the touchdown (time to the floor from height and fall speed) is kept until
##            the ground jump fires on touchdown; an earlier one is the double jump at once.
##   VAULT    a press during a wrench vault (0.24-0.42 s) ran out of buffer before the vault ended and was eaten; the
##            buffer now holds while he vaults, and the jump fires as he lands (the vault already ends with coyote).
##   RAIL     leaving a rail's end gave 0.12 s of coyote time, the ground gives 0.15 s: a press 7 frames late at
##            60 fps spent the double jump. Now 0.15 s too.
## Jump height, speeds, buffer (0.14 s) and coyote (0.15 s) are unchanged.
static var off: bool = OS.get_cmdline_user_args().has("--no-jump333")
const BUF := 0.14
static var _down_us := 0      # wall clock of the latest jump press
static var _up_us := 0        # and of its release (0 while held)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # presses during a hit-stop or a pause still count

func _input(e: InputEvent) -> void:
	if off or e.is_echo() or not e.is_action("jump"): return
	var ed: int = preload("res://scripts/level/i676/i676.gd").edge(e, "jump")   # i676: a trigger's travel is one press
	if ed == 0: return
	if ed > 0: _down_us = Time.get_ticks_usec(); _up_us = 0
	elif _down_us != 0 and _up_us == 0: _up_us = Time.get_ticks_usec()

## how old (s, game time) a ground jump must be before letting go cuts its rise: 0.09 as before, or as long as the
## button was really held when that was longer (player.gd: the jump cut line)
static func cut_age() -> float:
	if off or _down_us == 0 or _up_us == 0: return 0.09
	return clampf((_up_us - _down_us) / 1000000.0, 0.09, 0.6)

## a jump press now should wait for the floor instead of spending the double jump (player.gd: the double jump line):
## when the press is within the jump buffer (0.14 s, plus two ticks for frame timing) of the touchdown, worked out from
## height and fall speed. The kept press then lives until the tick after touchdown, when the ground jump fires (the
## jump step runs before the move that lands him). input292's height rule kept a press the buffer could not always
## carry to the floor (nothing at all), and missed fast falls (the double jump burnt a hand over the floor), so with
## jump333 on this replaces it.
static func land_soon(p: CharacterBody3D) -> bool:
	if off: return preload("res://scripts/level/input292/input292.gd").land_soon(p)
	if p.velocity.y > -1.0: return false
	var h: float = p._air_height()
	if h == INF: return false
	var v := -p.velocity.y
	var g := 28.0 * 1.25            # player GRAV, falling
	var t := (-v + sqrt(v * v + 2.0 * g * maxf(h, 0.0))) / g
	var dt := 1.0 / Engine.physics_ticks_per_second
	var age: float = BUF - p.jump_buf     # how long ago the press was
	if age + t > BUF + 2.0 * dt: return false
	p.jump_buf = maxf(p.jump_buf, (ceilf(t / dt) + 1.0) * dt + 0.001)
	return true

## coyote time when he comes off a rail's end (player.gd: the rail step)
static func rail_coyote() -> float:
	return 0.12 if off else 0.15
