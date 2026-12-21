extends Node
## keep494 survey (`--keep494-survey=<tsv>`, dev; with --no-title --no-cutscenes --no-bots --no-capture): every particle
## emitter in the game, once, with what keep-scale on would do to it. Vesk is stood at every debug spot for SPOT_S s
## so the emitters that wake (or are built) on approach are met; FX's pooled bursts are fired once out of sight
## at the start. One row per emitter: owner script, path, amount, lifetime, quad/mesh size, material (billboard,
## keep-scale), scale range, the curve sampled at 0 / .25 / .5 / .75 / 1 and its mean over the life, the node's own
## scale, and `eff` = range mean x curve mean x node scale (the average drawn size against today's 1.0), plus what
## keep494 does to it.
const SPOT_S := 5.0
var out := ""
var _seen := {}          # emitter instance id -> true
var _rows: Array = []
var _spots: Array = []
var _i := -1
var _t := 0.0
var _st := 0.0
var _scan_t := 0.0
var _fx_done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--keep494-survey="): out = a.substr(17)

func _process(dt: float) -> void:
	_t += dt; _scan_t += dt
	if Game.level == null or Game.player == null: return
	if _spots.is_empty():
		if _t < 12.0: return
		for k in Game.level.debug_spots: _spots.append(k)
		_spots.sort()
	if not _fx_done and _t > 14.0:
		_fx_done = true
		var far := Vector3(0, -200, 0)
		FX.sparks(far); FX.puff(far); FX.dust(far); FX.explosion(far); FX.hit_sparks(far, Vector3.UP); FX.death_burst(far); FX.smoke_trail(far); FX.wisp(far)
	if _scan_t > 1.0:
		_scan_t = 0.0; _scan()
	_st += dt
	if _t > 16.0 and (_i < 0 or _st > SPOT_S):
		_i += 1; _st = 0.0
		if _i >= _spots.size(): _write(); get_tree().quit(); return
		var s: Array = Game.level.debug_spots.get(_spots[_i], [])
		if not s.is_empty():
			Game.player.global_position = s[0] + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO
			print("[keep494-survey] spot %s (%d of %d)" % [_spots[_i], _i + 1, _spots.size()])
		if _i % 10 == 9: _write()

func _scan() -> void:
	var root := get_tree().root
	for n in root.find_children("*", "CPUParticles3D", true, false) + root.find_children("*", "GPUParticles3D", true, false):
		if _seen.has(n.get_instance_id()): continue
		_seen[n.get_instance_id()] = true
		_rows.append(_row(n))

static func owner_of(n: Node) -> String:
	var p := n.get_parent()
	while p != null:
		if p.get_script() != null: return String(p.get_script().resource_path).get_file().get_basename()
		p = p.get_parent()
	return "?"

static func curve_info(c: Curve) -> Array:
	if c == null: return ["-", 1.0]
	var s: Array = []
	var m := 0.0
	for i in 5: s.append("%.2f" % c.sample(i / 4.0))
	for i in 41: m += c.sample(i / 40.0) / 41.0
	return [",".join(s), m]

func _row(n: Node) -> String:
	var K := preload("res://scripts/level/keep494/keep494.gd")
	var info: Dictionary = K.info(n)
	var mesh_s := "-"
	var mesh: Mesh = info.get("mesh")
	if mesh is QuadMesh: mesh_s = "quad %.2fx%.2f" % [(mesh as QuadMesh).size.x, (mesh as QuadMesh).size.y]
	elif mesh != null: mesh_s = "%s %s" % [mesh.get_class(), str(mesh.get_aabb().size.snapped(Vector3.ONE * 0.01))]
	var ci: Array = curve_info(info.get("curve"))
	var ns: float = (n as Node3D).global_transform.basis.get_scale().y
	var eff: float = (float(info.smin) + float(info.smax)) * 0.5 * float(ci[1]) * ns
	return "\t".join([n.get_class().left(3), owner_of(n), str(n.get_path()).replace("/root/Main/", ""), str(info.amount), "%.2f" % float(info.life),
		"1" if info.one_shot else "0", mesh_s, info.mat, "%.2f" % float(info.smin), "%.2f" % float(info.smax), ci[0], "%.2f" % float(ci[1]),
		"%.2f" % ns, "%.2f" % eff, K.plan(n)])

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_line("type\towner\tpath\tamount\tlife\toneshot\tmesh\tmat\tsmin\tsmax\tcurve(0,.25,.5,.75,1)\tcurve_mean\tnode_scale\teff\tkeep494")
	for r in _rows: f.store_line(r)
	f.close()
	print("[keep494-survey] %d emitters -> %s" % [_rows.size(), out])
