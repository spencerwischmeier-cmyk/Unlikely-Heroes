extends RefCounted
## hitch241: one-off frame hitches after the 2026-12-10/11 living-world batch.
## The one-shot builds that run a few seconds after the level is up (z-fight pairing, sky lane detours, platform
## slabs, prop seating, camera units, Dodger's prop grid ...) each did all their work in one frame (30-900 ms on the
## cloud box). With this on they share a small per-frame time budget: a long loop checks `busy()` between items and,
## once the frame's budget is spent, waits for the next frame (`await H241.wait()`) and carries on where it stopped.
## Same work, same order, same results; it just finishes a little later, while nothing on screen depends on it yet.
## `--no-hitch241` turns it off (every build runs in one go again).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hitch241")
const BUDGET_MS := 4.0

static var _frame := -1
static var _start := 0

## true when this frame's slice budget is spent (the first check in a frame starts the clock)
static func busy(budget_ms: float = BUDGET_MS) -> bool:
	if not ON: return false
	var f := Engine.get_process_frames()
	var now := Time.get_ticks_usec()
	if f != _frame:
		_frame = f; _start = now
		return false
	return now - _start > int(budget_ms * 1000.0)

## wait for the next frame (for static builders that have no get_tree())
static func wait() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame

## `boxes` (AABBs) ordered by position.x, like sort_custom(func(a, b): return a.position.x < b.position.x) but with the
## engine's own sort on Vector2(x, index) keys: tens of thousands of boxes in ~10 ms instead of 100+ ms of script calls
static func sort_boxes_x(boxes: Array) -> Array:
	var keys: Array = []
	keys.resize(boxes.size())
	for i in boxes.size(): keys[i] = Vector2((boxes[i] as AABB).position.x, i)
	keys.sort()
	var out: Array = []
	out.resize(boxes.size())
	for i in keys.size(): out[i] = boxes[int((keys[i] as Vector2).y)]
	return out

## the same for seat109's candidates ({ wa: AABB, ... } ordered by wa.position.x)
static func sort_cands_x(cands: Array) -> Array:
	var keys: Array = []
	keys.resize(cands.size())
	for i in cands.size(): keys[i] = Vector2((cands[i].wa as AABB).position.x, i)
	keys.sort()
	var out: Array = []
	out.resize(cands.size())
	for i in keys.size(): out[i] = cands[int((keys[i] as Vector2).y)]
	return out
