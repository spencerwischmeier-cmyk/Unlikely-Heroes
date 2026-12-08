extends SceneTree
## Retargets Meshy library clips onto Vesk's skeleton and saves them as an AnimationLibrary
## (res://models/vesk_moves.res, animation only, no mesh). Used by player.gd's animation polish.
##
## Meshy re-rigs now use a different 24-bone layout (Hips, Spine02, Spine01, Spine (lowest first), neck, Head, ... in cm),
## so clips can't be copied bone-for-bone. Both rigs were built from the same A-pose mesh, so their rest
## poses describe the same posture: each frame is moved over as a world-space rotation delta from rest
## (G_dst = G_src * R_src^-1 * R_dst), the hips height is scaled to Vesk's, horizontal root motion is
## dropped (physics moves him), and bones Meshy doesn't animate (fingers, the gun bone) hold the pose
## from Vesk's own idle clip so hands don't spring open.
##
## Run (from godot/):
##   godot --headless --path . -s res://tools/retarget_vesk.gd -- <out.res> <clip.glb>:<src anim>:<name>[:t0:t1[:loop|noyaw]] ...
## Source glbs come from art/meshy/moves.py (Meshy rig + animation batch on the re-rigged Vesk).

const MAP := { "Hips": "pelvis", "Spine02": "spine0", "Spine01": "spine", "Spine": "chest", "neck": "neck", "Head": "head",
	"LeftShoulder": "mixamorig_LeftShoulder", "LeftArm": "mixamorig_LeftArm", "LeftForeArm": "mixamorig_LeftForeArm", "LeftHand": "mixamorig_LeftHand",
	"RightShoulder": "mixamorig_RightShoulder", "RightArm": "mixamorig_RightArm", "RightForeArm": "mixamorig_RightForeArm", "RightHand": "mixamorig_RightHand",
	"LeftUpLeg": "thigh.L", "LeftLeg": "shin.L", "LeftFoot": "foot.L", "LeftToeBase": "mixamorig_LeftToeBase",
	"RightUpLeg": "thigh.R", "RightLeg": "shin.R", "RightFoot": "foot.R", "RightToeBase": "mixamorig_RightToeBase" }
const FPS := 30.0

var dst: Skeleton3D
var idle: Animation

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	# RETARGET_DST=res://models/hero_dome.glb retargets onto the masked dome-suit hero instead (same bone names)
	var dst_path := OS.get_environment("RETARGET_DST") if OS.get_environment("RETARGET_DST") != "" else "res://models/vesk.glb"
	var hero: Node = load(dst_path).instantiate()
	dst = hero.find_child("Skeleton3D", true, false)
	idle = (hero.find_child("AnimationPlayer", true, false) as AnimationPlayer).get_animation("idle")
	var lib := AnimationLibrary.new()
	var cache := {}
	for spec in args.slice(1):
		var p := (spec as String).split(":")
		if not cache.has(p[0]):
			var doc := GLTFDocument.new(); var st := GLTFState.new()
			if doc.append_from_file(p[0], st) != OK: push_error("can't read " + p[0]); continue
			cache[p[0]] = doc.generate_scene(st)
		var scene: Node = cache[p[0]]
		var ap: AnimationPlayer = scene.find_child("AnimationPlayer", true, false)
		var src_name := ""
		for n in ap.get_animation_list():
			if p[1] == "*" or String(n).to_lower().contains(p[1].to_lower()): src_name = n; break
		if src_name == "":
			push_error("no clip like %s in %s: %s" % [p[1], p[0], ap.get_animation_list()]); continue
		var t0 := float(p[3]) if p.size() > 3 else 0.0
		var t1 := float(p[4]) if p.size() > 4 else -1.0
		var loop := p.size() > 5 and p[5] == "loop"
		var a := _retarget(scene, ap.get_animation(src_name), t0, t1, p.size() > 5 and p[5] == "noyaw")
		a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		lib.add_animation(p[2], a)
		print("clip %s <- %s [%.2f..%.2f] len %.2f" % [p[2], src_name, t0, t1, a.length])
	for n in lib.get_animation_list(): lib.get_animation(n).compress()
	print("save ", ResourceSaver.save(lib, out, ResourceSaver.FLAG_COMPRESS))
	quit()

## noyaw: the whole pose is turned back so the hips keep the heading they start with (swings that spin the
## body round would otherwise end facing sideways; the game turns Vesk itself)
func _retarget(scene: Node, a: Animation, t0: float, t1: float, noyaw := false) -> Animation:
	var src: Skeleton3D = scene.find_child("Skeleton3D", true, false)
	# world scale of the source skeleton (Meshy armatures are in cm under a 0.01 node)
	var sscale := 1.0
	var n: Node = src
	while n is Node3D:
		sscale *= (n as Node3D).transform.basis.get_scale().y
		n = n.get_parent()
	if t1 < 0.0: t1 = a.length
	# source track lookup: bone index -> [rot track, pos track]
	var rot := {}; var pos := {}
	for t in a.get_track_count():
		var bn := String(a.track_get_path(t).get_concatenated_subnames())
		var bi := src.find_bone(bn)
		if bi < 0: continue
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D: rot[bi] = t
		elif a.track_get_type(t) == Animation.TYPE_POSITION_3D: pos[bi] = t
	var s2d := {}   # dst bone -> src bone
	for k in MAP:
		var si := src.find_bone(k)
		if si < 0: si = src.find_bone("mixamorig:" + k)
		var di := dst.find_bone(MAP[k])
		if si >= 0 and di >= 0: s2d[di] = si
	var src_rest_g := []; var dst_rest_g := []
	for i in src.get_bone_count(): src_rest_g.append(src.get_bone_global_rest(i).basis.get_rotation_quaternion())
	for i in dst.get_bone_count(): dst_rest_g.append(dst.get_bone_global_rest(i).basis.get_rotation_quaternion())
	var hips_s := src.find_bone("Hips")
	var pel := dst.find_bone("pelvis")
	var k_h := dst.get_bone_global_rest(pel).origin.y / (src.get_bone_global_rest(hips_s).origin.y * sscale)
	var pel_rest := dst.get_bone_rest(pel).origin
	var out := Animation.new()
	var tracks := {}
	for i in dst.get_bone_count():
		var tr := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(tr, NodePath("Vesk/Skeleton3D:" + dst.get_bone_name(i)))
		tracks[i] = tr
	var ptr := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(ptr, NodePath("Vesk/Skeleton3D:pelvis"))
	# idle's first frame for the bones we don't drive
	var hold := {}
	for t in idle.get_track_count():
		if idle.track_get_type(t) != Animation.TYPE_ROTATION_3D: continue
		var bi := dst.find_bone(String(idle.track_get_path(t).get_concatenated_subnames()))
		if bi >= 0: hold[bi] = idle.rotation_track_interpolate(t, 0.0)
	var frames := maxi(1, int(round((t1 - t0) * FPS)))
	var hip0 := Vector3.ZERO
	var yaw0 := 0.0
	# frame -1 is the source clip's own start (t = 0): with noyaw the heading is taken from there, so a
	# crop that begins mid-wind-up still faces the way the move starts
	for f in range(-1, frames + 1):
		var t := 0.0 if f < 0 else minf(t0 + f / FPS, t1)
		# pose the source skeleton at t and read its global rotations
		for bi in src.get_bone_count():
			src.set_bone_pose_rotation(bi, a.rotation_track_interpolate(rot[bi], t) if rot.has(bi) else src.get_bone_rest(bi).basis.get_rotation_quaternion())
			src.set_bone_pose_position(bi, a.position_track_interpolate(pos[bi], t) if pos.has(bi) else src.get_bone_rest(bi).origin)
		var sg := []
		for bi in src.get_bone_count():
			var lp := Basis(src.get_bone_pose_rotation(bi))
			var par := src.get_bone_parent(bi)
			sg.append(Quaternion((Basis(sg[par]) if par >= 0 else Basis()) * lp).normalized())
		if noyaw:
			var fwd: Vector3 = (sg[hips_s] as Quaternion) * ((src_rest_g[hips_s] as Quaternion).inverse() * Vector3.BACK)
			var yaw := atan2(fwd.x, fwd.z)
			if f < 0: yaw0 = yaw
			var fix := Quaternion(Vector3.UP, angle_difference(yaw, yaw0))
			for bi in sg.size(): sg[bi] = (fix * sg[bi]).normalized()
		if f < 0: continue
		var dg := {}
		for di in dst.get_bone_count():
			var par := dst.get_bone_parent(di)
			var pg: Quaternion = dg[par] if par >= 0 else Quaternion()
			var local: Quaternion
			if s2d.has(di):
				var si: int = s2d[di]
				var g: Quaternion = (sg[si] as Quaternion) * (src_rest_g[si] as Quaternion).inverse() * (dst_rest_g[di] as Quaternion)
				local = (pg.inverse() * g).normalized()
			else:
				local = hold.get(di, dst.get_bone_rest(di).basis.get_rotation_quaternion())
			dg[di] = (pg * local).normalized()
			out.rotation_track_insert_key(tracks[di], t - t0, local)
		# hips: global position from the source (in metres), height scaled; horizontal motion dropped
		var hp := _global_pos(src, hips_s) * sscale
		if f == 0: hip0 = hp
		out.position_track_insert_key(ptr, t - t0, Vector3(pel_rest.x, hp.y * k_h, pel_rest.z))
	out.length = t1 - t0
	return out

func _global_pos(sk: Skeleton3D, bi: int) -> Vector3:
	var x := Transform3D(Basis(sk.get_bone_pose_rotation(bi)), sk.get_bone_pose_position(bi))
	var p := sk.get_bone_parent(bi)
	while p >= 0:
		x = Transform3D(Basis(sk.get_bone_pose_rotation(p)), sk.get_bone_pose_position(p)) * x
		p = sk.get_bone_parent(p)
	return x.origin
