extends Node
## walla376 yard cheer check (`--walla376-yard`, run with `--yard-selftest`, which releases the pen and starts the boss
## crowd at 1 s): plays the boss-end cheer at 12 s, prints the pass's yard stats at 16 s and quits.
var t := 0.0
var ended := false

func _process(dt: float) -> void:
	t += dt
	if t > 12.0 and not ended:
		ended = true
		var yl: Node = Game.level.find_child("YardLife", true, false) if Game.level else null
		if yl: yl._boss_end()
		print("[walla376] yard check: boss end cheer at %.1f s" % t)
	if t > 16.0:
		var w = preload("res://scripts/level/walla376/walla376.gd").inst
		print("[walla376] yard check stats %s" % (w.stats if w else "no pass"))
		get_tree().quit()
