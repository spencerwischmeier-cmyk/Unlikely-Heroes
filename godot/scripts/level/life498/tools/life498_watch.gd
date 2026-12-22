extends Node
## life498 dev (`--life498-watch`): crowd145-test's path check every frame (walkers whose path is not marked for a
## re-path), printing each closed cell a path crosses once, with the time and clip231 / crowd488 state.
var crowd: Node = null
var t := 0.0
var _seen := {}      # "layer|x|y" -> true
var bad := 0
func _ready() -> void: process_priority = 205
func _process(dt: float) -> void:
	t += dt
	if crowd == null:
		crowd = preload("res://scripts/level/use371/use371.gd").find_crowd(get_tree())
		if crowd == null: return
	if not crowd.get("ready_"): return
	for p in crowd.people:
		if p.state != "walk" or p.want_path or p.get("u371_last", false) or p.path.is_empty(): continue
		var ly: Dictionary = crowd.layers[p.layer]
		for k in range(p.pi, p.path.size()):
			var c: Vector2i = crowd._cell(ly, p.path[k])
			if crowd._walk_at(ly, c) != 0: continue
			bad += 1
			var key := "%d|%d|%d" % [p.layer, c.x, c.y]
			if _seen.has(key): continue
			_seen[key] = true
			var c231: Node = get_parent().get_node_or_null("Clip231")
			print("[life498-watch] t=%.1f closed cell on a path at %s layer %d (clip231 stage %s) bad so far %d" % [t, (p.path[k] as Vector3).snapped(Vector3.ONE * 0.1), p.layer, c231.get("stage") if c231 else "-", bad])
