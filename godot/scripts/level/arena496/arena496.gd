extends RefCounted
## arena496 (H341 follow-up, `--no-arena496` = off): fights read from the far side of the arena.
## arena496_log.gd looked at every enemy of the nine level 1 fights from the furthest spot Vesk could stand: their paint
## stands out from the scenery everywhere (sil286's values hold), and the dressing of 12-21 hides none of them. What did
## hide whole enemies in the Market Terrace is moved or gone (placement only; none of it ever stopped a shot):
##   under()    below84 hangs rock spikes, roots and pipes under the islands. Its area file has more than three z's, so it
##              builds with the early files, before the Spread pass moves the areas, and hung them all where the islands
##              USED to be: the Tea Terrace's, 30 m east of it, came out head high over the Market Terrace fight, the
##              Lantern Loft's and Chime Perch's over the terrace steps. They hang under their own island now.
##   parasol()  the blown-over parasol lying in the middle of the fight floor (4.5 m wide, 3.7 m high, nothing solid in it)
##              is left out, as arena406 does with the luggage carts. The one in the Spice Bazaar stays.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-arena496")
const Spread := preload("res://scripts/level/layout/spread.gd")

## an island's rect where the Spread pass will put it (it has not run yet when below84 builds)
static func under(L, n: String) -> Rect2:
	var r: Rect2 = L.islands[n]
	if not ON: return r
	for rec in Spread._records:
		if n in rec.islands: return Spread.shift_rect(r, Spread.offset(rec.group))
	return r

static func parasol() -> bool:
	return not ON
