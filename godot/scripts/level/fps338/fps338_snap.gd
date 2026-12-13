extends Node
## fps338 state snapshot (`--fps338-snap=<out.jsonl>`, run with `--fixed-fps <N>` so every frame is exactly 1/N s):
## at game times that are a whole number of frames at 30, 60, 144 and 240 fps and of 120 Hz physics ticks (multiples of
## 1/6 s, `--fps338-at=2,5,10,20` seconds), it writes every Node3D's global position / rotation / scale / visibility and
## every Light3D's energy, at the very start of that frame. The same scene run at two frame rates should give the same
## numbers; whatever differs (fps338_diff.py) is frame-rate dependent, or random draws spent per frame.
## Optional `--fps338-run=<secs>`: hold the stick forward (camera yaw) for that long from t = 1 s, so Vesk, the camera,
## Dodger and the crowd react to a moving player.
var out := ""
var at: Array = [2.0, 5.0, 10.0, 20.0]
var run_s := 0.0
var t := 0.0
var _f: FileAccess
var _ready_t := -1.0
var _done := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fps338-snap="): out = a.substr(14)
		elif a.begins_with("--fps338-at="): at = Array(a.substr(12).split(",")).map(func(x): return float(x))
		elif a.begins_with("--fps338-run="): run_s = float(a.substr(13))
	_f = FileAccess.open(out, FileAccess.WRITE)

func _process(dt: float) -> void:
	if Game.player == null or Game.level == null: return
	t += dt
	if run_s > 0.0:
		if t >= 1.0 and t < 1.0 + run_s: Input.action_press("move_forward")
		elif t >= 1.0 + run_s: Input.action_release("move_forward")
	if _done >= at.size(): return
	var want: float = at[_done]
	if t + 1e-4 < want: return
	_done += 1
	_snap(want)
	if _done >= at.size():
		_f.close()
		print("[fps338-snap] wrote %d snapshots to %s" % [at.size(), out])
		get_tree().quit()

func _snap(tt: float) -> void:
	var n := 0
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var nd: Node = st.pop_back()
		for c in nd.get_children(): st.append(c)
		if not (nd is Node3D) or not nd.is_inside_tree(): continue
		var s := nd as Node3D
		var g := s.global_transform
		var e := -1.0
		if s is Light3D: e = (s as Light3D).light_energy
		var row := {"t": snappedf(tt, 0.001), "p": str(s.get_path()), "x": [g.origin.x, g.origin.y, g.origin.z], "r": [s.global_rotation.x, s.global_rotation.y, s.global_rotation.z], "s": [g.basis.get_scale().x, g.basis.get_scale().y, g.basis.get_scale().z], "v": s.is_visible_in_tree(), "e": e}
		_f.store_line(JSON.stringify(row))
		n += 1
	print("[fps338-snap] t=%.3f %d nodes" % [tt, n])
