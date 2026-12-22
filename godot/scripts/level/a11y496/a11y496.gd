extends RefCounted
## a11y496: wrapped on-screen text reads evenly, and no toast title runs past its card (`--no-a11y496` = off, as before).
##   even()   toast lines and the open objective card: the narrowest width that keeps the same number of lines (subs322's
##            rule for subtitles), so the lines come out even.
##   tidy()   long help text (Gizmart's info line, settings help, moves and shop rows): the full width, pulled in only
##            as far as it takes to bring company to a short word left alone on the last line. Never a line more.
##   split()  a toast title too long for its card puts what follows its last double space on the card's second line
##            ("SNOOP CAM  5/6  LAST ONE: FREIGHT GANGWAY" ran past the edge at the smallest title size).
## Check: `--a11y496-sweep` (a11y496_sweep.gd).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a11y496")
const S322 := preload("res://scripts/level/subs322/subs322.gd")
const ALONE := 0.3        # a last word shorter than this share of the width looks left behind
static var _tw := {}      # "text|size|width" -> width

static func even(f: Font, s: String, wrap: float, fs: int) -> float:
	return S322.balanced_width(f, s, wrap, fs) if ON else wrap

static func tidy(f: Font, s: String, wrap: float, fs: int) -> float:
	if not ON: return wrap
	var key := "%s|%d|%d" % [s, fs, int(wrap)]
	if _tw.has(key): return _tw[key]
	var out := wrap
	if alone(f, s, wrap, fs):
		var n := f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, wrap, fs).y
		var w := wrap - 8.0
		while w > wrap * 0.6 and f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y <= n:
			if not alone(f, s, w, fs): out = w; break
			w -= 8.0
	if _tw.size() > 400: _tw.clear()
	_tw[key] = out
	return out

## is one short word alone on the last line of any wrapped paragraph?
static func alone(f: Font, s: String, wrap: float, fs: int) -> bool:
	for para in s.split("\n", false):
		var l: Array = S322.wrap_lines(f, para, wrap, fs)
		if l.size() > 1 and not String(l[-1]).contains(" ") and f.get_string_size(l[-1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x < wrap * ALONE: return true
	return false

static func split(title: String, sub: String) -> Array:
	var i := title.rfind("  ")
	if not ON or i < 1: return [title, sub]
	return [title.left(i).strip_edges(), title.substr(i + 2).strip_edges() + ("" if sub == "" else ". " + sub)]
