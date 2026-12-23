extends Node
## `--music518-check` (debug): the area and fight themes swapped in the running level: how long a theme's return keeps
## the game waiting, whether it picks up at the place it was left, and whether it sounds. Run it with and without
## --no-music518. Then quits.
const TR := ["area_plaza", "combat_a", "area_docks", "combat_b"]

func _ready() -> void:
	preload("res://scripts/level/o1052/o1052.gd").ON = false      # every theme is set up the moment it is asked for
	await get_tree().create_timer(16.0).timeout
	var dir: Node = Game.main.get_node_or_null("AudioDirector")
	if dir: dir.set_process(false)
	var first := []     # the themes' first plays (music519: run it with the title up)
	var us := []; var bad := 0; var n := 0; var worst_off := 0.0
	var left := {}
	for round_ in 7:
		for t in TR:
			var prev: String = Snd.track
			var had: bool = Snd.tracks.has(t)
			if had and round_ == 0: left[t] = [float(Snd.tracks[t].pos)]
			var t0 := Time.get_ticks_usec()
			Snd.set_track(t, 0.15)
			(us if round_ > 0 else first).append(Time.get_ticks_usec() - t0)
			var p: AudioStreamPlayer = Snd.tracks[t].p
			await get_tree().create_timer(0.25).timeout
			var at := p.get_playback_position()
			if left.has(t):
				n += 1
				var off: float = at - float(left[t][0])
				if off < 0.0: off += float(p.stream.get_length()) if p.stream.get_length() > 0.0 else 0.0
				worst_off = maxf(worst_off, off)
				if off > 0.6 or not p.playing or p.stream_paused: bad += 1; print("[music518-check] FAIL %s: left at %.2f, 0.25 s after its return at %.2f, playing %s" % [t, left[t][0], at, p.playing])
			await get_tree().create_timer(0.5).timeout
			var a2 := p.get_playback_position()
			if a2 <= at: bad += 1; print("[music518-check] FAIL %s stands still at %.2f" % [t, a2])
			for k in Snd.tracks:
				if k != t and Snd.tracks[k].p.playing and not Snd.tracks[k].p.stream_paused: bad += 1; print("[music518-check] FAIL %s still runs under %s" % [k, t])
			if prev != "" and Snd.tracks.has(prev): left[prev] = [float(Snd.tracks[prev].pos)]
	print("[music518-check] first plays: %s ms" % [first.map(func(v): return snappedf(v / 1000.0, 0.1))])
	us.sort()
	var s := 0
	for v in us: s += v
	print("[music518-check] on=%s: %d returns, mean %.1f ms, median %.1f, worst %.1f; %d places checked, furthest %.2f s on" % [Snd.M518.ON, us.size(), s / 1000.0 / us.size(), us[us.size() / 2] / 1000.0, us.back() / 1000.0, n, worst_off])
	print("[music518-check] %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(1 if bad else 0)
