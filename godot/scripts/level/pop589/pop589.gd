extends RefCounted
## pop589 (level 1, PC): pieces added on 12-21 and 12-22 that vanished whole at the end of their draw distance. The kit on the
## fight spaces' breakable cover and hanging cargo (use501, 8 to 18 px tall at 70 m), the bead curtains (react496) and the
## glow lines on the added railings (x_geo23, x_geo26, through pop493) now use the engine's own fade over the last stretch.
## Forward+ only, like pop222: Compatibility cuts them as before. No new nodes for the first two. `--no-pop589` = as before.
const Device := preload("res://scripts/device.gd")
const LEN := 12.0

static func on() -> bool:
	return Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-pop589")

## for pieces that cast no shadow: the engine drops a fading piece's own shadow
static func soft(g: GeometryInstance3D) -> void:
	if not on(): return
	g.visibility_range_end_margin = maxf(g.visibility_range_end_margin, LEN)
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
