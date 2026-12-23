extends RefCounted
## f861 (2026-12-23): the menu pages at 1280x720, 21:9 and 4:3. Four things sat on each other: the shop's "more above" arrow on the
## Chrome Nibs count, the DONE stamp on its bar (progress page), SUNFLOWER SLUG over the edge of its part (bench), and the PING READY
## chip half hidden behind the pages on 4:3 and 16:10. `--no-f861` = as before.
static var ON := not OS.get_cmdline_user_args().has("--no-f861")

## the biggest size from `fs` down (not under `least`) at which `s` is at most `w` wide
static func fit(f: Font, s: String, fs: int, w: float, least := 14) -> int:
	if ON:
		while fs > least and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w: fs -= 1
	return fs
