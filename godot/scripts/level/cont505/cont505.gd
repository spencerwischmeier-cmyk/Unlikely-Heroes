extends RefCounted
## cont505: the level is the same after Quit to Title + Continue as on the first load. `--no-cont505` = the old way.
## Found by writing down every node of the level 27 s in, on the first load and after a Continue, and comparing.
##   glow170   lowers a glow once per material, but the lamp material is kept between levels: each Continue made its
##             list anew and the lamp heads (6.0, lowered to 3.0) were taken for a bright 3.0 lip and lowered again to 1.35
##   life70    (and life102, which builds on it) waits 150 ticks for the level's colliders, but counted from the launch: after a Continue it picked its
##             spots while the level was still being built, so 14 of life102's 16 stood elsewhere
##   life      the same wait (30 ticks) before a group of townsfolk is placed
static var ON := not OS.get_cmdline_user_args().has("--no-cont505")

## physics ticks since the first call for this node (since the launch with cont505 off)
static func ticks(n: Node) -> int:
	var now := Engine.get_physics_frames()
	if not ON: return now
	if not n.has_meta("cont505"): n.set_meta("cont505", now)
	return now - int(n.get_meta("cont505"))
