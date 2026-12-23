extends Node
## poles184: Spencer's "black lines" on the two bridges. At the Lantern Bridge entrance (the Market Terrace gate and the
## LANTERN BRIDGE gate) and at the freight-gangway end of the plaza, sign_mounts.gd found nothing to hang the high gate signs
## from and ran two thin dark posts per sign (5 m+) down to the deck, right in the walkway. The signs are part of the red gates,
## so those tall Mount nodes are hidden (the signs, the gates and the lanterns stay; low boards keep their short mounts).
## The overhead beam stays: it already stands on the gate's own side pillars. `--no-poles184` = off.

## the two bridges: Lantern Bridge incl. both gates; the freight gangway's two sign gantries (plaza end z 5, yard end z -43.5)
const BRIDGES := [AABB(Vector3(-57, -1, 27), Vector3(37, 6, 12)), AABB(Vector3(-12, -1, 0), Vector3(12, 8, 10)), AABB(Vector3(-12, -1, -48), Vector3(12, 8, 10))]

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 5:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var n := 0
	for node in Game.level.find_children("Mount", "Node3D", true, false):
		var h := node as Node3D
		if h.has_meta("poles184") or not h.visible: continue
		var hit := false
		for r in preload("res://scripts/level/g967/g967.gd").bridges(BRIDGES): if (r as AABB).has_point(h.get_parent().global_position): hit = true
		if not hit: continue
		var tall := 0.0
		for mi in h.find_children("*", "MeshInstance3D", true, false):
			tall = maxf(tall, ((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()).size.y)
		if tall > 2.4:
			if OS.get_cmdline_user_args().has("--poles184-log"): print("[poles184] ", h.get_parent().global_position.snapped(Vector3(.1,.1,.1)), " tall ", snappedf(tall, .1))
			h.visible = false; h.set_meta("poles184", true); n += 1
	if OS.get_cmdline_user_args().has("--poles184-log"): print("[poles184] tall mounts hidden ", n)
