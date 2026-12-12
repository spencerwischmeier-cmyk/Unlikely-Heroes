extends Node
## draw309 check (`--draw309-check[=secs]`, default 45 s, then quits): what the camera's per-piece hides can still reach once
## the static batcher has run. For every static body in the level, cam92's own sorting (rig._c92: _classify + _find) says
## whether it is a prop the camera can hide (and with which meshes) or a wall; a body whose drawing was merged away
## would turn from prop into wall. Prints the counts and every prop as one "[draw309] PROP <path> <n meshes>" line, so
## a run with `--no-draw309` and one without can be diffed (tools: sort + diff).
var secs := 45.0
var t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--draw309-check="): secs = float(a.substr(16))

func _process(dt: float) -> void:
	t += dt
	if t < secs: return
	set_process(false)
	var rig: Node = null
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		if n.get("_c92") != null: rig = n; break
	if rig == null: print("[draw309] CHECK no camera rig with cam92"); get_tree().quit(); return
	var c92 = rig.get("_c92")
	var props := 0; var walls := 0; var no_mesh := 0; var meshes := 0
	var lines: Array = []
	for b in Game.level.find_children("*", "StaticBody3D", true, false):
		var rid: RID = (b as CollisionObject3D).get_rid()
		if not c92._classify(rid, b): walls += 1; continue
		var ms: Array = c92._find(b)
		if ms.is_empty(): no_mesh += 1; lines.append("[draw309] PROPNOMESH %s" % str(b.get_path())); continue
		props += 1; meshes += ms.size()
		lines.append("[draw309] PROP %s %d" % [str(b.get_path()), ms.size()])
	lines.sort()
	for l in lines: print(l)
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n.get_script() and (n.get_script() as Script).resource_path.ends_with("aa280/aa280.gd"):
			print("[draw309] CHECK aa280 thin pieces held: %d" % (n.get("_lines") as Array).size())
	print("[draw309] CHECK cam92: props with meshes %d (%d meshes), prop-sized with no meshes (walls to the camera) %d, walls %d" % [props, meshes, no_mesh, walls])
	get_tree().quit()
