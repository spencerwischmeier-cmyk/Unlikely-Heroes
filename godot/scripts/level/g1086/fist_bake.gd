extends SceneTree
## g1114, dev tool (not in the game): works out the closed fist and writes fist.res.
##   godot --headless --path . -s res://scripts/level/g1086/fist_bake.gd -- --quality=pc
## All in the hand bone's frame, metres. The fingers lie side by side along A and bend in the plane of B (out of the back of the hand)
## and y (to the fingertips). Each finger has three stiff pieces with a joint at J; each piece is turned until it lies on a circle R round the
## middle of the handle, which runs through HA at the first finger and HC at the last.
const Fist := preload("res://scripts/level/g1086/fist.gd")
const UNIT := 0.009          # metres per unit of the hand bone
const TURN := deg_to_rad(17.0)
const J := [[Vector2(0.014, 0.212), Vector2(0.014, 0.268), Vector2(-0.018, 0.322)], [Vector2(0.014, 0.212), Vector2(0.014, 0.272), Vector2(-0.025, 0.333)],
	[Vector2(0.014, 0.212), Vector2(0.014, 0.270), Vector2(-0.027, 0.322)]]
const MID := [-0.082, -0.024, 0.033]     # each finger's place along A
const HA := Vector2(-0.054, 0.228)
const HC := Vector2(-0.080, 0.177)
const R := 0.056
const TIP := deg_to_rad(63.0)            # how far the last pieces are bent already
const SOFT := 0.005                      # m over which one piece turns into the next
var A := Vector3(cos(TURN), 0, -sin(TURN))
var B := Vector3(sin(TURN), 0, cos(TURN))

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pl: Node3D = load("res://scripts/player.gd").new()
	pl.process_mode = Node.PROCESS_MODE_DISABLED; root.add_child(pl); await process_frame
	var mi: MeshInstance3D = Fist.skin(pl); var sk: Skeleton3D = pl.skel; var hand := sk.get_bone_parent(pl.gun_bone)
	var b := Fist.bind(mi, sk, hand); var x := mi.skin.get_bind_pose(b); var back := x.affine_inverse()
	var a: Array = mi.mesh.surface_get_arrays(0); var n: int = a[Mesh.ARRAY_VERTEX].size(); var per: int = a[Mesh.ARRAY_BONES].size() / n
	var bends := []
	for k in 3: bends.append(_solve(k))
	var ix := PackedInt32Array(); var pos := PackedVector3Array(); var nrm := PackedVector3Array()
	for v in n:
		var w := 0.0
		for i in per: if a[Mesh.ARRAY_BONES][v * per + i] == b: w += a[Mesh.ARRAY_WEIGHTS][v * per + i]
		if w < 0.3: continue
		var p: Vector3 = x * (a[Mesh.ARRAY_VERTEX][v] as Vector3) * UNIT; var nn: Vector3 = (x.basis * (a[Mesh.ARRAY_NORMAL][v] as Vector3)).normalized()
		var k := _finger(p)
		if k == -1: continue
		var q := _bent(p, k, bends)
		var t := nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT).normalized(); var u := nn.cross(t)       # the normal from two short steps along the skin
		var m := _bent(p, k, bends, t); var o := _bent(p, k, bends, u)
		ix.append(v); pos.append(back * (q / UNIT)); nrm.append((back.basis * m.cross(o).normalized() * signf(nn.dot(t.cross(u)))).normalized())
	var f := Resource.new(); f.set_meta("points", n); f.set_meta("ix", ix); f.set_meta("pos", pos); f.set_meta("nrm", nrm)
	print("[fist] ", ix.size(), " of ", n, " points bent, save: ", ResourceSaver.save(f, Fist.FILE, ResourceSaver.FLAG_COMPRESS))
	quit()

## 0..2 = the fingers from the first one on, 3 = the thumb's last piece, -1 = stays
func _finger(p: Vector3) -> int:
	var s := p.dot(A)
	if p.x < -0.12 and p.y > 0.172 and p.x < -0.125: return 3
	var knuckles := remap(s, -0.1, -0.05, 0.2045, 0.2125) if s < -0.05 else (remap(s, -0.05, 0.0, 0.2125, 0.2145) if s < 0.0 else remap(minf(s, 0.05), 0.0, 0.05, 0.2145, 0.2125))
	if p.y <= maxf(knuckles, 0.2045): return -1
	var up := clampf((p.y - 0.24) / 0.05, 0.0, 1.0)
	return 0 if s < lerpf(-0.049, -0.057, up) else (1 if s < lerpf(-0.001, 0.006, up) else 2)

func _ang(v: Vector2) -> float: return atan2(-v.x, v.y)          # 0 = along the fingers, positive = toward the palm

func _solve(k: int) -> Array:
	var h := HA.lerp(HC, (MID[k] + 0.08) / 0.11); var j: Array = J[k]; var cur: Vector2 = j[0]; var out := []
	var rest := [_ang(j[1] - j[0]), _ang(j[2] - j[1]), TIP]
	for i in 3:
		var v := h - cur; var t := _ang(v) - asin(minf(R / v.length(), 1.0))
		out.append(wrapf(t - rest[i], -PI, PI))
		if i < 2: cur += Vector2(-sin(t), cos(t)) * (j[i + 1] - j[i]).length()
	print("[fist] finger ", k, " bent by ", out.map(func(r): return roundi(rad_to_deg(r)))); return out

## where a point goes; with `d` the way a step along d goes instead
func _bent(p: Vector3, k: int, bends: Array, d := Vector3.ZERO) -> Vector3:
	if d != Vector3.ZERO: return (_bent(p + d * 0.0002, k, bends) - _bent(p - d * 0.0002, k, bends)) / 0.0004
	var q := Vector2(p.dot(B), p.y); var r := q
	if k == 3:
		var c := Vector2(Vector3(-0.14, 0.175, -0.065).dot(B), 0.175)
		r = q.lerp(c + (q - c).rotated(deg_to_rad(14.0)), clampf((p.y - 0.17) / 0.01, 0.0, 1.0))
	else:
		var j: Array = J[k]; var t: Array = bends[k]
		var ways := [_ang(j[1] - j[0]), _ang(j[2] - j[1]), TIP]
		r = _pose(q, 0, j, t)
		for i in [1, 2]:
			var m: float = (ways[i - 1] + ways[i]) * 0.5
			r = r.lerp(_pose(q, i, j, t), clampf((q - j[i]).dot(Vector2(-sin(m), cos(m))) / SOFT * 0.5 + 0.5, 0.0, 1.0))
	return A * p.dot(A) + B * r.x + Vector3(0, r.y, 0)

func _pose(q: Vector2, i: int, j: Array, t: Array) -> Vector2:
	var c: Vector2 = j[0]
	for n in i: c += ((j[n + 1] - j[n]) as Vector2).rotated(t[n])
	return c + (q - j[i]).rotated(t[i])
