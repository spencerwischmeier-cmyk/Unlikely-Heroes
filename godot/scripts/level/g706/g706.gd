extends "res://scripts/level/g661/fresh.gd"
## g706: fast parts of the bots and the Crane Bot (wings, a darting hornet, a rolling ball, the jib on a sweep, the dropping magnet) leave no
## trail under TAA on the PC. Off with `--no-g706` or `--no-g661`; `--g706-log` prints what was treated. How: g661/fresh.gd.
## Numbers: manager/g706/report.md.
const RESCAN := 60               # frames between two looks at a bot's pieces

static func wanted() -> bool:
	if _args.has("--no-g706") or _args.has("--no-g661"): return false
	return _args.has("--g706-force") or can()

var _bots := {}                  # instance id -> [frame of the last look, pieces]

func _init() -> void: tag = "g706"

func gather(_cam: Camera3D) -> Array:
	var seen := {}; var o := []
	for b in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss"):
		var id := b.get_instance_id(); seen[id] = true
		if (b as Node3D).is_visible_in_tree() and (not _bots.has(id) or _n - _bots[id][0] >= RESCAN):
			_bots[id] = [_n, pieces(b, String(b.call("kind")) if b.has_method("kind") else "?", _bots.get(id, [0, []])[1])]
		if _bots.has(id): o.append_array(_bots[id][1])
	for id: int in _bots.keys(): if not seen.has(id): _bots.erase(id)
	return o
