extends RefCounted
## load498: hitches in the first ~20 s after Continue / New Game (`--no-load498` = the old way). Found with boot299's logger
## and `--b299-prof` / `--p193-spike`: passes that go over the whole level once, some seconds after it is up, in one frame
## or in steps of a fixed number of things. They now stop after SLICE_US and go on next frame; same things, same order.
##   decal358  floor-stain boxes (0.24 s in one frame on the cloud box, 2 s after the start), nearest first; characters
##             still leave the stains' layer in the first frame, so nobody wears a stain meanwhile (`--load498-stains`)
##   snd148    where cloth hangs (0.1 s, at 6 s)
##   zfight240 its second look for late decals (0.05 s, at 3 s)
##   img495    thin lines (0.05 s, at ~18 s)
##   zzz_batcher  reading the pieces it merges starts a frame after they are grouped and goes on a few ms a frame
##   vfx255    its two late looks (4 s, 16 s); lights226 (24 s): each search in a frame of its own
##   windsnd365, impactfx336, hitsurf381  steps of 400 / 800 meshes (0.04-0.05 s each) are now steps of time
static var ON := not OS.get_cmdline_user_args().has("--no-load498")
const SLICE_US := 4000

## true when the slice that began at `t0` (usec) is used up; with load498 off, `old` decides
static func due(t0: int, old := false) -> bool:
	return Time.get_ticks_usec() - t0 > SLICE_US if ON else old
