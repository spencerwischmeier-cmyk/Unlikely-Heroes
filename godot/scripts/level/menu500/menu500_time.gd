extends Node
## menu500 timer (dev only): `--menu500-time`, with --no-title --no-cutscenes --no-bots or --auto-continue. 36 s after the start it presses its
## way through the pause menu, every settings tab, the moves and progress pages, Gizmart's shop and the bench, and saves; each twice.
## Prints the call itself and the longest of the next six frames over a normal frame there.
var M: Node
var S: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _find(path: String) -> Node:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with(path): return n
	return null

func _frames(n: int) -> Array:
	var out := []
	for i in n:
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		out.append((Time.get_ticks_usec() - t) / 1000.0)
	return out

func _med(a: Array) -> float: var b := a.duplicate(); b.sort(); return b[b.size() / 2]

func _do(what: String, f: Callable) -> void:
	await get_tree().process_frame
	var t := Time.get_ticks_usec()
	f.call()
	var call := (Time.get_ticks_usec() - t) / 1000.0
	var fr: Array = await _frames(7)      # (the first holds the rest of the frame the call was made in)
	fr[0] += call
	var base := _med(await _frames(31))
	var w: float = fr.max()
	print("[menu500] %-26s call %6.1f ms   worst frame %6.1f (number %d)   normal %5.1f   extra %6.1f" % [what, call, w, fr.find(w), base, w - base])

func _run() -> void:
	await get_tree().create_timer(16.0 if OS.get_cmdline_user_args().has("--menu500-parts") else 36.0, false).timeout
	M = _find("systems/menus.gd"); S = _find("systems/gizmart.gd")
	if OS.get_cmdline_user_args().has("--menu500-parts"): await _parts(); get_tree().quit(); return
	for r in ["first ", "again "]:
		await _do(r + "save", func(): Game.save())
		await _do(r + "pause", func(): M.open_pause())
		await _do(r + "settings", func(): M._open_settings())
		for tab in M.get("tab_btns").keys() if M.get("tab_btns") is Dictionary else []: await _do(r + "tab " + str(tab), func(): M._show_tab(tab))
		await _do(r + "settings closed", func(): M._close_settings())
		await _do(r + "moves", func(): M._open_moves())
		await _do(r + "moves closed", func(): M._close_moves())
		await _do(r + "progress", func(): M._open_progress())
		await _do(r + "progress closed", func(): M._close_progress())
		await _do(r + "resume", func(): M.close_pause())
		await _do(r + "shop", func(): S._open(0))
		await _do(r + "bench", func(): S._open_bench())
		await _do(r + "shop closed", func(): S._close())
	get_tree().quit()

func _t(what: String, f: Callable) -> void:
	var t := Time.get_ticks_usec(); f.call()
	print("[menu500] part %-22s %6.1f ms" % [what, (Time.get_ticks_usec() - t) / 1000.0])

## `--menu500-parts`: what the shop's first opening is made of, and whether motion smoothing is as it was after a pause
## (run with a frame rate that is no divisor of 120, such as --fixed-fps 100)
func _parts() -> void:
	var before: Array = await _smooth()
	M.open_pause(); await _frames(6)
	var under: Array = await _smooth()
	M.close_pause(); await _frames(12)
	var after: Array = await _smooth()
	print("[menu500] smoothed things per frame: before %s, under the menu %s, after %s" % [before, under, after])
	_t("shop fill", func(): S.open_i = 0; S._fill(S.kiosks[0].spot.get("stock", [])))
	_t("sound ui_select", func(): Snd.play("ui_select", -4))
	_t("sound chime", func(): Snd.play("gizmart_chime", -6, 0.0, 0.0))
	_t("hello line", func(): Snd.bark("gizmart", "hello"))
	S.open_i = -1
	await _frames(5)
	_t("whole shop", func(): S._open(0))
	await _frames(5)

## how many things are drawn away from their last tick place, the camera's own offset, over ten frames
func _smooth() -> Array:
	var most := 0; var cam := 0.0
	var list := Game.main.find_children("*", "Node3D", true, false)
	for k in 10:
		await get_tree().process_frame
		var n := 0
		for x: Node3D in list:
			if is_instance_valid(x) and x.is_inside_tree() and not x.get_global_transform_interpolated().is_equal_approx(x.global_transform): n += 1
		most = maxi(most, n)
		var c := get_viewport().get_camera_3d()
		cam = maxf(cam, c.get_global_transform_interpolated().origin.distance_to(c.global_position))
	return [most, snappedf(cam, 0.0001), get_tree().physics_interpolation]
