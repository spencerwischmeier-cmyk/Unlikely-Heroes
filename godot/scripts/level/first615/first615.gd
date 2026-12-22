extends RefCounted
## first615 (2026-12-22): freezes in the first seconds after New Game and Continue left by the newest layers. `--no-first615`
## = as before; `--first615-check` also does each search the old way and prints any difference.
##   stall584     the sky ferry's hull was drawn point by point 1 s into play (the biggest freeze left): drawn with the level now
##   bird513      the birds' shapes were drawn when the birds came, 5 s in: the same
##   jobs500      the snoop cams and the courier drone were drawn as the first of their jobs started: the same
##                (load614 keeps the first two on disk, so from the second launch on they cost nothing)
##   rails31, liberation, sway300, haze577   each began with a search through the whole level in one frame: spike435's walk, a slice a
##                frame, gives the same list
##   sway300      looked at 500 pieces a tick however long that took: 2.5 ms a tick. One wide flat piece alone took 40 ms: now none
##   plaza178     asks boot299's kept list of scatter groups
##   craft452     the far airships' lanes: the boxes near them, the bends and the first step were one tick, now three
##   life107      the head-turning layer of everyone near was set up in one frame: two people a frame
static var ON: bool = not OS.get_cmdline_user_args().has("--no-first615")
const S435 := preload("res://scripts/level/spike435/spike435.gd")
const Device := preload("res://scripts/device.gd")
const SLICE_US := 2500

## load312.at_title: the level is built, the title not drawn yet
static func shapes() -> void:
	if not ON or Device.tier() != "pc": return
	preload("res://scripts/level/bird513/bird513.gd").draw_all()
	preload("res://scripts/level/jobs500/jobs500.gd").draw_all()
	const HULL := "res://models/dockskit/dk_blimp.glb"        # life.gd's ferry
	if not ResourceLoader.exists(HULL): return
	var n: Node = (load(HULL) as PackedScene).instantiate()
	preload("res://scripts/level/stall584/stall584.gd").fit(n, "dk_blimp")
	n.free()

## One whole-level search, a slice a call: step() until it returns true. `out` then holds the instance ids of what
## L.find_children("*", cls, true, false) gave when it began (only those that carry `script`, when one is given; `cls` may
## name two classes, "A,B"), and
## nodes() the ones still in the level.
class Search:
	static var CHECK: bool = OS.get_cmdline_user_args().has("--first615-check")     # (an inner class can't see the outer one's)
	var out: Array = []
	var _w: S435.Walk
	var _cls: PackedStringArray
	var _script: Script
	var _was: Array = []
	func _init(L: Node, cls: String, script: Script = null) -> void:
		_w = S435.Walk.new(L); _cls = cls.split(","); _script = script
		if CHECK: _was = L.find_children("*", "Node", true, false).filter(_is).map(func(n: Node) -> int: return n.get_instance_id())
	func _is(n: Node) -> bool:
		return (n.is_class(_cls[0]) or _cls.size() > 1 and n.is_class(_cls[1])) and (_script == null or n.get_script() == _script)
	func _see(n: Node) -> void:
		if _is(n): out.append(n.get_instance_id())
	func step() -> bool:
		if not _w.done and not _w.step(Time.get_ticks_usec() + SLICE_US, _see): return false
		if CHECK: _check()
		return true
	func nodes() -> Array:
		return _here(out).map(func(id: int) -> Node: return instance_from_id(id))
	func _here(ids: Array) -> Array:
		return ids.filter(func(id: int) -> bool: var n := instance_from_id(id) as Node; return n != null and n.is_inside_tree())
	func _check() -> void:
		var now := _here(out); var old := _here(_was); var miss := {}
		for id in old:
			if now.has(id): continue
			var n: Node = instance_from_id(id); var k := "%s in %s" % [n.get_class(), n.get_parent().get_class()]
			miss[k] = int(miss.get(k, 0)) + 1
		print("[first615-check] %s: %d, %s" % [_cls, now.size(), "same" if now == old else "DIFFERS: old way %d, missing %s" % [old.size(), miss]])
