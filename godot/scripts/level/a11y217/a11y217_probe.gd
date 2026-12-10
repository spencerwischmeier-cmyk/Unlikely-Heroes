extends Node
## a11y217: flash / flicker probe (`--a11y217-probe[=<secs>]`, with an `--enemy-test=zone --story-from=<zone> --et-bot`
## fight, or `--enemy-test=boss --et-bot`). Every frame it samples:
##  - each bot's hit flash (its first flash material's emission and the eye colour): a flash is a climb of >= 0.5 above the last low;
##    reports the most flashes any one bot made in a 1 s window and the brightest value
##  - the fight camera's prop hides (cam187 / cam188 units): hide/show toggles per unit, most in any 2 s window
##  - additive pops and rings (FX / fx59 / foes205 effects under FX): how many start per second, peak
## and prints one "[a11y217]" summary line at the end (with the flashing setting), so ON and REDUCED runs compare.

var secs := 60.0
var t := 0.0
var bots := {}        # id -> { last, edges: Array[float] }
var peak_emit := 0.0
var max_rate := 0
var hides := {}       # unit key -> Array[float] toggle times
var was_hid := {}
var max_toggle := 0
var pops: Array = []
var max_pops := 0
var done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a11y217-probe="): secs = float(a.substr(16))
	var fx: Node = get_tree().root.find_child("FX", true, false)
	if fx: fx.child_entered_tree.connect(func(n): if n is MeshInstance3D: pops.append(t))

func _process(dt: float) -> void:
	if done or not is_inside_tree() or get_tree().paused: return
	t += dt
	for b in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss"):
		if not is_instance_valid(b) or not ("flash_mats" in b): continue
		var fm: Array = b.flash_mats
		if fm.is_empty(): continue
		var v: float = (fm[0] as StandardMaterial3D).emission_energy_multiplier
		peak_emit = maxf(peak_emit, v)
		var id := b.get_instance_id()
		var r: Dictionary = bots.get(id, { low = v, edges = [] })
		# one flash = the glow climbing 0.5 or more above its lowest point since the last flash
		if v - float(r.low) >= 0.5:
			(r.edges as Array).append(t)
			var n := (r.edges as Array).filter(func(x): return t - x <= 1.0).size()
			max_rate = maxi(max_rate, n)
			r.low = v
		r.low = minf(float(r.low), v); bots[id] = r
	var cam187: Node = get_tree().root.find_child("Cam187", true, false)
	if cam187 and "hid" in cam187:
		var now_hid: Dictionary = cam187.hid
		for k in now_hid.keys() + was_hid.keys():
			var h := now_hid.has(k)
			if h != was_hid.has(k):
				var arr: Array = hides.get(k, []); arr.append(t); hides[k] = arr
				max_toggle = maxi(max_toggle, arr.filter(func(x): return t - x <= 2.0).size())
		was_hid = now_hid.duplicate()
	pops = pops.filter(func(x): return t - x <= 1.0)
	max_pops = maxi(max_pops, pops.size())
	if t >= secs: _report()

func _exit_tree() -> void:
	_report()   # the enemy test quits when the fight is over, often before `secs`

func _report() -> void:
	if done: return
	done = true
	print("[a11y217] flashing %s, shake x%.2f: bots seen %d, most hit flashes by one bot in 1 s %d, brightest hit flash %.2f | camera prop hides: units %d, most hide/show toggles by one unit in 2 s %d | FX meshes started in 1 s, most %d" % [
			"REDUCED" if Game.reduce_flash else "ON", Game.shake_scale, bots.size(), max_rate, peak_emit, hides.size(), max_toggle, max_pops])
