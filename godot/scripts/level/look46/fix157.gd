extends RefCounted
## fix157: keep look46's random roof clutter (vent stacks, rain tanks, chimneys, aerials) off the Rooftop Run.
## look46 picks wall spots by scanning the finished level with physics queries, and which spots it picks changes
## from run to run (it depends on how far the physics server has registered the colliders when the scan runs). Some
## runs stood a vent stack on the Kettle's roof, against Bolt & Blossom's west wall, right where the broken-ladder
## double jump has to go: Vesk clipped it, lost the run-up and came down short of the lip (traversal case
## terrace_roof_ledge ended at y 8.8 instead of 10.3, about one run in three). The ledge now always has a clear approach.
##   --no-fix157   leave look46's placement as it was

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-fix157")

## circles [centre xz, radius] that look46 must not dress (same form as its own _keep list)
static func keep() -> Array:
	if not on(): return []
	return [
		[Vector2(-63.2, 21.65), 3.2],   # Bolt & Blossom's west wall above the Kettle's roof: the ladder jump and ledge grab
		[Vector2(-66.3, 21.65), 2.2],   # the Kettle's roof east half, the approach run
	]
