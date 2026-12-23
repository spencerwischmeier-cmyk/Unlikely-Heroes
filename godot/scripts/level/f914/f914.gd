extends RefCounted
## f914 (`--no-f914` = off, PC only): a roller, Plated Roller or Work Crew bot that comes down on a railing, a post or between two props gets
## off again. Dropped on narrow things it stood trembling on top for the rest of the fight (half its ticks count as "in the
## air", and in the air it can't steer), and wedged between two of them it never woke up at all. Now, after 0.6 s of
## hanging in one place, it hops off toward the middle of its zone, and each further try goes another way and higher.
## Called by enemy_roller.gd and enemy_crew_roller.gd after move_and_slide().
##   --f914-log   say who hopped and where
const Device := preload("res://scripts/device.gd")
const HANG := 0.6          # s in the air on the spot; an ordinary hop is 0.26
const UP := 4.5
const OFF := 3.5
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f914") and Device.tier() == "pc"
static var _log: bool = OS.get_cmdline_user_args().has("--f914-log")

static func settle(b: CharacterBody3D, dt: float) -> void:
	if not ON: return
	if b.is_on_floor():
		if b.hang_t > 0.0: b.hang_t = maxf(0.0, b.hang_t - 0.5 * dt)
		return
	var p := b.global_position; var d: Vector3 = p - b.hang_at
	if b.hang_t <= 0.0 or absf(d.y) > 0.6 or d.x * d.x + d.z * d.z > 0.16:
		b.hang_at = p; b.hang_t = dt; return
	b.hang_t += dt
	if b.hang_t < HANG: return
	var z: Rect2 = b.zone; var to := (z.get_center() if z.size.x > 0.0 else Vector2(b.player.global_position.x, b.player.global_position.z)) - Vector2(p.x, p.z)
	to = to.normalized() if to.length() > 0.5 else Vector2.RIGHT
	to = to.rotated(b.hang_n * 1.9)
	b.velocity = Vector3(to.x * OFF, UP + 1.5 * mini(b.hang_n, 3), to.y * OFF)
	b.hang_n += 1; b.hang_t = 0.0
	if _log: print("[f914] %s hops off at %s, try %d" % [b.name, p.snappedf(0.1), b.hang_n])
