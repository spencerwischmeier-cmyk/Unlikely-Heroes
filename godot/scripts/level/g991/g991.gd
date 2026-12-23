extends RefCounted
## g991 (PC only, `--no-g991` = off): big shapes in kit groups no longer thin out too close. The engine picks a group's lighter version by the
## node's scale and never looks at the copies' own (measured in o740). The rocks hanging under the Market Terrace are a shape of 1 to 2 m drawn up
## to 31 times larger, so a version that should be under a pixel off was up to 31 pixels off, and the outline jumped as Vesk came near.
## The group's lod_bias makes up for it; squares cut from the group later (lod500, o732) take it along. Report: /mnt/project-files/manager/g991/
const LEAST := 5.0      # below this the change-over was looked at in motion and doesn't show
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g991") and preload("res://scripts/device.gd").tier() == "pc"

## the lod_bias for a group with these places: the largest copy's middle side counts (a long thin beam is not a big one)
static func bias(xfs: Array) -> float:
	if not ON: return 1.0
	var big := 1.0
	for x: Transform3D in xfs:
		var s := x.basis.get_scale().abs(); big = maxf(big, s.x + s.y + s.z - maxf(s.x, maxf(s.y, s.z)) - minf(s.x, minf(s.y, s.z)))
	return minf(big, 40.0) if big >= LEAST else 1.0
