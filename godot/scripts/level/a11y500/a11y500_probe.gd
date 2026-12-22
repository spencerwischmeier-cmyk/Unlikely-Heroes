extends Node
## `--a11y500-probe` (headless; `--liberate=all` for the shopkeepers): each citizen voice is said for real at several distances from Vesk:
## near (as before), past 12 m but still clear, and too quiet. Then every whoa and cheer has its words. FAIL exits 1.
const A500 := preload("res://scripts/level/a11y500/a11y500.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const CASES := {        # source: [distance, captioned?]
	"crowd": [[8.0, true], [14.0, true], [19.0, true], [26.0, false]],
	"liberation": [[8.0, true], [14.0, true], [19.0, true], [28.0, false]],
	"life77": [[8.0, true], [14.0, true], [17.0, true], [25.0, false]],
	"vend227": [[8.0, true], [14.0, true], [20.0, false]],
	"crowd_audio whoa": [[8.0, true], [14.0, true], [25.0, false]],
	"crowd_audio cheer": [[8.0, true], [14.0, true], [25.0, false]],
	"crowd_audio gasp": [[8.0, false]],
}
var bad := 0
var said := []

func _ready() -> void: _run.call_deferred()

func _node(path: String) -> Node:
	for n in get_tree().root.find_children("*", "Node", true, false):
		var s: Script = n.get_script()
		if s and s.resource_path.ends_with(path): return n
	return null

func _check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("[a11y500] %s %s" % ["PASS" if ok else "FAIL", what])

func _run() -> void:
	await get_tree().create_timer(12.0).timeout
	V176.off = true; preload("res://scripts/level/bark388/bark388.gd").ON = false      # the speaking rules are not on trial here
	Snd.line_started.connect(func(id, sp, tx): said.append([String(id), String(sp), String(tx)]))
	var crowd := _node("panic/crowd.gd"); var lib := _node("liberation.gd"); var l77 := _node("life77/life77.gd")
	var vend := _node("vend227/vend227.gd"); var ca := _node("crowd_audio.gd")
	for src in CASES:
		for c in CASES[src]: await _case(src, c[0], c[1], {"crowd": crowd, "liberation": lib, "life77": l77, "vend227": vend}.get(src, ca))
	for w in ["frog", "bird", "mole", "goat"]:
		for k in ["whoa", "cheer"]:
			for i in range(1, 6):
				var id := "panic_%s_%s_%d" % [w, k, i]
				if ResourceLoader.exists(Snd.vpath(id)) and A500.words(id, Snd.subtitle(id)) == "": _check(false, id + " has no words")
	print("[a11y500] stats ", A500.stats)
	print("[a11y500] ", "ALL PASS" if bad == 0 else "%d FAIL" % bad)
	get_tree().quit(1 if bad > 0 else 0)

func _case(src: String, d: float, want: bool, n: Node) -> void:
	if n == null: _check(false, src + ": not in the level"); return
	var t := 0.0
	while t < 40.0:
		var pl: Node3D = Game.player
		var at := pl.global_position + Vector3(d, -1.4 if src == "life77" or src == "vend227" else 0.0, 0)
		var p := {pos = at, species = "frog", state = "", active = true}
		for sp in n.BARK if "BARK" in n else {}: p.species = sp; break
		said.clear()
		var v: AudioStreamPlayer3D = null
		match src:
			"crowd": n.bark_player.stop(); n._say(p, "panic_%s_2" % n.BARK[p.species]); v = n.bark_player
			"liberation": n.voice.stop(); n._say(p, "lib_%s_thanks_1" % n.BARK[p.species], -2.0); v = n.voice
			"life77":
				var m := Node3D.new(); add_child(m); m.global_position = at
				if n.voice: n.voice.stop()
				n.voice_gap = 0.0; n._cheer_voice({n = m, sp = "frog"}); m.queue_free(); v = n.voice
			"vend227":
				if n._voice: n._voice.stop()
				n._call({sp = "mole", voice_t = -999.0, call_t = 0.0, yaw_w = 0.0}, at); v = n._voice
			_:
				for x in n.players: x.stop()
				n._react(p, src.get_slice(" ", 1), -1.0); v = n.players[0]
		if v and v.playing:
			var cite := said.filter(func(l): return not l[1] in ["vesk", "dodger", "grudd"])
			var got: bool = not cite.is_empty() and cite[0][2] != ""
			_check(got == want, "%s at %.0f m: %s %s" % [src, d, "captioned" if got else "no caption", cite[0] if got else ""])
			v.stop(); return
		await get_tree().create_timer(0.3).timeout
		t += 0.3
	_check(false, "%s at %.0f m never spoke" % [src, d])
