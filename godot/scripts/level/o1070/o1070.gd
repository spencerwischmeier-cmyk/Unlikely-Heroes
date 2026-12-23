extends RefCounted
## o1070 (`--no-o1070`; PC only): the frame the Crane Bot falls apart did everything at once: his own blast, the scrap, every steel crate
## bursting, the reward, the banner and the save (63-78 ms on the cloud box, where a frame of the fight takes 30-40). His blast, the scrap
## and the wreck stay in that frame. What follows from them comes one a frame: the story's end of the fight, the extra-big moment, the crates.
const O838 := preload("res://scripts/level/o838/o838.gd")      # (its wait ends when the game closes in between)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1070") and preload("res://scripts/device.gd").tier() == "pc"

## runs `steps` in the coming frames, one in each (off: all of them now). The first step is the story's. `n` is a node of the fight: gone with the level, so are they
static func one_a_frame(n: Node, steps: Array[Callable]) -> void:
	if not ON: steps.append(steps.pop_front())      # as before: the story hears of it last
	for s in steps:
		if ON and not await O838.frame(n): return
		if s.is_valid(): s.call()

## the crates go off after him: until its turn a crate does nothing more (it can't be pulled, fall or hit)
static func crates(list: Array) -> Array[Callable]:
	var out: Array[Callable] = []
	for c in list:
		if not is_instance_valid(c): continue
		if ON: c.set_physics_process(false)
		out.append(func() -> void: if is_instance_valid(c): c.smash(true))
	return out
