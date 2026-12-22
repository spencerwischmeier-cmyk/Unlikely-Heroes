extends Node
## --stuck495-quiet (dev)
var n := 0
func _process(_d):
	n += 1
	if n % 60 != 0 or n > 3000: return
	var bt = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if bt != null and "done" in bt and not bt.done: return
	var keep := ["snag320", "wedge3", "stuck495", "stuck497", "player", "camera", "ledge", "climbcam", "traversal", "late197", "rails31", "game.gd", "combat", "flake265", "zzz_batch"]
	var cnt := {}
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var x: Node = st.pop_back()
		for c in x.get_children(): st.append(c)
		var s = x.get_script()
		var path: String = s.resource_path if s else x.get_class()
		if not (x.is_processing() or x.is_physics_processing()): continue
		var k := false
		for w in keep: if w in path: k = true
		cnt[path] = cnt.get(path, 0) + 1
		if k or x == Game.player or Game.player.is_ancestor_of(x): continue
		x.set_process(false); x.set_physics_process(false)
	if not cnt.is_empty(): print("[quiet] ", n, " ", cnt.size(), " ", cnt)
