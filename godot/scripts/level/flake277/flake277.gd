extends RefCounted
## flake277: battery test flakes. `--no-flake277` turns its runtime changes off.
##  - A menu that unpaused the game on a button press (leaving Gizmart's shop with Circle, Resume, starting play) let that
##    same press reach Vesk now and then. Input.is_action_just_pressed() is true in the first physics tick after the press,
##    and if the menu closed before that tick ran (a frame with no tick: any frame rate above 60, or a hitch), the tick ran
##    unpaused and Vesk read the press too. Circle = DASH, so leaving the shop sometimes dashed him 4 m off the counter
##    (menus206's "Circle out doesn't dash the hero away"). Input.action_release can't end it: the pad button is still held.
##    unpause() keeps the tree paused until that tick is over. Engine.get_physics_frames() has already moved on when
##    physics_frame is emitted, at the start of a tick, before any node's _physics_process (checked in a bare project),
##    so the press's own tick is frames == f0 + 1 and the first safe one is f0 + 2. A menu that is back by then (`still`
##    false) keeps the pause.

static func unpause(tree: SceneTree, still: Callable) -> void:
	if OS.get_cmdline_user_args().has("--no-flake277"): tree.paused = false; return
	var f0 := Engine.get_physics_frames()
	while Engine.get_physics_frames() <= f0 + 1:
		await tree.physics_frame
	if still.call(): tree.paused = false
