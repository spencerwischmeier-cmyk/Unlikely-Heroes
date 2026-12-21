extends RefCounted
## ui495: HUD and menu tidy-up on PC (spacing, alignment, one icon per thing, one number format, one scroll bar).
## Nothing new on screen: the draw code in hud_draw.gd, hud.gd, menus.gd, gizmart.gd and bench_screen.gd asks here
## for a corrected position or style. `--no-ui495` = the old look; touch screens keep theirs either way.
const Device := preload("res://scripts/device.gd")

static var _off := OS.get_cmdline_user_args().has("--no-ui495")

static func on() -> bool:
	return not _off and not Device.touch()

## the corrected value, or the old one when this pass is off
static func v(new_v: float, old_v: float) -> float:
	return new_v if on() else old_v

## how solid a text outline is: it fades with its text, so faded words leave no dark ghost behind
static func outline_a(col: Color, alpha: float) -> float:
	return alpha * col.a if on() else alpha

## an objective that only just needs a second line at the big size takes the small size on one line instead
static func one_line(f: Font, s: String, fs: int, wrap: float) -> bool:
	return on() and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= wrap

## pulse colours for low hull: two reds (teal to red passed through a muddy grey)
static func low_pulse(low_col: Color, hull_col: Color, k: float) -> Color:
	return low_col.lerp(Color(1.0, 0.68, 0.58), k * 0.6) if on() else hull_col.lerp(low_col, k)

## the hero's portrait icon: the same one the HUD shows
static func hero() -> String:
	return "dome" if on() and preload("res://scripts/hero_pick.gd").dome() else "vesk"

## prices and counts as the HUD writes them: 1,240
static func num(n: int) -> String:
	if not on(): return str(n)
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

## MOVES / BOT FILE / SIDE JOBS rows: how far a title + description block moves to sit in the middle of its row
static func row_dy(f: Font, s: String, width: float, size: int) -> float:
	if not on(): return 0.0
	return -4.0 if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width else 7.0

## a ScrollContainer only leaves room for its bar if the track style has a width of its own: without this the
## 14 px bar lies over the right end of the rows
static func reserve(track: StyleBoxFlat) -> void:
	if on(): track.content_margin_left = 7; track.content_margin_right = 7

## the settings page's cyan scroll bar on the other lists (they had the engine's grey one)
static func bar(sc: ScrollContainer, col: Color, hot: Color) -> void:
	if not on(): return
	var vb := sc.get_v_scroll_bar(); vb.custom_minimum_size.x = 14
	var trk := StyleBoxFlat.new(); trk.bg_color = Color(0.1, 0.18, 0.26, 0.8); trk.set_corner_radius_all(7)
	reserve(trk)
	var grb := StyleBoxFlat.new(); grb.bg_color = Color(col, 0.75); grb.set_corner_radius_all(7)
	var grh: StyleBoxFlat = grb.duplicate(); grh.bg_color = hot
	vb.add_theme_stylebox_override("scroll", trk)
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]: vb.add_theme_stylebox_override(k, grh if k != "grabber" else grb)

## the heat gauge from cool to hot: cyan, yellow, red-orange (straight cyan to orange went through beige)
static func heat(hot: Color, k: float) -> Color:
	var cool := Color(0.45, 0.95, 1.0)
	if not on(): return cool.lerp(hot, k)
	var warm := Color(1.0, 0.86, 0.32)
	return cool.lerp(warm, k * 2.0) if k < 0.5 else warm.lerp(hot, k * 2.0 - 1.0)
