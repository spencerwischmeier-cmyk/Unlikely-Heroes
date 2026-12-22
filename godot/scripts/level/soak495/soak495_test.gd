extends Node
## `--soak495-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): the long-session fixes, one check each.
## With --no-soak495 the pad check fails (the bug it guards against).
const H := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
const Flake := preload("res://scripts/level/flake265/flake265.gd")
var fails := 0

func _check(what: String, ok: bool) -> void:
	print("[soak495-test] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok: fails += 1

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	for i in 240:
		if not await Flake.frame(self): return
	# a mark whose node went with the old scene, after one that sits on something that moved
	var col := Node3D.new(); add_child(col)
	var mark := Node3D.new(); add_child(mark)
	var gone := Node3D.new()
	H._marks.assign([[mark, col, col.global_transform, mark.global_position], [gone, col, col.global_transform, Vector3.ZERO]])
	gone.free()
	col.position.x += 1.0
	H.step_marks(0.2)
	_check("a freed scorch mark is dropped and the list goes on (%d left)" % H._marks.size(), H._marks.is_empty() and not mark.visible)
	col.queue_free(); mark.queue_free()
	# one bounce, one pop, nothing left in the table
	var R: Node = Game.level.find_child("React167", true, false)
	var pad = null
	for b in Game.level.bouncers: if is_instance_valid(b.node) and (b.node as Node3D).is_inside_tree(): pad = b; break
	_check("a bounce pad to test", R != null and pad != null)
	if R != null and pad != null:
		var n0: int = R.stats.pads
		Game.player.global_position = pad.pos + Vector3(3.0, 0.5, 0)
		var s := 1.0
		while s > 0.0:
			pad.squash = s; R._step_pads(pad.pos); s -= 5.0 / 144.0
		pad.squash = 0.0; R._step_pads(pad.pos)
		_check("one pop for one bounce (%d), table empty (%d)" % [R.stats.pads - n0, R._pad_seen.size()], R.stats.pads - n0 == 1 and R._pad_seen.is_empty())
	print("[soak495-test] %s" % ("ALL PASS" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(0 if fails == 0 else 1)
