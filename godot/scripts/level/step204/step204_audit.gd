extends Node
## step204 audit (`--step204-audit`, with --no-title --no-bots --no-cutscenes --no-capture): every 3 m over every island,
## finds the walkable top under that spot, works out what it LOOKS like (the floor's material: ground-pass style, texture
## set, kit prop) and asks the audio director which footstep set Vesk would get standing there. Prints a table of
## look -> step set counts, every look whose steps disagree with it (with example spots), then quits.
## `--step204-at=x,y,z` prints the same for one spot.

const S := preload("res://scripts/level/step204/step204.gd")
var results := {}      # look -> { set: n }
var bad := {}          # "look -> set" -> [spots]

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var L = Game.level
	S.styles()
	var at := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--step204-at="): at = a.substr(13)
	if at != "":
		var p := at.split(",")
		_probe(Vector3(float(p[0]), float(p[1]) + 3.0, float(p[2])), "", true)
		get_tree().quit(); return
	var n := 0
	for isl in L.islands:
		var r: Rect2 = L.islands[isl]
		var h: float = float(L.heights.get(isl, 0.0))
		var x := r.position.x + 1.0
		while x < r.end.x:
			var z := r.position.y + 1.0
			while z < r.end.y:
				_probe(Vector3(x, h + 12.0, z), isl, false); n += 1
				z += 3.0
			x += 3.0
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	print("[step204] %d spots probed" % n)
	var keys := results.keys(); keys.sort()
	for k in keys: print("[step204] look %-26s -> %s" % [k, results[k]])
	var bk := bad.keys(); bk.sort()
	for k in bk: print("[step204] MISMATCH %-34s x%d e.g. %s" % [k, bad[k].size(), bad[k].slice(0, 4)])
	print("[step204] mismatch kinds %d, spots %d" % [bad.size(), bad.values().reduce(func(a, v): return a + v.size(), 0)])
	get_tree().quit()

func _probe(from: Vector3, isl: String, verbose: bool) -> void:
	var space := get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 24, 0), 1, [Game.player.get_rid()])
	var hit := space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.7: return
	var look := S.look_of(hit.collider)
	var pl: CharacterBody3D = Game.player
	pl.global_position = hit.position + Vector3(0, 0.05, 0)
	var d = Snd.director
	if d == null: return
	if isl != "": d.cur_island = isl
	var set: String = d.surface()
	if not results.has(look): results[look] = {}
	results[look][set] = int(results[look].get(set, 0)) + 1
	var want: String = S.EXPECT.get(look, "")
	if want != "" and want != set:
		var k := "%s -> %s (want %s)" % [look, set, want]
		if not bad.has(k): bad[k] = []
		bad[k].append("%s@%s" % [isl, (hit.position as Vector3).snapped(Vector3(0.1, 0.1, 0.1))])
	if verbose: print("[step204] at %s collider %s look %s step set %s" % [hit.position, _path(hit.collider), look, set])

func _path(n: Node) -> String:
	var s := []
	for i in 4:
		if n == null: break
		s.append(String(n.name)); n = n.get_parent()
	return "/".join(s)

