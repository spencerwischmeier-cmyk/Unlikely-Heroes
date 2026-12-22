extends Node
## `--citlook496-probe=<tsv>`: how many citizens walk in lockstep. Every 0.1 s: pairs of people within 8 m of each other, both
## walking (over 0.8 m/s) in the same clip and shown near the player. A pair is in step once both strides have stayed within
## 6 % of a stride of each other for 2 s. Also people who glide: over 1 m/s in a clip with no steps (carry, idle, look).
## Works with --no-citlook496 for a before.
const WALKS := ["run", "run2", "sneak", "carrywalk", "carry"]
var out := ""
var t := 0.0
var save_t := 0.0
var last := {}          # node id -> position
var runs := {}          # "id:id" -> seconds in step so far
var pair_s := 0.0
var lock_s := 0.0
var walk_s := 0.0
var glide_s := 0.0

func _ready() -> void:
	process_priority = 200
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--citlook496-probe="): out = a.get_slice("=", 1)

func _process(dt: float) -> void:
	t += dt; save_t += dt
	if t < 0.1: return
	var el := t; t = 0.0
	var crowd: Node = get_parent().get_node_or_null("Panic/Crowd")
	if crowd == null or crowd.get("ready_") != true: return
	var w: Array = []; var now := {}
	for p in crowd.people:
		if p.ap == null or not p.near or not p.node.visible: continue
		var id: int = p.node.get_instance_id(); now[id] = p.node.position
		if not last.has(id): continue
		var d: Vector3 = p.node.position - last[id]; d.y = 0.0
		var v := d.length() / el; var c := String(p.ap.current_animation)
		if v > 9.0 or v < 0.8: continue
		if v > 1.0:
			walk_s += el
			if c in ["carry", "idle", "look"]: glide_s += el
		if c in WALKS: w.append([id, c, p.ap.current_animation_position / p.ap.current_animation_length, p.node.position])
	last = now
	var r2 := {}
	for i in w.size():
		for j in range(i + 1, w.size()):
			if w[i][1] != w[j][1] or w[i][3].distance_to(w[j][3]) > 8.0: continue
			pair_s += el
			var k := "%d:%d" % [w[i][0], w[j][0]]
			if absf(wrapf(w[i][2] - w[j][2], -0.5, 0.5)) > 0.06: continue
			r2[k] = float(runs.get(k, 0.0)) + el
			if r2[k] > 2.0: lock_s += el
	runs = r2
	if save_t > 5.0:
		save_t = 0.0
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string("pair_s\tin_step_s\tin_step_pct\twalk_s\tglide_s\tglide_pct\n%.1f\t%.1f\t%.2f\t%.1f\t%.1f\t%.1f\n" % [pair_s, lock_s, 100.0 * lock_s / maxf(pair_s, 0.1), walk_s, glide_s, 100.0 * glide_s / maxf(walk_s, 0.1)])
