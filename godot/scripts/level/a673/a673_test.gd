extends Node
## a673 dev test: `--a673-test` with --no-capture --save=<a save with a freed area under its checkpoint> (NOT --no-title).
## Waits for the title, presses Continue and logs every theme heard for 20 s. FAIL when an area's panic theme is heard
## in a freed area. Quits (exit 1 on a FAIL).
const F := preload("res://scripts/level/flake265/flake265.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	var m: Node = Game.main.get_node_or_null("Menus")
	var t0 := Time.get_ticks_msec()
	while m.state != "title" or Time.get_ticks_msec() - t0 < 12000: await get_tree().process_frame
	m._start(true)
	t0 = Time.get_ticks_msec()
	var was := ""
	var peak := {}
	while Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
		if Snd.track != was:
			print("[a673] %.2f s after Continue: '%s' -> '%s' (area %s, calm %s)" % [(Time.get_ticks_msec() - t0) / 1000.0, was, Snd.track, Snd.director.area, Snd.director.calm or Snd.director.calm_areas.has(Snd.director.area)])
			was = Snd.track
		for k in Snd.tracks: peak[k] = maxf(float(peak.get(k, 0.0)), float(Snd.tracks[k].fade))
	var bad := 0
	for k in peak:
		if not String(k).begins_with("area_") or float(peak[k]) < 0.02: continue
		var a: String = String(k).trim_prefix("area_").trim_suffix("_calm")
		var free: bool = Snd.director.calm or Snd.director.calm_areas.has(a)
		var ok: bool = String(k).ends_with("_calm") == free
		if not ok: bad += 1
		print("[a673] %s %s reached %.0f %% (%s area)" % ["PASS" if ok else "FAIL", k, 100.0 * float(peak[k]), "freed" if free else "held"])
	print("[a673] ", "ALL PASS" if bad == 0 else "%d FAIL" % bad)
	get_tree().quit(0 if bad == 0 else 1)
