extends SceneTree
## save397 check (no level, a few seconds): `godot --headless --path . -s res://scripts/level/save397/save397_check.gd`
## Rebuilds the "freed sliders as Dictionary keys" pattern from uisnd374_live (before save397) and walks it the way
## zzz_batcher does. Prints whether a plain `for k in dict` runs away on this engine (it does on 4.7.2), and checks
## that save397's walk (keys_of + get) ends with every key seen. Exit 0 = pass.
const S := preload("res://scripts/level/save397/save397.gd")

func _init() -> void:
	var d := {}
	var plain_runs_away := false
	var fails := 0
	for round in 20:
		var made: Array = []
		for i in 6:
			var s := HSlider.new(); made.append(s)
			if not d.has(s): d[s] = true
		for s in made: s.free()
		var n := 0
		for k in d:
			n += 1
			if n > d.size() * 4: plain_runs_away = true; break
		var m := 0
		for k in S.keys_of(d):
			var _v = d.get(k); m += 1
			if m > d.size() * 4: break
		if m != d.size(): fails += 1; print("[save397] FAIL round %d: walked %d of %d" % [round, m, d.size()])
	print("[save397] plain for-in over freed-object keys runs away on this engine: %s" % plain_runs_away)
	print("[save397] %s: keys_of walk ends with every key (%d keys)" % ["PASS" if fails == 0 else "FAIL", d.size()])
	quit(0 if fails == 0 else 1)
