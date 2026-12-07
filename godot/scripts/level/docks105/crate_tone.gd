extends RefCounted
## docks105: the dock containers and crates in warm hues (red, orange, yellow) are muted so the rust-orange Scrap Rollers
## (and the other bots) stand out against them in a fight. Only saturation drops (about 55%), the value stays, so the
## docks keep their colour but no longer compete with the enemies. `--no-docks105` (or `--no-docks105-crates`) keeps the old paint.
static func on() -> bool:
	var a := OS.get_cmdline_user_args()
	return not (a.has("--no-docks105") or a.has("--no-docks105-crates"))

static func tone(c: Color) -> Color:
	if not on(): return c
	var h := c.h
	if c.s < 0.25 or not (h < 0.17 or h > 0.96): return c
	return Color.from_hsv(h, c.s * 0.42, c.v * 0.97, c.a)
