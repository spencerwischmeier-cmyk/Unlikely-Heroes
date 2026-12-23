extends RefCounted
## o1020 (`--no-o1020` = off, PC only; `--o1020-check` works out the old answer beside the new one and prints how often they differ):
## scripts that searched again and again for something that is hardly ever new. Timed with the switch flipped inside one run (tools/ab.gd); what a call costs is
## mostly the start (its data is out of the processor's cache by then), so fewer calls help and shorter ones hardly do.
##   dock180   every 30 ticks: every piece of the panic's dressing asked whether it is a crashed sky car. Now asked once; after that only
##             whether the ones found can be seen
##   citlook   after the boss, four times a second: everybody's place and look in one frame. Now a slice of the people a frame
##   vfix498   every 2 s: everything that may pop into view in one frame. Now 24 a frame
##   stuck497  120 times a second: a few pieces of a long round. Now twice as many, every second tick: the round takes as long
## Tried and dropped, no gain: the same for aa280, and a rest for cam149 while no steel frame is near.
const Device := preload("res://scripts/device.gd")
static var ON: bool = Device.tier() == "pc" and not Device.lite() and not OS.get_cmdline_user_args().has("--no-o1020")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o1020-check")
static var _n := {}        # what -> [checks, differences]
static var _hooked := false

static func count(what: String, same: bool) -> void:
	if not _hooked:
		_hooked = true
		(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(func(): print("[o1020-check] ", _n))
	var c: Array = _n.get_or_add(what, [0, 0]); c[0] += 1
	if not same: c[1] += 1
