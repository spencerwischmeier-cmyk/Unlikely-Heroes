extends Node
## `--bed520-check` (debug): the director's sound beds switched off and on in the running level: how long sound495 keeps
## the game waiting when one comes back, that its voice sounds, stops with its bed, and goes on from its place (bed520 on).
## Run it with and without --no-bed520. Then quits. The hooks are in sound495.gd.
const S495 := preload("res://scripts/level/sound495/sound495.gd")

func _ready() -> void:
	await get_tree().create_timer(25.0).timeout
	var d: Node = Game.main.get_node_or_null("AudioDirector")
	var s: Node = S495.inst
	if d == null or s == null: print("[bed520-check] FAIL no director or sound495"); get_tree().quit(1); return
	d.set_process(false)
	var us := []; var bad := 0; var n := 0
	var ws: Array = s.wander.filter(func(w): return is_instance_valid(w.p) and d.beds.values().has(w.p))
	for w in ws:     # first starts are not counted
		w.p.stream_paused = false
		if not w.p.playing: w.p.play()
	await get_tree().create_timer(1.0).timeout
	for r in 6:
		for w in ws:
			var a: AudioStreamPlayer = w.v[w.i]
			if not a.playing: bad += 1; print("[bed520-check] FAIL a bed plays and its voice does not")
			w.p.stop()
			for i in 3: await get_tree().process_frame
			for v in w.v: if v.playing: bad += 1; print("[bed520-check] FAIL a voice runs on under a stopped bed")
			a = w.v[w.i]
			var at := a.get_playback_position()
			w.p.play()
			s.set_process(false)
			var t := Time.get_ticks_usec(); s._wander(0.0); us.append(Time.get_ticks_usec() - t)
			s.set_process(true)
			for i in 6: await get_tree().process_frame
			n += 1
			if not a.playing: bad += 1; print("[bed520-check] FAIL the voice did not come back")
			var off := fposmod(a.get_playback_position() - at, float(w.len))
			if S495.B520 and off > 1.0: bad += 1; print("[bed520-check] FAIL went on %.2f s from its place" % off)
	us.sort()
	var sum := 0
	for v in us: sum += v
	print("[bed520-check] on=%s: %d beds, %d returns, mean %.2f ms, median %.2f, worst %.2f; %d went on from their place" % [S495.B520, ws.size(), n, sum / 1000.0 / maxi(1, us.size()), us[us.size() / 2] / 1000.0, us.back() / 1000.0, S495.stat520])
	if n == 0: bad += 1
	print("[bed520-check] %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(1 if bad else 0)
