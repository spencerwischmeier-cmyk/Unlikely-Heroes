extends RefCounted
## unclip: visual pass 1, items 4 and 5 (Spencer approved 2026-12-09): bunting through solid things and the
## WELCOME TO DOCK PLAZA sign cut by the viaduct. `--no-unclip` puts everything back as it was.
##
## What each report item turned out to be (and what this does):
##  - Bunting through the Signal Mast dish (stills 23/24): the wayfinding string over the dish deck's rail edge
##    (areas/zz_wayfind.gd BUNTING, thin poles + cord + pennants). float177 already removes every wayfinding string,
##    so nothing is left to move; checked in a fresh render (no strand in front of the dish).
##  - Bunting through the Roof Gardens sign beam (still 18): the long lawn strand (areas/gardens.gd, lamp to lamp,
##    19 m diagonal, sagging to 2.9 m over the lawn). It never touches the sign; it hangs at the follow camera's
##    height, so the camera sits inside the cord and the cord reads as a plank running into the sign beam.
##    `garden_strand()` hangs it from the lamp caps with a tighter sag, so its lowest pennant tip clears a 3.1 m
##    camera over the lawn.
##  - WELCOME TO DOCK PLAZA cut (stills 04/51): two things stand between the viaduct and the sign: the last
##    overhead-cable pylon's arm (z 57, its lattice arm crosses the lettering from the walk's camera height) and
##    the last pair of twin lamp posts (z 47.2, 0.8 m in front of the board, their heads over the W-E and the A).
##    `mast_z()` moves that pylon to z 53 (the cable is lower there, so its arm stays under the sight line) and
##    `lamp_z()` moves the lamp pair to z 50 (they still light the gate, but outside the board's outline).
##    The beacon beam in front of the sign is vis181's item 1, left alone here.
##  - Re-check of vis181's two sign moves:
##    GATE CLOSED: vis181 levelled the board, but its loop also caught sign_dress's raised lettering copies (Label3Ds
##    named Raise0-2 under each label, same text) and moved the LABELS 3.1 m up, edge-on: the board read blank.
##    vis181._signs now skips labels whose parent is a label (one-line fix in vis181.gd).
##    ALL SERVICES CANCELLED: a 16 m board hung under the Scrapline Halt gantry deck, behind the top of the stair;
##    vis181's +1.4 m lift pushed one end into the deck and off its two floor posts, and the stair still crossed
##    it. With unclip on it is rehung on the gantry's south face east of the stair (7 m board, smaller lettering,
##    two short hanger rods) and vis181 leaves it alone (areas/w_routes.gd).

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-unclip")

## the viaduct's overhead-cable pylons (areas/w_routes.gd): the last one moves off the sign's sight line
static func mast_z(z: float) -> float:
	return 53.0 if on() and is_equal_approx(z, 57.0) else z

## the viaduct's twin lamp posts (routes/routes_look.gd): the pair at the plaza gate stands back from the sign
static func lamp_z(z: float) -> float:
	return 50.0 if on() and is_equal_approx(z, 47.2) else z

## the Roof Gardens lawn strand (areas/gardens.gd): [a, b, sag], hung from the lamp caps (4.1 m) instead of
## partway down the poles (3.9 m), and pulled tighter (sag 1.0 -> 0.3)
static func garden_strand(a: Vector3, b: Vector3, sag: float) -> Array:
	if not on(): return [a, b, sag]
	return [a + Vector3(0, 0.2, 0), b + Vector3(0, 0.2, 0), 0.3]
