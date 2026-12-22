extends RefCounted
## arena497 (`--no-arena497` = off): the same small props in the same places on every launch, most of all in Container Row.
## The reactive props (react44.gd in five areas, react73.gd) are fitted a cluster a physics frame from frame 3 or 4, each
## spot tested against what stands there. The fight hazards (systems/hazards.gd) go in from frame 4, and since spike447
## as many a frame as fit in 2.5 ms of real time. So the clock decided which hazards were in when a cluster was tested.
## Container Row is the last on both lists: about one launch in three (cloud), its steam vent came too late, a prop
## landed on the vent, the props' dice ran on from there and some 50 props of the row lay elsewhere.
## Now a fixed number of hazards goes in each frame, about what 2.5 ms held. The layout is the one with all of them in at
## once (as before spike447), but for one tin in the plaza. Checked the same with 5, 6, 7 and 8 a frame.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-arena497")
const PER_FRAME := 5

## may the hazards' pass put another piece in this frame? n: pieces already in this frame, until: spike447's time limit (us)
static func more(n: int, until: int) -> bool:
	var k := _force()
	if k > 0: return n < k
	if ON: return n < PER_FRAME
	return Time.get_ticks_usec() < until

## (check: `--arena497-force=<n>` puts n pieces in a frame, to play a slow machine (1) or all at once (99))
static func _force() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arena497-force="): return int(a.substr(17))
	return 0
