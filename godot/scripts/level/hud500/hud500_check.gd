extends Node
## `--hud500-check=<dir>` (xvfb, no 3D): every 0.7 s the game is paused for a moment, the HUD is photographed, every panel is
## redrawn on the spot, and it is photographed again. A panel that was showing something old gives a difference. Prints
## one line per panel at the end (pixels that differ by more than 24 of 255) and keeps the worst pair.
const PANELS := ["vitals", "objective", "wallet", "collect", "weapon", "waves", "saved", "prompt", "subs"]
var dir := ""
var t := 0.0
var shots := 0
var res := {}
var busy := false
var secs := 70.0
var poke: bool = OS.get_cmdline_user_args().has("--hud500-poke")      # change something the HUD shows before every stop
var step := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hud500-check="): dir = a.get_slice("=", 1)
		if a.begins_with("--hud500-secs="): secs = float(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(dir)
	for p in PANELS: res[p] = {shown = 0, stale = 0, worst = 0}

func _process(dt: float) -> void:
	get_viewport().disable_3d = true
	if busy or Game.hud == null or not Game.hud.visible: return
	t += dt
	if t < 0.7 or get_tree().paused: return
	t = 0.0; busy = true
	if poke: _poke()
	for i in 2: await get_tree().process_frame       # (what just changed is on screen by the next frame)
	await _shot()
	busy = false
	if Time.get_ticks_msec() > secs * 1000.0:
		print("[hud500-check] %d stops" % shots)
		for p in PANELS: print("[hud500-check] %-10s on screen %d times, out of date %d times, worst %d pixels" % [p, res[p].shown, res[p].stale, res[p].worst])
		get_tree().quit()

func _shot() -> void:
	var h = Game.hud
	await RenderingServer.frame_post_draw
	get_tree().paused = true
	h.set_process(false)
	var a := get_viewport().get_texture().get_image()
	for p in PANELS: h.get(p).queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var b := get_viewport().get_texture().get_image()
	h.set_process(true)
	get_tree().paused = false
	shots += 1
	if shots == 25: b.save_png(dir + "/view.png")
	a.convert(Image.FORMAT_RGB8); b.convert(Image.FORMAT_RGB8)
	var W := a.get_width(); var H := a.get_height()
	var bg := b.get_pixel(W / 2, H / 4)          # (nothing of the HUD there)
	var da := a.get_data(); var db := b.get_data()
	for p in PANELS:
		var c: Control = h.get(p)
		var r: Rect2 = (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).grow(6)
		var k := get_viewport().get_final_transform()
		r = k * r
		var x0 := clampi(int(r.position.x), 0, W); var x1 := clampi(int(r.end.x), 0, W)
		var y0 := clampi(int(r.position.y), 0, H); var y1 := clampi(int(r.end.y), 0, H)
		var diff := 0; var lit := 0
		for y in range(y0, y1):
			for x in range(x0, x1, 2):
				var i := (y * W + x) * 3
				if absi(db[i] - bg.r8) + absi(db[i + 1] - bg.g8) + absi(db[i + 2] - bg.b8) > 40: lit += 1
				if absi(da[i] - db[i]) > 24 or absi(da[i + 1] - db[i + 1]) > 24 or absi(da[i + 2] - db[i + 2]) > 24: diff += 1
		if lit > 60: res[p].shown += 1
		if diff > 12: res[p].stale += 1
		if diff > int(res[p].worst):
			res[p].worst = diff
			if diff > 12: a.save_png("%s/%s_a.png" % [dir, p]); b.save_png("%s/%s_b.png" % [dir, p])

func _poke() -> void:
	var c = Game.hud.combat
	if c == null: return
	step += 1
	match step % 8:
		0: c.hurt_player(1, null, true)
		1: Game.add_nuts(37)
		2: c.heal(1)
		3: c.cycle(1)
		4: Game.collect("washer", "hud500_%d" % step)
		5: c.refill_all()
		6: c._add_xp(c.current, 1)
		7: Game.hud._set_objective("Check %d" % step)
