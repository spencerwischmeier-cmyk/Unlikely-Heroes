extends Node
## `--hold517-check` (debug): a hold's silence the old way and the new way, on a player of its own in the running level:
## how long a start keeps the game waiting, and how long until `finished` for holds of several lengths. Then quits.
const H := preload("res://scripts/level/hold517/hold517.gd")
const N := 300

func _old(p: AudioStreamPlayer, rem: float) -> void:
	p.stream = H.make(rem); p.play()

func _start(p: AudioStreamPlayer, rem: float, new_: bool) -> int:
	var t := Time.get_ticks_usec()
	if new_: H.play(p, rem)
	else: _old(p, rem)
	return Time.get_ticks_usec() - t

func _ready() -> void:
	await get_tree().create_timer(20.0).timeout
	var p := AudioStreamPlayer.new(); p.bus = "Voice"; add_child(p)
	var us := [PackedInt32Array(), PackedInt32Array()]
	H.clip()
	for i in N * 2:
		us[i % 2].append(_start(p, 0.6, i % 2 == 1))
		for k in 3: await get_tree().process_frame
	for k in 2:
		var a: PackedInt32Array = us[k]; a.sort()
		var s := 0
		for v in a: s += v
		print("[hold517-check] %s: %d starts, mean %.0f us, median %d, 95%% %d, worst %d" % ["new" if k else "old", N, float(s) / N, a[N / 2], a[N * 95 / 100], a[N - 1]])
	var bad := 0
	for rem in [0.1, 0.6, 1.5, 4.0, 11.0]:
		var ps := []; var got := [-1.0, -1.0]
		for k in 2:
			var q := AudioStreamPlayer.new(); q.bus = "Voice"; add_child(q); ps.append(q)
		var t0 := Time.get_ticks_msec()
		for k in 2: ps[k].finished.connect(func(): got[k] = (Time.get_ticks_msec() - t0) / 1000.0)
		_start(ps[0], rem, false); _start(ps[1], rem, true)
		while (got[0] < 0.0 or got[1] < 0.0) and Time.get_ticks_msec() - t0 < 20000: await get_tree().process_frame
		var ok: bool = got[0] > 0.0 and got[1] > 0.0 and absf(got[0] - got[1]) < 0.1
		if not ok: bad += 1
		print("[hold517-check] %s hold of %.1f s: over after %.2f s old, %.2f s new" % ["PASS" if ok else "FAIL", rem, got[0], got[1]])
		for q in ps: q.queue_free()
	# a hold through snd.gd itself, longer than the clip, then one topped up ten times a second
	for c in [[15.0, 0], [0.6, 20]]:
		Snd.release_hold()
		while Snd.talking() or not Snd.voice_queue.is_empty(): await get_tree().process_frame
		var t1 := Time.get_ticks_msec()
		Snd.hold_voice(c[0], true)
		for i in int(c[1]):
			await get_tree().create_timer(0.1).timeout
			Snd.hold_voice(c[0])
		var want: float = Snd._hold_until - t1 / 1000.0
		while Snd.voice_player.playing and Time.get_ticks_msec() - t1 < 30000: await get_tree().process_frame
		var took := (Time.get_ticks_msec() - t1) / 1000.0
		var ok2 := absf(took - want) < 0.25
		if not ok2: bad += 1
		print("[hold517-check] %s snd.gd held %.2f s, asked for %.2f s" % ["PASS" if ok2 else "FAIL", took, want])
	print("[hold517-check] %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(1 if bad else 0)
