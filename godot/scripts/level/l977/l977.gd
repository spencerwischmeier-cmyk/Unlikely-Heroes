extends RefCounted
## l977 (`--no-l977` = off, PC only): the Spice Bazaar's two missing stall keepers.
## life48 plans a goat at the spice stall and a bird that ducks behind the counter at the pots stall, and dropped both on
## every launch: the goat's place is on the terrace's edge wall (closeup392 moved it there, out of the drawn canopy), and the
## bird's is on the crates stacked behind its stall. Both stalls have bare floor between the counter and the low back edge of
## the canopy, 0.4 m deep and over 1 m wide, so they stand there, facing the street over the counter.
## The bird is a keeper like the other three now (vend227 gives it its work loop) instead of one that ducks: life48 ducks it by
## sinking it 1.1 m into the ground, and from the open end of the stall its head stuck out of the paving.
## Built last and with life48's random numbers put back, so everybody else and every bird is the same as before.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l977") and not Device.phone()
const GOAT := Vector3(-103.8, 0.0, 52.72)
const BIRD := Vector3(-89.72, 0.0, 50.5)      # its face between two pots on the counter

static func keepers(life) -> void:
	var was: int = life.rng.state
	life._person("goat", GOAT, PI, "idle", "stall", 2, 0, false)
	life._person("bird", BIRD, PI + 0.08, "idle", "stall", 0, 0, false)
	life.rng.state = was
