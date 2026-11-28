## Phone-tier trims for the look passes' prop batches (docks, mast, yard): props stop drawing sooner, cut
## off without the fade (a fading MultiMesh goes through the transparent pass on the compat renderer, every
## piece sorted and blended), and only the big pieces near you cast shadows. PC and web keep the full look.
## `--no-lite-extra` turns this off too.
const Device := preload("res://scripts/device.gd")

static var _on := -1

static func on() -> bool:
	if _on == -1:
		_on = 1 if Device.phone() and not OS.get_cmdline_user_args().has("--no-lite-extra") else 0
	return _on == 1

## call after a look pass has set its own range/fade/shadow on a prop batch
static func tune(g: GeometryInstance3D, big: bool) -> void:
	if not on(): return
	g.visibility_range_end = minf(g.visibility_range_end, 170.0 if big else 70.0)
	g.visibility_range_end_margin = 0.0
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if not big: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
