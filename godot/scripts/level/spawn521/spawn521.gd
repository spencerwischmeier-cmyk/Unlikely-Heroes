extends RefCounted
## spawn521 (`--no-spawn521` puts the old way back): what one bot costs to create when a wave arrives. A bot takes its own
## copy of its model's materials (it flashes and is tinted alone), but it took one per mesh piece: a crew roller's riveter
## arm is 14 pieces painted with 5 materials, so a work crew made 48 copies where 18 do. Now a bot makes one copy of
## each material it wears (enemy.gd _collect), and all plated rollers share one set of plate and rivet shapes.
## Same bots, same frame, same looks, no random draws added or taken.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-spawn521")
static var _shapes := {}      # name -> mesh

## The shape called `key`, made by `make` the first time.
static func shape(key: String, make: Callable) -> Mesh:
	if not ON: return make.call()
	if not _shapes.has(key): _shapes[key] = make.call()
	return _shapes[key]
