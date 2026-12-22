extends RefCounted
## menu500 (2026-12-22): opening the pause menu, the shop or the level-up card no longer freezes the picture. `--no-menu500` = off.
## When the tree pauses, the engine tells every node, and every node then resets the motion smoothing of ALL nodes under it, so
## a node six deep is reset six times (about 45-75 ms on the cloud box with this level's 30,000 nodes, every time).
## With the smoothing switched off for the pause itself that does not happen. It comes back on a frame later, under the menu,
## which resets everything once. While paused nothing moves, so there is nothing to see of it.
static var ON := not OS.get_cmdline_user_args().has("--no-menu500")
static var _off := false

## pause the tree (in place of `tree.paused = true`)
static func pause(tree: SceneTree) -> void:
	if not ON or tree.paused or not tree.physics_interpolation or OS.has_feature("web"):
		tree.paused = true; return
	tree.physics_interpolation = false
	tree.paused = true
	_off = true
	tree.process_frame.connect(func(): tree.process_frame.connect(_back.bind(tree), CONNECT_ONE_SHOT), CONNECT_ONE_SHOT)

static func _back(tree: SceneTree) -> void:
	if _off: _off = false; tree.physics_interpolation = true
