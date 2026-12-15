extends RefCounted
## pick461 (H261, `--no-pick461` = off): reach418's drop guard moves a drop that rests UNDER something with no room to stand
## over it (a low slab, a bench, a table) to "the nearest open floor at its own level". Its spot search casts down from 1.2 m
## over that level, so with anything lower than 1.2 m overhead the first hit was the top of the very thing the drop was under:
## the cell was put up on the bench/slab top instead of beside it (pickup261-test "under": 0.15 -> 1.07 m since 6e9966b7).
## For UNDER moves (reach418 and drop437's fallback) a floor more than TOP m over the drop's level is not "its own level".
static var ON := true
const TOP := 0.5
static var _read := false

static func top(why: String) -> float:
	if not _read:
		_read = true
		if OS.get_cmdline_user_args().has("--no-pick461"): ON = false
	return TOP if ON and why == "UNDER" else INF
