extends Node
## keep494: the pass over every particle emitter in the game (keep494.gd apply), at the level's first frame and then
## as emitters are added (areas finishing deferred, the env airs, wake-on-approach plumes, cutscene sets, Vesk's jets).
const K := preload("res://scripts/level/keep494/keep494.gd")

func _ready() -> void:
	_scan.call_deferred()
	get_tree().node_added.connect(_on_added)

func _scan() -> void:
	var root := get_tree().root
	for n in root.find_children("*", "CPUParticles3D", true, false) + root.find_children("*", "GPUParticles3D", true, false):
		K.apply(n as GeometryInstance3D)
	if K.log_on: print("[keep494] first pass: %s" % K.stats)

func _on_added(n: Node) -> void:
	if (n is CPUParticles3D or n is GPUParticles3D) and n.get_parent() != FX:
		if F1038: _later_any.call_deferred(n)
		else: _later.call_deferred(n)

static var F1038: bool = not OS.get_cmdline_user_args().has("--no-f1038")   # f1038: untyped, a freed emitter is skipped (see black481)
func _later_any(n) -> void:
	if is_instance_valid(n): _later(n)

## once its builder has set it up (the same frame, deferred)
func _later(n: Node) -> void:
	if is_instance_valid(n): K.apply(n as GeometryInstance3D)
