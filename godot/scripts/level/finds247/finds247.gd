extends RefCounted
## finds247 (H52, `--no-finds247` = off): small moves of level 1's washers / pages after the finds audit (finds247_probe.gd).
## Each move is a nudge in place (never another area), applied to Game.level.pickup_spots at build time, before the collectibles
## are placed, so the totals do not change and a save that already holds the find keeps it (the key is the id, not the spot).
##   dw1   the Depot mezzanine washer sat in the north-east corner, 1.6 m off the fence and 3 m from the crate stack: from the top of the
##         Line 2 belt and across the mezzanine 2 of 8 eye-height views saw it (the fence and the crates took the rest). 1.4 m out
##         toward the middle of the deck, still behind the "OPEN BAY 3" button stand.
const MOVES := {
	"washer:dw1": Vector3(-0.5, 0.0, 1.4),
}

static func apply(L) -> int:
	var n := 0
	for s in L.pickup_spots:
		var k := "%s:%s" % [s.kind, s.id]
		if MOVES.has(k): s.pos = (s.pos as Vector3) + MOVES[k]; n += 1
	return n
