extends Node
## `--tri502-ab` (test-only, needs a real graphics card): one launch that says what tri502, shade503 and orm516 are worth on this PC.
##   godot --path . -- --no-title --no-bots --no-cutscenes --save=tri_ab --tri502-ab
## It holds the game still, stands a camera at each spot, and times the graphics card with every rewrite undone, with each one alone, and with
## all of them, twice over. Prints a table and saves it with a picture of each spot (off and on) to user://tri502_ab/, then quits. About 5 minutes.
const SPOTS := [
	["junkyard", Vector3(0, 2.2, 112), Vector3(0, 1.8, 90)], ["viaduct", Vector3(1.5, 2.0, 91), Vector3(0, 2.0, 60)],
	["plaza", Vector3(0, 2.2, 52), Vector3(0, 1.8, 28)], ["plaza_west", Vector3(14, 2.2, 22), Vector3(-17, 2.0, 32)],
	["docks", Vector3(60, 2.2, 42), Vector3(76, 1.8, 24)], ["docks_d", Vector3(88, 2.2, 13), Vector3(108, 1.8, 40)],
	["terrace", Vector3(-70, 3.0, 52), Vector3(-90, 1.5, 32)], ["gardens", Vector3(-48, 11.5, 2), Vector3(-72, 9.0, -28)],
]
const STATES := [["off", []], ["tri502", [502]], ["shade503", [503]], ["orm516", [516]], ["all", [502, 503, 516]]]
var settle := 60           # frames after a move; the first spot of a state waits longer, since the changed shaders are built again there
var frames := 60
const OUT := "user://tri502_ab"
var tri: Node
var wait := 45.0           # the level has finished building by then
var spots: Array = SPOTS
var _t := 0.0

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	_t += dt
	if _t < wait: return
	set_process(false); _run()

func _set_state(on: Array) -> void:
	for e in tri.edits:
		var code: String = e[3] if on.has(e[0]) else e[2]
		if e[1] is Shader: (e[1] as Shader).code = code
		else: RenderingServer.shader_set_code(e[1], code)

func _run() -> void:
	var tree := get_tree(); tree.paused = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	for c in tree.root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	DirAccess.make_dir_recursive_absolute(OUT)
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	var cam := Camera3D.new(); cam.fov = 68.0; cam.far = 2000.0; get_parent().add_child(cam); cam.make_current()
	var ms := {}         # "spot/state" -> the middle frame of each round
	for turn in 2:
		for st in STATES:
			_set_state(st[1])
			for i in spots.size():
				cam.look_at_from_position(spots[i][1], spots[i][2])
				for f in settle * (4 if i == 0 else 1): await tree.process_frame
				var got: Array[float] = []
				for f in frames:
					await tree.process_frame; got.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
				got.sort()
				var k := "%s/%s" % [spots[i][0], st[0]]
				if not ms.has(k): ms[k] = []
				ms[k].append(got[got.size() / 2])
				if turn == 0 and (st[0] == "off" or st[0] == "all"):
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [OUT, spots[i][0], st[0]])
	var text := "graphics card ms a frame (middle of %d frames, two rounds) | %s | %s | window %s | %d rewrites\n" % [frames, RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), get_viewport().get_visible_rect().size, tri.edits.size()]
	for s in spots:
		text += "%-12s" % s[0]
		for st in STATES:
			var v: Array = ms["%s/%s" % [s[0], st[0]]]; text += " %s %.2f/%.2f " % [st[0], v[0], v[1]]
		text += "\n"
	print("[tri502-ab] ", text)
	var f := FileAccess.open(OUT + "/times.txt", FileAccess.WRITE); f.store_string(text); f.close()
	print("[tri502-ab] saved to ", ProjectSettings.globalize_path(OUT))
	tree.quit()
