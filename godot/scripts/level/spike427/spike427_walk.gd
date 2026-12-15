extends Node
## spike427: lists the level's scrap heaps and junk piles for fix129, which otherwise searched the whole level for them
## in the first hornet's physics step (55-60 ms in every fight with hornets). From its first frame it walks the level,
## ~2.5 ms a frame, and SceneTree.node_added adds the ones placed meanwhile or later (Kit.place names a prop before it
## adds it), so the list is the whole level's whenever the walk is done. fix129 still makes its boxes at the first
## hornet, from these nodes. If a hornet comes before the walk ends, fix129 searches as before.
const S := preload("res://scripts/level/spike427/spike427.gd")
const F129 := preload("res://scripts/level/fix129/fix129.gd")
var L: Node
var _started := false
var _stack: Array = []

func _init() -> void:
	name = "Spike427Walk"

func _ready() -> void:
	L = get_parent()
	if F129.off: set_process(false); return
	F129.walk_for = 0; F129.walk_ids = []
	get_tree().node_added.connect(_on_added)

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_added): get_tree().node_added.disconnect(_on_added)

func _on_added(n: Node) -> void:
	if F129._heaps_for == L: get_tree().node_added.disconnect(_on_added); return     # (fix129 has made its boxes)
	if n is Node3D and F129.heap_name(String(n.name)): F129.walk_ids.append(n.get_instance_id())

func _process(_dt: float) -> void:
	if L == null or not is_instance_valid(L) or F129._heaps_for == L: set_process(false); return
	if not _started:
		_started = true
		var ch := L.get_children()
		for k in range(ch.size() - 1, -1, -1): _stack.append(ch[k].get_instance_id())
	var until := Time.get_ticks_usec() + S.SLICE_US
	var n := 0
	while not _stack.is_empty():
		var nd = instance_from_id(int(_stack.pop_back()))
		if nd == null or not is_instance_valid(nd): continue
		var node: Node = nd
		if node is Node3D and F129.heap_name(String(node.name)): F129.walk_ids.append(node.get_instance_id())
		var ch := node.get_children()
		for k in range(ch.size() - 1, -1, -1): _stack.append(ch[k].get_instance_id())
		n += 1
		if n % 32 == 0 and Time.get_ticks_usec() >= until: return
	F129.walk_for = L.get_instance_id()
	set_process(false)
