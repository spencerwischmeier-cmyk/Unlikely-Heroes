extends RefCounted
## flake265: rare errors in the test battery. `--no-flake265` turns its runtime changes off.
##  - Headless runs (all the automated tests) use Godot's dummy renderer, whose mesh table is not thread-safe
##    (the real renderers' is). load246's preload and hitch200's warm-up load models on the engine's loader
##    threads while the main thread builds the level, and now and then a mesh made on a loader thread went
##    missing from that table ("Parameter "m" is null" in mesh_get_surface*). Whoever read it next then failed:
##    the static batcher built from an array of nulls (zzz_batcher._build_job, "Nil to PackedVector3Array"),
##    hitch200/pop222 logged engine errors. Both preloads only smooth load hitches, which headless has no use
##    for, so headless runs skip them. Players (real renderer) are unchanged.

static func no_threaded_loads() -> bool:
	return DisplayServer.get_name() == "headless" and not OS.get_cmdline_user_args().has("--no-flake265")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-flake265")

## Safe waits for coroutines in nodes: `if not await F.frame(self): return`. A node taken out of the tree while it
## waits (a scene reload, a level freed mid-build) gets false instead of resuming with no tree (get_tree() null:
## "Invalid access to property or key 'process_frame' on a base object of type 'null instance'"). A freed node's
## coroutine is dropped by the engine either way.
static func frame(n: Node, physics := false) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree(): return false
	var t := n.get_tree()
	await (t.physics_frame if physics else t.process_frame)
	return is_instance_valid(n) and n.is_inside_tree()

## the same for `await get_tree().create_timer(...).timeout` (same arguments as create_timer)
static func wait(n: Node, secs: float, process_always := true, process_in_physics := false, ignore_time_scale := false) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree(): return false
	await n.get_tree().create_timer(secs, process_always, process_in_physics, ignore_time_scale).timeout
	return is_instance_valid(n) and n.is_inside_tree()

## Scene reload with no gap: reload_current_scene() takes the old scene out of the tree at once but frees it only
## later in the frame (or the next one when called from input or physics), and every coroutine in it waiting on a
## tree signal resumed in between with no tree (the "after reload" script errors in wind225, dodger199, look164,
## liberation ...). The engine drops a freed node's coroutines quietly, so the old scene is freed right away.
## Call it deferred (`F.reload.call_deferred(get_tree())`), never from inside the old scene's own call stack.
static func reload(tree: SceneTree) -> void:
	var old := tree.current_scene
	tree.reload_current_scene()
	if on() and old != null and is_instance_valid(old): old.free()
