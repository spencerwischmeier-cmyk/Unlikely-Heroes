extends RefCounted
## f705 (`--no-f705` leaves it out; all tiers): the floodlight towers' solid post stands on the drawn pole. The placers put a
## prop's box in the middle of its whole model, and the lamp head hangs out to one side, so the post stood 0.17 to 0.29 m in
## front of the pole: Vesk stopped against nothing there and sank into the pole behind it. (docks, depot, yard, junkyard; the
## Crane Bot arena's two towers had it first, f668/f699.)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f705")
const AT := Vector3(0.053, 0, -0.362) / 9.0      # the pole in the model's own space (the light looks along +z), for each m of height
const WIDE := 0.36 / 9.0                         # the post's width for each m of height (the pole is 0.26 m thick on a 9 m tower)
const LEAST := 0.24

static var _wait: Array = []

## `cs` is the box a placer just made for the model `name`, `h` m tall. It moves only once the whole level is built (settle):
## the loose props find their places by dodging solids, so a post that moved earlier would shuffle them all over the level.
static func fit(name: String, cs: CollisionShape3D, h: float) -> void:
	if ON and name.get_file() == "floodlight": _wait.append([cs, h])

static func settle() -> void:
	for x in _wait:
		if not is_instance_valid(x[0]): continue
		var cs: CollisionShape3D = x[0]; var h: float = x[1]; var w := maxf(WIDE * h, LEAST)
		(cs.shape as BoxShape3D).size = Vector3(w, h, w)
		cs.position = AT * h + Vector3(0, h * 0.5, 0)
	_wait.clear()
