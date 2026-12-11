extends Node
## trav153 (`--no-trav153` = off): swing shot and grind rail reliability.
##
## GRIND RAILS. level_skyharbor.gd `rail()` draws each rail as a CSG tube extruded along its Path3D. The CSG used
## `path_local = false`, which places the tube by the Path3D's WORLD transform on top of the CSG's own world
## transform (it is the Path3D's child). The three rails built before the Spread pass moved their areas (Pier A's
## and Pier C's grind rails 30 m east, the Gardens Express 30 m west) were therefore drawn a second area-shift
## away from the rail that actually carried Vesk: the real rail was an invisible, working line, and its tube hung
## in the clouds somewhere else, a rail that looks rideable and is not. Fix: `path_local = true` on every rail
## tube (the Path3D's own space, which is where the curve is), once the spread has settled.
##
## (swing shot: see trav153_hook.gd)

func _ready() -> void:
	_fix_rails.call_deferred()

func _fix_rails() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var L = Game.level
	if L == null: return
	var n := 0
	for r in L.rails:
		var path: Node = r.path
		if not is_instance_valid(path) or (path as Node3D).global_transform.is_equal_approx(Transform3D.IDENTITY): continue   # (a Path3D still at the origin was always right)
		for c in path.get_children():
			var cs := c as CSGPolygon3D
			if cs and cs.mode == CSGPolygon3D.MODE_PATH and not cs.path_local:
				cs.path_local = true; n += 1
	if OS.get_cmdline_user_args().has("--trav153-log"): print("[trav153] rail tubes re-seated: ", n)
