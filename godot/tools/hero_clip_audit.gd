extends SceneTree
## Audits every clip the playable hero can play (model clips, move library, cutscene clips) for the two
## glitches players see: feet sinking below the floor and hands/forearms/knees passing into the torso.
##   godot --headless --path . -s res://tools/hero_clip_audit.gd [-- --hero-vesk]
## Prints one line per clip: worst sink (m below the rest-pose floor), worst limb-in-torso depth, and frame times.
const HeroPick := preload("res://scripts/hero_pick.gd")

var h: Node3D
func _initialize() -> void:
	h = load(HeroPick.model()).instantiate()
	root.add_child.call_deferred(h)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var ap: AnimationPlayer = h.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = h.find_child("Skeleton3D", true, false)
	for pair in [["m", HeroPick.moves()], ["cs", HeroPick.cs_anims()]]:
		var p: String = pair[1]
		if not ResourceLoader.exists(p): continue
		var r = load(p)
		if r is AnimationLibrary: ap.add_animation_library(pair[0], r)
		elif r is PackedScene:
			var s: Node = r.instantiate(); var a2: AnimationPlayer = s.find_child("AnimationPlayer", true, false)
			if a2:
				var lib := AnimationLibrary.new()
				for n in a2.get_animation_list(): lib.add_animation(n, a2.get_animation(n))
				ap.add_animation_library(pair[0], lib)
	var xf := sk.global_transform
	var B := func(n: String) -> int:
		var i: int = sk.find_bone(n)
		if i < 0: i = sk.find_bone("mixamorig_" + n)
		if i < 0: i = sk.find_bone("mixamorig:" + n)
		return i
	var feet := [B.call("foot.L"), B.call("foot.R"), B.call("LeftToeBase"), B.call("RightToeBase")]
	var limbs := {"handL": B.call("LeftHand"), "handR": B.call("RightHand"), "foreL": B.call("LeftForeArm"), "foreR": B.call("RightForeArm")}
	var chest: int = B.call("chest"); var pelvis: int = B.call("pelvis")
	# rest floor and torso size
	sk.reset_bone_poses()
	var floor_y := INF
	for f in feet: if f >= 0: floor_y = minf(floor_y, (xf * sk.get_bone_global_pose(f)).origin.y)
	var torso_r := 0.0
	for k in ["handL", "handR"]:
		pass
	# torso radius: half the rest shoulder width (arm roots) * 0.8
	var la: int = B.call("LeftArm")
	var ra: int = B.call("RightArm")
	torso_r = (xf * sk.get_bone_global_pose(la)).origin.distance_to((xf * sk.get_bone_global_pose(ra)).origin) * 0.5 * 0.8
	print("[audit] floor_y=%.3f torso_r=%.3f" % [floor_y, torso_r])
	for lib in ap.get_animation_library_list():
		for an in ap.get_animation_library(lib).get_animation_list():
			var full: String = an if lib == "" else "%s/%s" % [lib, an]
			var a := ap.get_animation(full)
			ap.play(full); ap.advance(0)
			var sink := 0.0; var sink_t := 0.0; var clip := 0.0; var clip_t := 0.0; var clip_w := ""
			var N := 24
			for i in N + 1:
				var t := a.length * i / N
				ap.seek(t, true)
				sk.force_update_all_bone_transforms()
				for f in feet:
					if f < 0: continue
					var y := (xf * sk.get_bone_global_pose(f)).origin.y - floor_y
					if -y > sink: sink = -y; sink_t = t
				if chest < 0 or pelvis < 0: continue
				var c := (xf * sk.get_bone_global_pose(chest)).origin; var pv := (xf * sk.get_bone_global_pose(pelvis)).origin
				var axis := (c - pv)
				for k in limbs:
					var li: int = limbs[k]
					if li < 0: continue
					var q := (xf * sk.get_bone_global_pose(li)).origin
					var u := clampf((q - pv).dot(axis) / axis.length_squared(), 0.0, 1.4)
					var d := q.distance_to(pv + axis * u)
					var depth := torso_r - d
					if depth > clip: clip = depth; clip_t = t; clip_w = k
			print("[audit] %-28s len=%5.2f sink=%.3f@%.2f inside=%.3f %s@%.2f" % [full, a.length, sink, sink_t, clip, clip_w, clip_t])
	quit()
