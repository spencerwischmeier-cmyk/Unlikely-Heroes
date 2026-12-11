extends Node
## docks105: the Cargo Docks fight area (Pier A, final coordinates). See areas/zzzzzzzzzzz_docks105.gd.
##  - thins the small solid clutter on the deck (cable spools, barrels, the hazard barrier): the fight view was crowded with it
##    (removed, nothing added; the crates you can step on and the breakables stay)
##  - the crane "OLD MAGGIE" (docks_look.gd) is lifted 9 m so its dark machinery house no longer fills the fight camera
##  - the crowd keeps clear of fights (fight_clear.gd, hooked in panic/crowd.gd) and warm crates are muted (crate_tone.gd)
## `--docks105-dump` prints what stands in the area (debug).
const AREA := Rect2(55, 14, 28, 32)
const DROP := ["barrels", "cable_spool", "hazard_barrier"]

static func install(L) -> void:
	var n := Node.new(); n.set_script(load("res://scripts/level/docks105/docks_fight.gd")); n.name = "Docks105"
	L.add_child(n)

var dump := OS.get_cmdline_user_args().has("--docks105-dump")
func _ready() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_thin()
	if dump:
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
		var seen := {}
		_walk(get_parent(), seen)
		for k in seen: print("[d105-dump] ", k, " x", seen[k].n, " first ", seen[k].p)

func _thin() -> void:
	var gone := 0
	for top in get_parent().get_children():
		if not String(top.name).begins_with("Spread_docks"): continue
		for ch in top.get_children():
			if not (ch is Node3D) or ch is MeshInstance3D: continue
			var g := (ch as Node3D).global_position
			if not AREA.has_point(Vector2(g.x, g.z)) or absf(g.y) > 1.5: continue
			var hit := String(ch.name).trim_prefix("D_") in DROP
			for k in ch.get_children():
				if String(k.name).rstrip("0123456789") in DROP: hit = true
			if hit:
				ch.queue_free(); gone += 1
	if dump: print("[docks105] thinned ", gone)

func _walk(n: Node, seen: Dictionary) -> void:
	if n is MeshInstance3D:
		var g := (n as Node3D).global_position
		if AREA.has_point(Vector2(g.x, g.z)) and g.y < 40.0:
			var key := "%s|%s" % [n.get_parent().name, String(n.name).rstrip("0123456789@")]
			if not seen.has(key): seen[key] = {n = 0, p = g.snapped(Vector3(0.1, 0.1, 0.1))}
			seen[key].n += 1
	for c in n.get_children(): _walk(c, seen)
