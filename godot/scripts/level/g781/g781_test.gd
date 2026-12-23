extends Node
## g781 test (`--g781-test`, headless, no save): nothing changes before the boss; with the recovery run by hand the city fires, the
## embers and the beacons go one after another; at the end none is left. Exit code 1 on a failure. With --no-g781 it must fail.
var L: Node3D
var bad := 0

func _ok(what: String, yes: bool, more := "") -> void:
	print("[g781-test] %s: %s %s" % ["pass" if yes else "FAIL", what, more]); bad += int(not yes)

func _now() -> Dictionary:
	var o := { smoking = 0, full = 0, embers = 1.0, red = 0, turning = 0 }
	for p in L.get_node("Chaos_plumes").get_children():
		if p is GPUParticles3D and p.emitting: o.smoking += 1; o.full += int(p.amount_ratio > 0.9)
	for p in L.get_node("Chaos_arena_fx").get_children(): if p is GPUParticles3D and p.amount == 260: o.embers = p.amount_ratio
	var poles := get_tree().get_nodes_in_group("g781_speaker"); var yaw := poles.map(func(n: Node) -> float: return n.get_node("beacon").rotation.y)
	for n in poles: for l in n.get_children(): if l is OmniLight3D and l.visible and l.light_energy > 0.1: o.red += 1
	for i in 5: await get_tree().physics_frame
	for i in poles.size(): o.turning += int(absf(poles[i].get_node("beacon").rotation.y - yaw[i]) > 0.01)
	return o

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	await get_tree().create_timer(20.0).timeout
	var city := L.get_node("Atmos497")
	var a := await _now(); _ok("before the boss all of it is there", a.smoking == 7 and a.full == 7 and a.embers == 1.0 and a.red == 10, str(a))
	city.set_process(false)
	var last := a.red as int; var steps := 0
	for i in 20:
		city.k = (i + 1) * 0.045; await get_tree().create_timer(0.6).timeout
		var b := await _now(); steps += int(b.red < last); last = b.red
	_ok("one after another", steps >= 6, "%d steps" % steps)
	var c := await _now(); _ok("two wisps, few embers, no red light, nothing turning", c.smoking == 2 and c.full == 0 and c.embers < 0.5 and c.red == 0 and c.turning == 0, str(c))
	print("[g781-test] %s" % ("ALL PASS" if bad == 0 else "FAILED %d" % bad)); get_tree().quit(int(bad > 0))
