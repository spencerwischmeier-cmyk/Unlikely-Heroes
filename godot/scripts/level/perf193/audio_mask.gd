extends Node
## perf193: every AudioStreamPlayer3D gets area_mask 0. With the default mask (1) each playing 3D player runs a physics
## point query for Area3D audio-bus overrides every time it updates its panning (about once per audio mix, up to 120
## times a second, ~85 players in the level). Nothing in the game uses Area3D audio-bus or reverb overrides (no
## audio_bus_override / reverb_bus_enabled anywhere), so the query never found anything: same sound, less CPU.
## If an Area3D audio override is ever added, delete this file's hook (areas/zzz..._perf193.gd) or pass --no-perf193.

var n := 0

func _ready() -> void:
	get_tree().node_added.connect(_added)
	for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): _added(p)

func _added(node: Node) -> void:
	if node is AudioStreamPlayer3D and (node as AudioStreamPlayer3D).area_mask != 0:
		(node as AudioStreamPlayer3D).area_mask = 0
		n += 1
