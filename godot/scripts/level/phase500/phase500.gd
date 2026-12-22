extends RefCounted
## phase500 (`--no-phase500` = off, `--phase500-check` compares each list with one made in one go; PC / web, like the two scripts it serves).
## In calm play two camera helpers list what they may hide again every 2 to 2.5 s, each list in one frame:
##   CAM187   ~600 units (awnings, crates, containers, signs, Gizmarts, padlocks)
##   CAM160   the magnet crates' meshes and every small react prop's
## Here a list is made a slice a frame, beside the one in use, and swapped in when it is whole. The work starts early enough
## that no list gets older than it used to at 60 fps. The first list of a level is still made at once.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-phase500")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--phase500-check")
const C331 := preload("res://scripts/level/cam331/cam331.gd")
const O636 := preload("res://scripts/level/o636/o636.gd")
const C495U := preload("res://scripts/level/cam495/cam495_units.gd")
const EVERY187 := 1.7              # s between starts (a list takes ~15 frames; it was 2.0 s in one go)
const EVERY160 := 2.2              # (it was 2.5 s)
const SLICE := 64                  # crates or blocks a frame
const PROPS := 40                  # react props a frame
static var checks := [0, 0]
static var _hooked := false

static func count(same: bool, what: String) -> void:
	if not _hooked:
		_hooked = true
		(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(func(): print("[phase500-check] %d lists, %d differ" % checks))
	checks[0] += 1
	if checks[0] % 20 == 0: print("[phase500-check] %d lists, %d differ" % checks)
	if not same: checks[1] += 1; print("[phase500-check] differs: ", what)

# ------------------------------------------------------------------ CAM187
## one cam187 list in the making; `c` is cam187
class Units:
	var out: Array = []
	var stage := 0
	var at := 0
	var src: Array = []
	var keep := {}
	var loose = null                 # o636: cam495's props round Vesk, still to be looked at
	var from := Vector3.INF          # where Vesk was when it began (check only)

	## one frame's work; true when `out` is whole
	func step(c: Node) -> bool:
		var L: Node = Game.level
		match stage:
			0:
				if Game.player: from = Game.player.global_position
				out.append_array(c.awnings)
				c.add_static(out, 0)
			1:
				out.append_array(C331.gizmarts(L))
				src = C331.crates(L)
			2:
				var to := mini(at + SLICE, src.size())
				while at < to:
					if is_instance_valid(src[at]): C331.crate_unit(src[at], keep, out)
					at += 1
				if at < src.size(): return false
				C331.crates_done(keep); at = 0
			3: c.add_static(out, 1)
			4:
				if not O636.ON: c.add_static(out, 2)
				elif loose == null:      # o636: cam495's props and the tuning a slice a frame
					c.add_static(out, 4); loose = C495U.around(L)
					return false
				else:
					var to := mini(at + SLICE, loose.size())
					while at < to:
						if C495U.whole(loose[at]): out.append(loose[at])
						at += 1
					if at < loose.size(): return false
					out.append_array(C495U.stalls()); at = 0
			5:
				if not O636.ON: c.add_static(out, 3)
				else:
					c.add_static(out.slice(at, at + O636.TUNE), 3); at += O636.TUNE
					if at < out.size(): return false
					at = 0
			6: src = c.block_ids()
			7:
				var to := mini(at + SLICE, src.size())
				while at < to: c.add_block(src[at], out); at += 1
				return at >= src.size()
		stage += 1
		return false

# ------------------------------------------------------------------ CAM160
class Props:
	var crates: Array = []
	var react: Array = []
	var src: Array = []
	var at := -1

	func step(c: Node) -> bool:
		if at < 0:
			c.list_crates(crates)
			for r in c.react_roots(): src.append_array((r as Node).get_children())
			at = 0
			return false
		var to := mini(at + PROPS, src.size())
		while at < to:
			if is_instance_valid(src[at]): c.list_react(src[at], react)
			at += 1
		return at >= src.size()

# ------------------------------------------------------------------ check
## the sliced list against one made in one go now. A crate that broke or fell while it was made may differ: those are left out.
static func _id(u: Dictionary) -> String: return "%s|%d|%d|%s" % [u.name, u.ms.size(), u.get("key", 0), u.get("near", 0)]

static func check_units(c: Node, got: Units) -> void:
	var l := Units.new()
	while not l.step(c): pass
	var a := got.out; var b := l.out
	# cam220, cam325 and cam495 list what is near Vesk: that part is only the same if he stood still (it is at most as old as it used to get)
	if got.from.distance_to(l.from) > 0.01:
		var near := func(u): return not (String(u.name).begins_with("c220") or String(u.name).begins_with("back325") or u.has("c495"))
		a = a.filter(near); b = b.filter(near)
	_compare(a.map(_id), b.map(_id), "cam187")

static func check_props(c: Node, got: Props) -> void:
	var l := Props.new()
	while not l.step(c): pass
	_compare(got.react, l.react, "cam160 props")
	_compare(got.crates.map(func(e): return e.n), l.crates.map(func(e): return e.n), "cam160 crates")

static func _compare(a: Array, b: Array, what: String) -> void:
	if a == b: count(true, what); return
	count(false, "%s: %d and %d entries, only in one: %s" % [what, a.size(), b.size(), str(a.filter(func(x): return not b.has(x)).slice(0, 3) + b.filter(func(x): return not a.has(x)).slice(0, 3))])
