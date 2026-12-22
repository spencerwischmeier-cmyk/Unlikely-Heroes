extends RefCounted
## perf501 (2026-12-22): CPU cost of the smaller always-on scripts, cut without changing what they do. Found with perf193's
## per-node profiler (report: /mnt/project-files/manager/perf501/). `--no-perf501` turns every cut off.
## `--perf501-check` works out the old answer next to the new one and prints "[perf501-check] N checks, M differences".
## The idea is the same in each: a script that walked its whole list every frame to find the few things near Vesk or the
## lens walks a short list instead, kept with a margin wider than anything can move before it is made again.
##   LAMPS   lights226: the lamps in range are listed on its own 0.5 s pass; the others are not touched between.
##   CROWD   calm172: the people who could come within its 30 m are listed again every 6th frame.
##   FRAMES  cam149: pieces near the lens are listed again when it has moved 3 m or every 20th frame.
##   STOOD   cam254: bodies and handles near Vesk are listed again when he has moved 2 m; a handle further off is looked at
##           when its mesh is shown or hidden (its own signal), and each once in a while all the same.
##   SOUND   occl363: a silent player that is already clear is passed over without a look at its record.
##   MACH    machsnd357: the time since a machine's last look is taken from the clock, not added up for each every frame.
##   FAR     garden_life: circling birds and the garden drones move every 3rd frame from outside the gardens.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-perf501")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--perf501-check")
static var checks := {}            # cut -> [checks, differences]
static var _hooked := false

static func count(cut: String, same: bool) -> void:
	if not _hooked:
		_hooked = true
		var tree := Engine.get_main_loop() as SceneTree
		if tree: tree.root.tree_exiting.connect(_print)
	var c: Array = checks.get(cut, [0, 0])
	c[0] += 1
	if not same: c[1] += 1
	checks[cut] = c

static func _print() -> void:
	var n := 0; var d := 0
	for k in checks: n += int(checks[k][0]); d += int(checks[k][1])
	print("[perf501-check] %d checks, %d differences %s" % [n, d, str(checks)])
