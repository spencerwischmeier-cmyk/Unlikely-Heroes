extends Node
## yard501 check (`--yard501-test`, headless, with `--no-title --no-bots --no-cutscenes`): every hidden plat173 box has its
## textured top right on it, a block's lip hides and comes back with it, the PC pieces are there on PC and only there.
const Y := preload("res://scripts/level/yard501/yard501.gd")
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
var fails := 0
var n := 0

func _ok(good: bool, what: String) -> void:
	n += 1
	if not good: fails += 1
	print("[yard501-test] %s %s" % ["ok  " if good else "FAIL", what])

func _ready() -> void:
	# before the batcher merges the still pieces, after the level's deferred calls
	for i in 3: await get_tree().process_frame
	var L: Node = Game.level
	var boxes := 0; var homeless := []
	for b in L.find_children("*", "MeshInstance3D", true, false):
		if not b.has_meta("plat173"): continue
		boxes += 1
		var top: float = b.mesh.get_aabb().size.y * 0.5
		var found := false
		for o in b.get_parent().get_children():
			if o != b and o is MeshInstance3D and o.mesh is ArrayMesh and o.visible and o.position.distance_to(b.position) < 0.05 \
				and absf(o.mesh.get_aabb().end.y - top) < 0.01: found = true
		if not found: homeless.append(b.global_position)
	_ok(boxes >= 9 and (homeless.is_empty() == Y.ON), "%d floating tops, away from their box: %s" % [boxes, homeless])
	var block: MeshInstance3D = L.block(400, 400, 2, 2, 1)
	var lip: VisualInstance3D = L.get_child(L.get_child_count() - 1)
	LH.hide(block); LH.hide(block); LH.show(block)
	_ok((lip.layers == 0) == Y.ON and block.layers == 0, "lip layers %d while its block is hidden" % lip.layers)
	LH.show(block)
	_ok(lip.layers == 1 and block.layers == 1, "both back (%d, %d)" % [lip.layers, block.layers])
	block.free(); lip.free()
	_ok((L.find_child("Yard501Booth", true, false) != null) == Y.pc(), "booth finish %s" % ("on" if Y.pc() else "off"))
	print("[yard501-test] %s: %d checks, %d failed" % ["ALL PASS" if fails == 0 else "FAILED", n, fails])
	get_tree().quit(0 if fails == 0 else 1)
