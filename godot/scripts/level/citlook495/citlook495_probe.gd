extends Node
## citlook495 probe: how many look-alikes stand in one view. `--citlook495-probe=<tsv>` [`--citlook495-spots=a,b,..`]:
## Vesk is put at each debug spot (default: the areas where the crowd lives), the level gets SETTLE s, and from eye height the view is turned
## to 8 directions. In each view (75 deg, 45 m, nothing solid in between) every citizen is counted by kind, outfit and
## what they wear. Printed per spot: people per view, the share with a twin in the same view, the biggest set of twins,
## and how many different looks there are per 10 people. Runs without the story: `--no-title --no-bots --no-cutscenes --liberate=all`
const SETTLE := 2.0
const RANGE := 45.0
var out := ""
var spots: PackedStringArray = []
var i := -1
var t := 0.0
var wait := 6.0
var rows: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--citlook495-probe="): out = a.get_slice("=", 1)
		if a.begins_with("--citlook495-spots="): spots = a.get_slice("=", 1).split(",")

func _look(n: Node3D) -> String:
	var h: Node = n.get_parent()
	if h and h.has_meta("citlook495"):
		var m: Array = h.get_meta("citlook495")
		return "%s:%d:%d" % m
	return "%s:0:0" % String(n.scene_file_path).get_file().get_basename()

func _physics_process(dt: float) -> void:
	t += dt
	if t < wait: return
	var crowd: Node = get_tree().root.find_child("Crowd", true, false)
	if i < 0:
		if crowd == null or not crowd.ready_: return
		if spots.is_empty(): spots = PackedStringArray(["plaza", "terrace", "bazaar", "gardens", "pier_a", "berth", "conservatory", "promenade", "causeway"].filter(func(s): return Game.level.islands.has(s)))
		var all: Array = crowd.people.map(func(p): return [p.species, p.node.get_meta("citlook495", []), snappedf(p.node.scale.x, 0.001)])
		print("[citlook495] %d crowd people, looks hash %d" % [all.size(), hash(all)])     # the same on every launch
	else: _measure()
	i += 1; t = 0.0; wait = SETTLE
	print("[citlook495] at ", spots[i] if i < spots.size() else "end", " ", Time.get_ticks_msec() / 1000.0)
	if i >= spots.size(): _report(); return
	var at := Vector3.ZERO
	if Game.level.debug_spots.has(spots[i]): at = Game.level.debug_spots[spots[i]][0]
	else:
		var r: Rect2 = Game.level.islands[spots[i]]
		at = Vector3(r.get_center().x, float(Game.level.heights.get(spots[i], 0.0)) + 1.0, r.get_center().y)
	Game.player.global_position = at; Game.player.velocity = Vector3.ZERO

func _measure() -> void:
	var eye: Vector3 = Game.player.global_position + Vector3(0, 1.8, 0)
	var sp: PhysicsDirectSpaceState3D = Game.player.get_world_3d().direct_space_state
	var seen: Array = []
	for n in get_tree().root.find_children("cit_*", "Node3D", true, false):
		var b := n as Node3D
		if not b.scene_file_path.get_file().begins_with("cit_") or not b.is_visible_in_tree(): continue
		var p := b.global_position + Vector3(0, 1.1, 0)
		if p.distance_to(eye) > RANGE or p.distance_to(eye) < 1.0: continue
		var q := PhysicsRayQueryParameters3D.create(eye, p, 1)
		if not sp.intersect_ray(q).is_empty(): continue
		seen.append([p - eye, _look(b)])
	for k in 8:
		var d := Vector3(sin(TAU * k / 8.0), 0, cos(TAU * k / 8.0))
		var c := {}; var n := 0
		for s in seen:
			var v: Vector3 = s[0]; v.y = 0
			if v.angle_to(d) > deg_to_rad(37.5): continue
			c[s[1]] = int(c.get(s[1], 0)) + 1; n += 1
		if n < 2: continue
		var tw := 0; var big := 0
		for kx in c: big = maxi(big, c[kx]); if c[kx] > 1: tw += c[kx]
		rows.append([spots[i], k, n, tw, big, c.size()])

func _report() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_line("spot\tdir\tpeople\ttwins\tbiggest\tlooks")
	var by := {}
	for r in rows:
		f.store_line("\t".join(r.map(func(x): return str(x))))
		for key in [r[0], "ALL"]:
			if not by.has(key): by[key] = [0, 0, 0, 0, 0]
			by[key][0] += 1; by[key][1] += r[2]; by[key][2] += r[3]; by[key][3] = maxi(by[key][3], r[4]); by[key][4] += r[5]
	f.close()
	print("[citlook495] spot, views, people/view, with a twin in view, biggest set, different looks/view")
	for key in by:
		var b: Array = by[key]
		print("[citlook495] %s\t%d\t%.1f\t%.0f%%\t%d\t%.1f" % [key, b[0], b[1] / float(b[0]), 100.0 * b[2] / b[1], b[3], b[4] / float(b[0])])
	get_tree().quit()
