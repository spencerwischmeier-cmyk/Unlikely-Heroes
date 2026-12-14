extends Node
## fix354 test helper (`--fix354-prebuild`): builds fly339's occupancy map for the whole level in one go as soon as the level's batcher is
## done, instead of in 2.5 ms slices nearest Vesk first (which takes about 45 s headless; a test fight that starts at once would
## run on a half built map, as a player who runs round the level for a minute or two never would). Test runs only.
const F := preload("res://scripts/level/fly339/fly339.gd")
func _process(_dt: float) -> void:
	var m = F.me
	if m == null or m.built: return
	if not m._started: m._process(0.0)
	if not m._started: return
	var t0 := Time.get_ticks_msec()
	while not m.built and Time.get_ticks_msec() - t0 < 180000: m._process(0.0)
	print("[fix354] map prebuilt in %d ms: %s" % [Time.get_ticks_msec() - t0, str(m.stats)])

func _exit_tree() -> void:
	var F4 = preload("res://scripts/level/fix354/fix354.gd")
	print("[fix354] stats ", F4._stats)
	if OS.get_cmdline_user_args().has("--fix354-floats"):
		for b: AABB in F4._floats: print("[fix354-float] ", b.position.snapped(Vector3.ONE * 0.1), " size ", b.size.snapped(Vector3.ONE * 0.1))
