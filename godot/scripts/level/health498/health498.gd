extends RefCounted
## health498 (phone HUD, `--no-health498` = as before; touch tier only, PC draws exactly as before):
##   A. the Ping charge meter was drawn unscaled at (232, 140) while the objective chip under the hull ring is laid out
##      with hud93's touch scale (ui125 grows it on small screens), so on phones the chip sat on the meter (hud283:
##      ~12,000 frames a story run). On touch the meter now hangs under the chip, the way a11y497 does it at LARGE on
##      PC, and is scaled with the same panel scale S as the chip. It ends above the area-report card for any S: meter
##      bottom = panel top + 78 S + 4, card top = panel top + 75.5 S + 20 (hud93 places the report under the chip).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-health498")

static func on() -> bool:
	return ON and Game.hud != null and preload("res://scripts/device.gd").touch()

## the meter's scale on a phone: the corner panels' own scale (hud93.S, the objective chip's too)
static func pip_k() -> float:
	var h = Game.hud
	if h == null or h.get("h93") == null: return 1.0
	return float(h.h93.S)

## where the meter sits on a phone (screen): under the objective chip (chip: 14..46 of the panel, then a 4 px gap)
static func pip_rect() -> Rect2:
	var o: Control = Game.hud.objective
	return Rect2(Vector2(232.0 * pip_k(), o.offset_top + 46.0 * o.scale.y + 4.0), Vector2(188, 32) * pip_k())
