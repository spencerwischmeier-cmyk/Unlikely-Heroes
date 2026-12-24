extends RefCounted
## f1079 (`--no-f1079` = off, PC only): a roller on Vesk's heels that is penned in by props hops out. Dropped into a nook behind a crate or
## between a wall and a barrel it rolled against the same prop for good: the wall slide and the detour only lead round things on the floor,
## and systems/unstick.gd moves a bot only while Vesk can't see it. After PEN seconds without getting anywhere it jumps the way f914 finds
## for bots that hang on an edge: the lowest free one first, onto a level floor inside its zone, toward Vesk. Each further try goes
## another way. The waiting ring and the rush (closer than NEAR) are left alone here; f1107 sees to the ones penned in there.
##   --f1079-log   say who hopped and where
const A1109 := preload("res://scripts/level/a1109/a1109.gd")
const F914 := preload("res://scripts/level/f914/f914.gd")
const F228 := preload("res://scripts/level/foes228/foes228.gd")
const F1107 := preload("res://scripts/level/f1107/f1107.gd")
const PEN := 3.0
const AWAY := 1.5          # this far from where it was counts as getting somewhere
const NEAR := 7.0
static var ON: bool = F914.ON and not OS.get_cmdline_user_args().has("--no-f1079")
static var _log: bool = OS.get_cmdline_user_args().has("--f1079-log")

## after F914.settle(), which carries the hop on till it lands
static func settle(b: CharacterBody3D, dt: float) -> void:
	if not ON or b.state != "chase" or not (b.noticed or F228.off) or b.player == null: return
	var p := b.global_position; var d: Vector3 = p - b.pen_at
	var to := Vector2(b.player.global_position.x - p.x, b.player.global_position.z - p.z)
	if to.length() < NEAR: F1107.settle(b, to, dt)      # f1107: penned in close to Vesk
	else: b.near_t = 0.0
	if b.pen_t <= 0.0 or d.x * d.x + d.z * d.z > AWAY * AWAY or absf(d.y) > 1.0:
		b.pen_at = p; b.pen_t = dt; b.pen_n = 0; return
	if b.stun > 0.0 or b.daze > 0.0 or to.length() < NEAR: b.pen_t = dt; return
	b.pen_t += dt
	if b.pen_t < PEN or not b.is_on_floor(): return
	b.pen_t = dt
	var way := F914._way(b, p, to.normalized().rotated(b.pen_n * 1.9))
	b.pen_n += 1
	if way == Vector3.ZERO: return
	b.velocity = way; b.hop_go = Vector3(way.x, 0, way.z); b.hang_t = 0.0; A1109.hop(b)
	if _log: print("[f1079] %s hops out at %s, try %d" % [b.name, p.snappedf(0.1), b.pen_n])
