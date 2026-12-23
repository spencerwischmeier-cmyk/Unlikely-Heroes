extends Node
## o958: is the card the same picture with its still parts kept? `--o958-same=<prefix>`, drawn (xvfb), on a copy of a finished save, with
## `--auto-continue --no-cutscenes --no-capture --save=X`. Both cards are moved to a see-through viewport of their own and drawn in one state
## after another, in a row as in play, with the change and without; every picture is compared pixel by pixel.
const R := preload("res://scripts/level/roam496/roam496.gd")
const O := preload("res://scripts/level/o958/o958.gd")
var out := ""
var fails := 0
var vp: SubViewport

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o958-same="): out = a.get_slice("=", 1)
	get_tree().root.disable_3d = true       # the city is not needed, and slow to draw without a graphics card
	_run.call_deferred()

func _snap(c: Control) -> Image:
	c.queue_redraw()      # one frame only: the kept parts must show in the same frame as the rest
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()

func _run() -> void:
	while R.inst == null or R.inst.pads.is_empty(): await get_tree().physics_frame
	var J: Node = R.inst.J
	for e in [J, R.inst] + ["jobs251", "jobs495", "jobs496", "jobs497"].map(func(n): return (load("res://scripts/level/%s/%s.gd" % [n, n]) as Script).get("inst")):
		if e is Node: e.set_physics_process(false); e.set_process(false)
	vp = SubViewport.new(); vp.size = Vector2i(1600, 900); vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	J.card.reparent(vp, false); R.inst.over.reparent(vp, false)
	var go := func(id: String, tt: float, more := {}): var d := { id = id, phase = "go", t = tt, count = 0.0, next = 0, lit = 0, drone_t = 14.0, splits = [] }; d.merge(more, true); return d
	var none := {}
	var res := { title = "PRESS STAMPS: DONE!", sub = "0:12.40", col = J.GREEN, t = 2.0 }
	var steps := [
		["job count", J, go.call("sprint", 0.0, { phase = "count", count = 2.4 }), none, 1600], ["job go", J, go.call("sprint", 0.3), none, 1600], ["job runs", J, go.call("sprint", 3.21, { next = 2 }), none, 1600],
		["job over, result", J, none, res, 1600], ["nothing", J, none, none, 1600],
		["another job", J, go.call("stamps", 5.5, { lit = 3 }), none, 1600], ["narrower screen", J, go.call("stamps", 5.6, { lit = 3 }), none, 1280], ["courier straight after", J, go.call("courier", 7.0), none, 1280], ["off with no card", J, none, none, 1280],
		["run count", R.inst, go.call("plaza", 2.4, { phase = "count" }), none, 1600], ["run go", R.inst, go.call("plaza", 0.4), none, 1600], ["run on", R.inst, go.call("plaza", 8.13, { next = 3 }), none, 1600],
		["run result", R.inst, none, res, 1600], ["another run", R.inst, go.call("yard", 9.9, { next = 4 }), none, 1600], ["run narrower", R.inst, go.call("yard", 10.0, { next = 4 }), none, 1280], ["run off", R.inst, none, none, 1280]]
	var shots := {}
	for large in [false, true]:
		Game.hud.sub_large = large
		for on in [true, false]:
			O.ON = on
			for c in [J.card, R.inst.over]: O.gone(c); c.visible = true
			for s in steps:
				vp.size = Vector2i(s[4], 900)
				J.card.visible = s[1] == J; R.inst.over.visible = s[1] != J
				s[1].run = s[2].duplicate(); s[1].set("result" if s[1] == J else "card", s[3].duplicate())
				if s[1] != J: R.inst.gates = [{}, {}, {}, {}, {}, {}, {}]
				await get_tree().process_frame
				var im: Image = await _snap(J.card if s[1] == J else R.inst.over)
				var k: String = "%s%s" % [s[0], ", LARGE" if large else ""]
				if on: shots[k] = im; continue
				var a := (shots[k] as Image).get_data(); var b := im.get_data(); var n := 0; var used := im.get_used_rect()
				if a != b:
					for i in range(0, mini(a.size(), b.size()), 4): if a.slice(i, i + 4) != b.slice(i, i + 4): n += 1
				var ok: bool = n == 0 and a.size() == b.size() and (used.size.x > 100) == not (s[2].is_empty() and s[3].is_empty())
				if not ok: fails += 1
				print("[o958-same] %s %-34s %d pixels differ, drawn area %s" % ["PASS" if ok else "FAIL", k, n, used])
				if s[0] in ["job runs", "run on", "courier straight after"]:
					(shots[k] as Image).save_png("%s_%s_kept.png" % [out, k.replace(" ", "_").replace(",", "")])
	_control(shots)
	print("[o958-same] %s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails else 0)

## the comparison sees a difference at all: two states of the same card
func _control(shots: Dictionary) -> void:
	var same: bool = (shots["job go"] as Image).get_data() == (shots["job runs"] as Image).get_data() or (shots["run on"] as Image).get_data() == (shots["run on, LARGE"] as Image).get_data()
	if same: fails += 1
	print("[o958-same] %s two different states, and NORMAL and LARGE, give different pictures" % ("FAIL" if same else "PASS"))
