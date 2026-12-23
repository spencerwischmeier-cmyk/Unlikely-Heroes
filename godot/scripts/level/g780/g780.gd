extends RefCounted
## g780 (2026-12-23): after a Continue the areas freed before look freed from the first picture.
## liberation.gd looked the level over 1.2 s after the press, a slice a frame, and put the freed areas in their end state on its next
## look at the save: fires went out, thick smoke turned pale, wrecked stalls stood up again and luggage vanished 2-2.5 s in, in view.
## With a save that has a freed area it now looks as soon as ground.gd has laid out the panic's litter and fires (its first physics
## tick), in bigger slices (the title still covers the picture), restores the areas in the same frame, and boot299's title hold waits
## for it (inside its own 2 s cap). New Game and saves with nothing freed: as before.
## `--no-g780` = as before.
static var ON := not OS.get_cmdline_user_args().has("--no-g780")
const F757 := preload("res://scripts/level/f757/f757.gd")
const Calm := preload("res://scripts/level/calm172/calm172.gd")
const MIN_TICKS := 3
const SLICE_US := 12000         # a frame's share of the search while the title covers (spike498's usual slice otherwise)

static var _wait := false       # (set again by every press on the title)
static var _f0 := 0

## menus.gd, right after f757 heard whether it was Continue; the save is read by now
static func pressed() -> void:
	_wait = false; _f0 = Engine.get_physics_frames()
	if not ON or not F757.resumed(): return
	var areas: Dictionary = load("res://scripts/systems/liberation.gd").AREAS
	for a in areas:
		if Game.is_complete(areas[a].zone): _wait = true; return

## liberation.gd may look now: the litter, wrecks and fires ground.gd scatters in its first physics tick are there
static func look_now() -> bool:
	if not _wait or Engine.get_physics_frames() - _f0 < MIN_TICKS: return false
	return not preload("res://scripts/level/boot299/boot299.gd")._builders_done(Game.level).has("ground.gd")

static func _share() -> int: return preload("res://scripts/level/o1073/o1073.gd").BLACK_US if preload("res://scripts/level/o772/o772.gd")._black else SLICE_US      # o1073
## o1073: a turn every frame while the title or the black cover hides the level (o870's purse had the search wait in line behind the others')
static func turn(n: Node) -> bool:
	if _wait and preload("res://scripts/level/o1073/o1073.gd").ON: return await preload("res://scripts/level/flake265/flake265.gd").frame(n)
	return await preload("res://scripts/level/o870/o870.gd").frame(n)
static func early() -> bool: return _wait
static func waiting() -> bool: return _wait
static func done() -> void: _wait = false
static func slice() -> int: return _share() if _wait else preload("res://scripts/level/spike498/spike498.gd").SLICE_US
static func budget() -> float: return _share() / 1000.0 if _wait else preload("res://scripts/level/hitch241/hitch241.gd").BUDGET_MS

## the way a stall faces that is set up where the wreck at xf lay. calm172 clears the wrecks in the walking line a moment later (its
## record of them loses the facing, so those stalls have always stood square, live and restored): the early look keeps them so
static func facing(xf: Transform3D) -> float:
	if _wait and Game.level:
		for c in Game.level.get_children():
			if c.get_script() == Calm and c._litter_on and not c._done and c._route_dist(xf.origin).x <= Calm.WRECK_LINE: return 0.0
	return xf.basis.get_euler().y
