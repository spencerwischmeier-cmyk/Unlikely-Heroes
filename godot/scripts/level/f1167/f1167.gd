extends RefCounted
## f1167 (2026-12-26, PC only, `--no-f1167` = as before): pieces of the level that are freed while a script still holds them. For the first
## 15 s of a level the batcher frees hundreds of loose meshes, later props go. A list of them asked `is_instance_valid(n)` one line too
## late: `var n: Node3D = e.node` is already a script error when the piece is gone, and the function stops there, with the rest of the
## list undone. `here()` gives null for a piece that is gone, so the check on the next line works.
##   under500   its engines hang where the old discs were, looked up over many frames: one disc merged meanwhile, and no island had any
##   plat173    asking a freed platform for its children crashed the game
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-f1167")

static func here(n: Variant) -> Variant:
	return null if ON and not is_instance_valid(n) else n
