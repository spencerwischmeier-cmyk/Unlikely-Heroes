extends RefCounted
## trail517 (level 1, PC): smoke behind the sky cars that fall and the contrails of the climbing ships (panic/traffic.gd).
## Puffs were dropped by the clock (cars: at random, about 22 a second), so at speed they landed further apart than they are
## wide and a trail read as a string of round beads. Here they are dropped by distance flown, a bit over a quarter of a puff apart and that much fainter, each one
## a little off the line and of its own size and shade, so the trail is one soft ribbon. Colour and life as before;
## how the puffs are drawn (puff507) is not touched.
## `--no-trail517` = the old trails.

const Device := preload("res://scripts/device.gd")
static var ON: bool = Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-trail517")
const MOST := 10              # a jump longer than twice this many steps is a new start, so nothing can empty the pool

static var _rng := RandomNumberGenerator.new()      # own dice: traffic's stay as they were

## s: the car's or ship's own Dictionary (keeps where and when the last puff went); drops puffs from there to `pos`. Slow ones
## (a ship lifting off) still leave one every `gap` seconds
static func lay(tr: Node, s: Dictionary, pos: Vector3, vel: Vector3, col: Color, size: float, life: float, gap: float) -> void:
	var from: Vector3 = s.get("t517", pos)
	var step := size * 0.28
	var far := from.distance_to(pos)
	if far > step * MOST * 2.0 or not s.has("t517"): s.t517 = pos; s.t517_t = tr.t; return      # a new start
	if far < step:
		if tr.t - s.t517_t < gap: return
		from = pos
		_drop(tr, from, vel, col, size, life)
	else:
		var dir := (pos - from) / far
		for i in int(far / step):
			from += dir * step
			_drop(tr, from, vel, col, size, life)
	s.t517 = from; s.t517_t = tr.t

static func _drop(tr: Node, at: Vector3, vel: Vector3, col: Color, size: float, life: float) -> void:
	var k := _rng.randf()
	var off := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * size * 0.13
	var c := col * lerpf(0.9, 1.06, _rng.randf()); c.a = col.a * lerpf(0.4, 0.6, _rng.randf())
	tr._puff(at + off, vel + off * 0.35, c, size * lerpf(0.95, 1.4, k), life * lerpf(0.75, 1.1, _rng.randf()))
