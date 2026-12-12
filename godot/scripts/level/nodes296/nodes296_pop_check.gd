extends Node
## `--nodes296-pop-check`: forces Dodger's kill rating ("7/10" over its tag line) 8 times, 3 s apart, and counts the
## frames where the two labels' boxes cross by more than 12 % of the smaller one with both showing (hud283's rule).
## Prints `[nodes296] pop check: pops 8, frames N, overlap frames M` and quits. Run with --no-bots.
var t := 0.0
var pops := 0
var frames := 0
var over := 0
var d: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	t += dt
	if d == null:
		for n in get_tree().root.find_children("*", "Node", true, false):
			var s: Script = n.get_script()
			if s and s.resource_path.ends_with("systems/dodger.gd") and n.get("pop_label") != null: d = n; break
		return
	if t > 6.0 and pops < 8 and t > 6.0 + pops * 3.0:
		d.combo = 0
		d._rate([{air = true, dist = 30.0}])
		pops += 1
	var a: Label = d.pop_label
	var b: Label = d.pop_sub
	if a.modulate.a > 0.05 and b.modulate.a > 0.05:
		frames += 1
		var ra := a.get_global_rect(); var rb := b.get_global_rect()
		var x := ra.intersection(rb)
		if x.has_area() and x.get_area() > 0.12 * minf(ra.get_area(), rb.get_area()): over += 1
	if pops >= 8 and t > 6.0 + pops * 3.0 + 1.0:
		print("[nodes296] pop check: pops %d, frames %d, overlap frames %d" % [pops, frames, over])
		get_tree().quit()
