extends RefCounted
## o772 (2026-12-23): the freeze right after Continue and New Game. `--no-o772` turns it off. Same level, less at once:
##  - SHAPES  load614 stopped handing out its kept shapes at the title, but the hazards, the react props, the story moments and
##            the dressed blocks go in during the first seconds of play and draw theirs then. Those shapes have a file of their
##            own now ("play_*.bin", read with the other one), open until PLAY seconds into play.
##  - TICKS   the level's first jobs are spread over its first physics ticks, but the first frame is long, so the engine made
##            up for it with 8 ticks in the next one and they all came at once again. For the first TICKS ticks after the press
##            it may do one or two a frame. The clock stands still for the rest, under the darkening title.
##  - TITLE   four more searches through the whole level (stacked crates, gulls, koi, a topiary) run under the title (press561).
##  - CROWD   the crowd's path grid took its share of work every tick, eight times in a slow frame: four a frame at most.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o772")
const PLAY := 15.0
const TICKS := 30
const STEPS := 2
const SINGLE := 10      # the first ones, one a frame: the floor dressing and the grass are one tick each

static var _easing := false
static var _black := false      # o1073: nothing to be seen, more ticks a frame
static func black(steps: int) -> void:
	if _easing: _black = true; Engine.max_physics_steps_per_frame = steps

## menus._start, last line
static func pressed(tree: SceneTree) -> void:
	if not ON or _easing or Engine.max_physics_steps_per_frame <= STEPS: return
	_easing = true; _black = false
	var was := Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1
	for i in TICKS:
		await tree.physics_frame
		if i == SINGLE and not _black: Engine.max_physics_steps_per_frame = STEPS
	Engine.max_physics_steps_per_frame = was
	_easing = false
