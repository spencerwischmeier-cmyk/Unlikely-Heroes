extends Node
## flinch403 boss tell probe (`--flinch403-boss[=out.txt]`, with --enemy-test=boss --no-bots --et-bot --et-god): every
## Crane Bot attack wind-up (spray, slam, sweep_wind, quake_wind, crew) and how it ended: "done" (went on into its own
## follow-up), "jam" (a heavy hit >= 6 jammed the rivet volley: cranebot._big_hit, existing gameplay), "stun" (a kit stun /
## stunned state), "other" (phase change, rip, dying). Also the Crew Chief's charge wind-ups and roller fuses, if present.
## Prints a TELLS line on quit. Used to check flinch403 (visual only) does not cut tells: compare --no-flinch403 runs.
var out := ""
var last_state := ""
var last_st := 0.0
var counts := {}
var t := 0.0

func _ready() -> void:
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--flinch403-boss="): out = a.substr(17)
	get_tree().root.tree_exiting.connect(_report)

func _add(k: String) -> void:
	counts[k] = int(counts.get(k, 0)) + 1

func _physics_process(dt: float) -> void:
	t += dt
	var bs := get_tree().get_nodes_in_group("boss")
	if bs.is_empty(): return
	var b: Node = bs[0]
	var s := String(b.get("state"))
	if s != last_state:
		if last_state in ["spray", "slam", "sweep_wind", "quake_wind", "crew"]:
			var how := "done"
			if last_state == "spray" and s == "idle" and last_st > 0.15 and int(b.get("sprays")) == 0: how = "jam"
			elif s == "stunned" or s == "jib_stuck": how = "stun"
			elif s in ["rip", "dying", "off", "overtime", "deck"]: how = "other"
			_add(last_state + ":" + how)
		if s in ["spray", "slam", "sweep_wind", "quake_wind", "crew"]: _add(s + ":start")
		last_state = s
	last_st = float(b.get("st_t"))

func _report() -> void:
	var keys := counts.keys(); keys.sort()
	var line := "[flinch403-boss] TELLS " + " ".join(keys.map(func(k): return "%s=%d" % [k, counts[k]]))
	print(line)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE); if f: f.store_string(line + "\n"); f.close()
