extends SceneTree
## sitlean373: sit and lean clips for the four citizen rigs (models/citizens/cit_*.glb), saved as one
## animation-only library per species: models/citizens/sitlean_<species>.res (loaded by
## scripts/level/sitlean373/sitlean373.gd and added to a citizen's AnimationPlayer as library "sl").
##
## Sources (no new Meshy work):
##  - the dome hero's cutscene clips (models/hero_dome_cs_anims.glb, Meshy library actions retargeted earlier):
##    cs_sit (sitting idle), cs_sit_arms (sitting, arms crossed), cs_sit_stand (sit -> stand; played backwards
##    it is the sit-down)
##  - the citizens' own idle / look clips, tipped back from the ankles into a lean against a rail or wall
##    (with the crossed arms of cs_sit_arms on top for one of them)
## The citizen rigs and the dome rig were both rigged by Meshy from A-pose meshes, so each frame moves over as a
## world-space rotation delta from rest (G_dst = G_src * R_src^-1 * R_dst), as tools/retarget_vesk.gd does.
##
## It also skins each species' mesh on the CPU in the finished poses and stores what the game needs to place a
## body without sinking into or floating off a seat or a wall (library meta "fit", metres, model space, +Z forward):
##   sit:  seat  = lowest point of the seat of the pants and thighs; back = the furthest-back point of the back
##         above the seat; foot = lowest point of the feet; front = the furthest-forward point (knees / toes)
##   lean: prof  = for each 5 cm height band, the furthest-back point of the body at or below it
##         (so a body can stand against a wall or rail of any height without any part going through it)
##
## Run (from godot/):  godot --headless --path . -s res://tools/retarget_cit.gd
## Preview:            scripts/level/sitlean373/tools/clip_stills.gd (pose stills, xvfb)

const DOME := "res://models/hero_dome_cs_anims.glb"
const DOME_MAP := { "pelvis": "Hips", "spine0": "Spine02", "spine": "Spine01", "chest": "Spine", "neck": "neck", "head": "Head",
	"mixamorig_LeftShoulder": "LeftShoulder", "mixamorig_LeftArm": "LeftArm", "mixamorig_LeftForeArm": "LeftForeArm", "mixamorig_LeftHand": "LeftHand",
	"mixamorig_RightShoulder": "RightShoulder", "mixamorig_RightArm": "RightArm", "mixamorig_RightForeArm": "RightForeArm", "mixamorig_RightHand": "RightHand",
	"thigh.L": "LeftUpLeg", "shin.L": "LeftLeg", "foot.L": "LeftFoot", "mixamorig_LeftToeBase": "LeftToeBase",
	"thigh.R": "RightUpLeg", "shin.R": "RightLeg", "foot.R": "RightFoot", "mixamorig_RightToeBase": "RightToeBase" }
const SPECIES := ["goat", "bird", "frog", "mole"]
const FPS := 30.0
const UPPER := ["Spine02", "Spine01", "Spine", "neck", "Head", "head_end", "headfront", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand"]
const LEAN_DEG := 9.0

## name: [source, clip, t0, t1 (-1 = end), options]
## options: loop, rev (play backwards), upper = [source, clip, t] (upper body held from that frame), tilt (deg back),
##   shin = [a, b]: shins turned to hang straight down (the dome clip's feet ride up off the floor on a bench), fully
##   before source time a, easing off to none at b (the stand-up's rise), curve: store the placement curves
const SHINS := ["LeftLeg", "RightLeg"]
var CLIPS := {
	"sit": ["dome", "cs_sit", 0.0, -1.0, { loop = true, shin = [99.0, 99.0] }],
	"sit_arms": ["dome", "cs_sit_arms", 0.0, -1.0, { loop = true, shin = [99.0, 99.0] }],
	"sit_down": ["dome", "cs_sit_stand", 1.0, 3.6, { rev = true, curve = true, shin = [1.5, 2.4] }],
	"sit_up": ["dome", "cs_sit_stand", 1.0, 3.6, { curve = true, shin = [1.5, 2.4] }],
	"lean": ["cit", "idle", 0.0, -1.0, { loop = true, tilt = LEAN_DEG, upper = ["dome", "cs_sit_arms", 0.6] }],
	"lean_idle": ["cit", "idle", 0.0, -1.0, { loop = true, tilt = LEAN_DEG }],
	"lean_look": ["cit", "look", 0.0, -1.0, { loop = true, tilt = LEAN_DEG }],
}

class Src:
	var sk: Skeleton3D
	var ap: AnimationPlayer
	var scale := 1.0
	var rest_g: Array = []        # global rest rotations
	var by_dst := {}              # dst bone name -> src bone index
	var hips := -1
	var sg: Array = []            # posed global rotations (last pose())
	var hip_pos := Vector3.ZERO   # posed hips position, skeleton space

	func _init(scene: Node, map: Dictionary) -> void:
		sk = scene.find_child("Skeleton3D", true, false)
		ap = scene.find_child("AnimationPlayer", true, false)
		var n: Node = sk
		while n is Node3D:
			scale *= (n as Node3D).transform.basis.get_scale().y
			n = n.get_parent()
		for i in sk.get_bone_count(): rest_g.append(sk.get_bone_global_rest(i).basis.get_rotation_quaternion())
		for i in sk.get_bone_count():
			var nm := sk.get_bone_name(i)
			var d: String = map.get(nm, nm) if not map.is_empty() else nm
			if map.is_empty() or map.has(nm): by_dst[d] = i
		hips = by_dst.get("Hips", 0)

	func pose(a: Animation, t: float) -> void:
		var rot := {}; var pos := {}
		for k in a.get_track_count():
			var bi := sk.find_bone(String(a.track_get_path(k).get_concatenated_subnames()))
			if bi < 0: continue
			if a.track_get_type(k) == Animation.TYPE_ROTATION_3D: rot[bi] = k
			elif a.track_get_type(k) == Animation.TYPE_POSITION_3D: pos[bi] = k
		sg = []
		var gx := []
		for bi in sk.get_bone_count():
			var q: Quaternion = a.rotation_track_interpolate(rot[bi], t) if rot.has(bi) else sk.get_bone_rest(bi).basis.get_rotation_quaternion()
			var o: Vector3 = a.position_track_interpolate(pos[bi], t) if pos.has(bi) else sk.get_bone_rest(bi).origin
			var x := Transform3D(Basis(q), o)
			var par := sk.get_bone_parent(bi)
			if par >= 0: x = (gx[par] as Transform3D) * x
			gx.append(x)
			sg.append(x.basis.get_rotation_quaternion().normalized())
		hip_pos = (gx[hips] as Transform3D).origin

var dst: Skeleton3D
var dscale := 1.0
var dst_rest_g: Array = []
var meshes: Array = []

func _init() -> void:
	var dome_scene: Node = load(DOME).instantiate()
	var dome := Src.new(dome_scene, DOME_MAP)
	for sp in SPECIES:
		var scene: Node = load("res://models/citizens/cit_%s.glb" % sp).instantiate()
		dst = scene.find_child("Skeleton3D", true, false)
		dscale = 1.0
		var n: Node = dst
		while n is Node3D:
			dscale *= (n as Node3D).transform.basis.get_scale().y
			n = n.get_parent()
		dst_rest_g = []
		for i in dst.get_bone_count(): dst_rest_g.append(dst.get_bone_global_rest(i).basis.get_rotation_quaternion())
		meshes = scene.find_children("*", "MeshInstance3D", true, false)
		var own := Src.new(scene, {})
		var prefix := "cit_%s/Skeleton3D:" % sp
		var lib := AnimationLibrary.new()
		var fit := {}
		for name in CLIPS:
			var c: Array = CLIPS[name]
			var src: Src = dome if c[0] == "dome" else own
			var a: Animation = src.ap.get_animation(c[1])
			var opt: Dictionary = c[4]
			var up: Src = null; var up_a: Animation = null
			if opt.has("upper"):
				up = dome if opt.upper[0] == "dome" else own
				up_a = up.ap.get_animation(opt.upper[1])
			var res := _retarget(src, a, float(c[2]), float(c[3]), opt, up, up_a, prefix)
			var out: Animation = res[0]
			out.loop_mode = Animation.LOOP_LINEAR if opt.get("loop", false) else Animation.LOOP_NONE
			lib.add_animation(name, out)
			fit[name] = _measure(res[1], name, opt.has("curve"))
			if opt.has("shin") and opt.has("curve"):
				# the rise (or the drop) in clip time: shins straight before, standing after
				var a0: float = float(opt.shin[0]) - float(c[2]); var a1: float = float(opt.shin[1]) + 0.9 - float(c[2])
				var ln: float = float(c[3]) - float(c[2])
				fit[name].rise = Vector2(ln - a1, ln - a0) if opt.get("rev", false) else Vector2(a0, a1)
			print("%s %s <- %s:%s len %.2f fit %s" % [sp, name, c[0], c[1], out.length, _short(fit[name])])
		lib.set_meta("fit", fit)
		for nm in lib.get_animation_list(): lib.get_animation(nm).compress()
		var path := "res://models/citizens/sitlean_%s.res" % sp
		print("save %s %d" % [path, ResourceSaver.save(lib, path, ResourceSaver.FLAG_COMPRESS)])
		scene.free()
	dome_scene.free()
	quit()

func _short(f: Dictionary) -> String:
	var s := ""
	for k in f:
		if f[k] is float: s += "%s=%.3f " % [k, f[k]]
	return s

## returns [Animation, Array of posed global transforms (skeleton space) at the sample frames]
func _retarget(src: Src, a: Animation, t0: float, t1: float, opt: Dictionary, up: Src, up_a: Animation, prefix: String) -> Array:
	if t1 < 0.0: t1 = a.length
	var out := Animation.new()
	var tracks := {}
	for i in dst.get_bone_count():
		var tr := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(tr, NodePath(prefix + dst.get_bone_name(i)))
		tracks[i] = tr
	var hips := dst.find_bone("Hips")
	var ptr := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(ptr, NodePath(prefix + "Hips"))
	# hips height: the source's movement from its own rest, scaled to this rig
	var src_hip_rest: Vector3 = src.sk.get_bone_global_rest(src.hips).origin
	var dst_hip_rest: Vector3 = dst.get_bone_global_rest(hips).origin
	var k_h: float = (dst_hip_rest.y * dscale) / (src_hip_rest.y * src.scale)
	var tilt := Quaternion(Vector3.RIGHT, -deg_to_rad(float(opt.get("tilt", 0.0))))
	# tilt pivot: between the ankles at rest
	var pivot: Vector3 = (dst.get_bone_global_rest(dst.find_bone("LeftFoot")).origin + dst.get_bone_global_rest(dst.find_bone("RightFoot")).origin) * 0.5
	if up != null: up.pose(up_a, float(opt.upper[2]))
	var up_g: Array = up.sg.duplicate() if up != null else []
	var frames := maxi(1, int(round((t1 - t0) * FPS)))
	var samples: Array = []
	# horizontal hips: anchored so the hips sit over the rig's own rest spot at the clip's settled (seated / first) frame;
	# the clips came with the hips anywhere up to 35 cm off to one side or behind, different in each clip
	src.pose(a, t0)
	var anchor := Vector2(src.hip_pos.x, src.hip_pos.z)
	var every := 3 if opt.has("curve") else maxi(1, frames / 12)
	for f in range(frames + 1):
		var t := minf(t0 + f / FPS, t1)
		var ts := (t1 - (t - t0)) if opt.get("rev", false) else t
		src.pose(a, ts)
		var dh: Vector3 = src.hip_pos - src_hip_rest
		dh.x = src.hip_pos.x - anchor.x; dh.z = src.hip_pos.z - anchor.y
		var hp: Vector3 = dst_hip_rest + dh * (src.scale / dscale) * k_h
		hp = pivot + tilt * (hp - pivot)
		var dg := {}
		var gx := {}
		var corr := {}            # bone -> extra global rotation carried down to its children (straightened shins)
		var w_shin := 0.0
		if opt.has("shin"): w_shin = 1.0 - smoothstep(float(opt.shin[0]), float(opt.shin[1]), ts)
		for di in dst.get_bone_count():
			var bn := dst.get_bone_name(di)
			var par := dst.get_bone_parent(di)
			var pg: Quaternion = dg[par] if par >= 0 else Quaternion()
			var g: Quaternion
			var s: Src = up if (up != null and bn in UPPER and up.by_dst.has(bn)) else src
			var sgl: Array = up_g if s == up else src.sg
			if s.by_dst.has(bn):
				var si: int = s.by_dst[bn]
				g = tilt * (sgl[si] as Quaternion) * (s.rest_g[si] as Quaternion).inverse() * (dst_rest_g[di] as Quaternion)
				if par >= 0 and corr.has(par): g = (corr[par] as Quaternion) * g
			else:
				g = pg * dst.get_bone_rest(di).basis.get_rotation_quaternion()
			if par >= 0 and corr.has(par): corr[di] = corr[par]
			if w_shin > 0.0 and bn in SHINS:
				var ch := dst.find_bone("LeftFoot" if bn == "LeftLeg" else "RightFoot")
				var d: Vector3 = g * dst.get_bone_rest(ch).origin.normalized()
				var ang := atan2(d.z, -d.y)          # forward swing of the shin from straight down
				var c := Quaternion(Vector3.RIGHT, ang * w_shin)
				g = c * g
				corr[di] = c
			var local := (pg.inverse() * g).normalized()
			dg[di] = (pg * local).normalized()
			out.rotation_track_insert_key(tracks[di], t - t0, local)
			var o: Vector3 = hp if di == hips else dst.get_bone_rest(di).origin
			var lx := Transform3D(Basis(local), o)
			gx[di] = ((gx[par] as Transform3D) * lx) if par >= 0 else lx
		out.position_track_insert_key(ptr, t - t0, hp)
		if f % every == 0 or f == frames: samples.append([t - t0, gx])
	out.length = t1 - t0
	return [out, samples]

## CPU skinning of the species' mesh in each sampled pose -> placement profiles (metres, model space, +Z forward),
## the worst case over the sampled frames:
##   under[i]:  lowest point of the body in the depth band z = Z0 + i * B .. + B (what would sink into a seat)
##   behind[i]: furthest-back point of the body in the height band y = i * B .. + B (what would go into a backrest or wall)
##   foot: lowest point of the feet; top: highest point
const B := 0.05
const Z0 := -1.0
const NZ := 40
const NY := 44
func _measure(samples: Array, clip: String, curve := false) -> Dictionary:
	var feet := ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase", "LeftLeg", "RightLeg"]
	var foot := 99.0; var top := -99.0
	var under := PackedFloat32Array(); under.resize(NZ); under.fill(99.0)
	var behind := PackedFloat32Array(); behind.resize(NY); behind.fill(99.0)
	for smp in samples:
		var gx: Dictionary = smp[1]
		for mi in meshes:
			var m := mi as MeshInstance3D
			var sk := m.skin
			if sk == null: continue
			var bones := []
			var binds := []
			for b in sk.get_bind_count():
				var bi := sk.get_bind_bone(b)
				if bi < 0: bi = dst.find_bone(sk.get_bind_name(b))
				bones.append(bi)
				binds.append((gx[bi] as Transform3D) * sk.get_bind_pose(b))
			for si in m.mesh.get_surface_count():
				var arr := m.mesh.surface_get_arrays(si)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
				var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
				var per := bs.size() / maxi(1, vs.size())
				for vi in vs.size():
					var p := Vector3.ZERO
					var best := -1; var bw := 0.0
					for k in per:
						var w := ws[vi * per + k]
						if w <= 0.0: continue
						var b := bs[vi * per + k]
						p += ((binds[b] as Transform3D) * vs[vi]) * w
						if w > bw: bw = w; best = b
					p *= dscale
					top = maxf(top, p.y)
					if best >= 0 and dst.get_bone_name(bones[best]) in feet: foot = minf(foot, p.y)
					var zi := clampi(int(floor((p.z - Z0) / B)), 0, NZ - 1)
					under[zi] = minf(under[zi], p.y)
					var yi := clampi(int(floor(p.y / B)), 0, NY - 1)
					behind[yi] = minf(behind[yi], p.z)
	var f := { foot = foot, top = top, under = under, behind = behind }
	# for the log: the seat of the pants (lowest point 10-30 cm in front of the furthest-back point) and the back
	var back := 99.0
	for v in behind: back = minf(back, v)
	var seat := 99.0
	for i in NZ:
		var z := Z0 + (i + 0.5) * B
		if z > back + 0.1 and z < back + 0.3: seat = minf(seat, under[i])
	f.seat = seat; f.back = back
	return f
